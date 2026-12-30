<#
.SYNOPSIS
Publishes a product pack zip to the tenant, after a read-only New/Update preview and a Y/N confirmation.
#>

# ============================================================
# Publish a Product Pack
# Assumption: Already authenticated via Set-1EServer
# Flow      : zip path -> read-only preview (New/Update by name against the tenant) -> -Force? [y/N] -> confirm [y/N]
#             -> publish -> per pack policy: enable its disabled Fix rules [y/N], assign it to management groups [y/N]
#             -> Publish-1EProductPack with one progress line, errors/warnings only, summary box at the end
# Destructive: always asks for confirmation; default is No.
# ============================================================
# Plain ASCII file so Windows PowerShell 5.1 reads it correctly; glyphs are built at runtime.
# ---- Launcher look: soft teal/green 24-bit colours when the console supports VT, console colours otherwise;
#      Unicode glyphs with a plain ASCII fallback. Same detection and PS1E_ANSI / PS1E_ASCII / PS1E_UNICODE overrides as bootstrap.ps1.
$ui = @{ Esc = [string][char]27; ProgLen = 0 }
$ui.VT = if ($env:PS1E_ANSI -eq '0') { $false } elseif ($env:PS1E_ANSI -eq '1') { $true } else {
    try { (-not [Console]::IsOutputRedirected) -and ([bool]$env:WT_SESSION -or [bool]$Host.UI.SupportsVirtualTerminal) } catch { $false } }
$ui.Uni = if ($env:PS1E_ASCII -eq '1') { $false } elseif ($env:PS1E_UNICODE -eq '1') { $true } else {
    try { (-not [Console]::IsOutputRedirected) -and ([bool]$env:WT_SESSION -or [bool]$env:TERM_PROGRAM -or $env:ConEmuANSI -eq 'ON' -or [Console]::OutputEncoding.CodePage -eq 65001) } catch { $false } }
$ui.Pal = @{ Accent = @('86;182;194', 'Cyan'); Ok = @('152;195;121', 'Green'); Value = @('220;223;228', 'White')
             Muted = @('90;99;116', 'DarkGray'); Warn = @('229;192;123', 'Yellow'); Err = @('224;108;117', 'Red') }
$ui.G = if ($ui.Uni) {
    @{ Ok = [string][char]0x2713; Bad = [string][char]0x2717; Dot = [string][char]0x00B7; Arrow = [string][char]0x203A
       TL = [string][char]0x256D; TR = [string][char]0x256E; BL = [string][char]0x2570; BR = [string][char]0x256F; H = [string][char]0x2500; V = [string][char]0x2502 }
} else {
    @{ Ok = '[OK]'; Bad = '[X]'; Dot = '-'; Arrow = '>'; TL = '+'; TR = '+'; BL = '+'; BR = '+'; H = '-'; V = '|' }
}

function Out-UI([string]$Text, [string]$Color, [switch]$NoNewline) {
    $p = $ui.Pal[$Color]
    if (-not $p) { Write-Host $Text -NoNewline:$NoNewline }
    elseif ($ui.VT) { Write-Host ('{0}[38;2;{1}m{2}{0}[0m' -f $ui.Esc, $p[0], $Text) -NoNewline:$NoNewline }
    else { Write-Host $Text -NoNewline:$NoNewline -ForegroundColor $p[1] }
}

function Get-UIWidth { $w = 0; try { $w = [int]$Host.UI.RawUI.WindowSize.Width } catch { }; if ($w -lt 20) { 80 } else { $w } }

# One status line that is rewritten in place
function Show-UIProgress([string]$Text) {
    $max = (Get-UIWidth) - 1
    if ($Text.Length -gt $max) { $Text = $Text.Substring(0, $max - 3) + '...' }
    Write-Host ("`r" + $Text.PadRight($ui.ProgLen)) -NoNewline
    $ui.ProgLen = $Text.Length
}
function Clear-UIProgress { if ($ui.ProgLen) { Write-Host ("`r" + (' ' * $ui.ProgLen) + "`r") -NoNewline; $ui.ProgLen = 0 } }

# Short, single-line reason for an error record: HTTP status + API message when there is one, no raw JSON
function Get-UIReason($Err) {
    $msg = $null; $code = $null
    try { if ($Err.Exception.Response) { $code = [int]$Err.Exception.Response.StatusCode } } catch { }
    if ($Err.ErrorDetails -and $Err.ErrorDetails.Message) {
        try {
            $j = $Err.ErrorDetails.Message | ConvertFrom-Json -ErrorAction Stop
            foreach ($k in 'Message', 'message', 'error_description', 'Error', 'error', 'title') { if ($j.$k) { $msg = [string]$j.$k; break } }
        } catch { $msg = [string]$Err.ErrorDetails.Message }
    }
    if (-not $msg) { $msg = [string]$Err.Exception.Message }
    $msg = ($msg -replace '<[^>]+>', ' ' -replace '\s+', ' ').Trim()
    if ($msg.Length -gt 140) { $msg = $msg.Substring(0, 137) + '...' }
    if ($code) { "HTTP $code - $msg" } else { $msg }
}

function Write-UIError([string]$Item, [string]$Reason) {
    Clear-UIProgress
    Out-UI "  $($ui.G.Bad) " 'Err' -NoNewline; Out-UI $Item 'Value' -NoNewline; Out-UI "  $Reason" 'Muted'
}

# Summary box. Rows: @{ Mark; Label; Value; Color }
function Write-UISummary([string]$Title, [object[]]$Rows) {
    $g = $ui.G; $w = 54
    $top = " $($g.TL)$($g.H) $Title "
    Write-Host ''
    Out-UI $top 'Muted' -NoNewline; Out-UI (($g.H * ($w - $top.Length - 1)) + $g.TR) 'Muted'
    foreach ($r in $Rows) {
        $mark = if ($r.Mark) { $r.Mark } else { ' ' }
        $label = ' ' + $mark.PadRight(5) + ([string]$r.Label).PadRight(17)
        $value = [string]$r.Value
        $room = $w - 3 - $label.Length
        if ($value.Length -gt $room) { $value = $value.Substring(0, [Math]::Max(0, $room - 3)) + '...' }
        Out-UI " $($g.V)" 'Muted' -NoNewline
        Out-UI $label $r.Color -NoNewline
        Out-UI $value.PadRight($room) 'Value' -NoNewline
        Out-UI $g.V 'Muted'
    }
    Out-UI (" $($g.BL)" + ($g.H * ($w - 3)) + $g.BR) 'Muted'
}

# Box with labels sized to fit. Rows: @{ Mark; Label; Value; Color }. A leading count ("24", "3 of 5") is right-aligned in its own column.
function Write-UIBox([string]$Title, [object[]]$Rows) {
    $g = $ui.G
    $numW = 0
    foreach ($r in $Rows) { if ([string]$r.Value -match '^(\d+(?: of \d+)?)(?:\s+(.*))?$') { $numW = [Math]::Max($numW, $Matches[1].Length) } }
    $cells = foreach ($r in $Rows) {
        $v = [string]$r.Value
        if ($numW -and $v -match '^(\d+(?: of \d+)?)(?:\s+(.*))?$') { $v = $Matches[1].PadLeft($numW); if ($Matches[2]) { $v += '  ' + $Matches[2] } }
        $v
    }
    $cells = @($cells)
    $labelW = 8; foreach ($r in $Rows) { $labelW = [Math]::Max($labelW, ([string]$r.Label).Length + 2) }
    $valueW = 10; foreach ($c in $cells) { $valueW = [Math]::Max($valueW, $c.Length) }
    # " |" + mark(5) + label + value + " |"
    $w = [Math]::Min([Math]::Max(54, 2 + 6 + $labelW + $valueW + 2), (Get-UIWidth) - 1)
    $top = " $($g.TL)$($g.H) $Title "
    Write-Host ''
    Out-UI $top 'Muted' -NoNewline; Out-UI (($g.H * [Math]::Max(1, $w - $top.Length - 1)) + $g.TR) 'Muted'
    for ($i = 0; $i -lt $Rows.Count; $i++) {
        $r = $Rows[$i]
        $mark = if ($r.Mark) { $r.Mark } else { ' ' }
        $label = ' ' + $mark.PadRight(5) + ([string]$r.Label).PadRight($labelW)
        $value = $cells[$i]
        $room = [Math]::Max(1, $w - 4 - $label.Length)
        if ($value.Length -gt $room) { $value = $value.Substring(0, [Math]::Max(0, $room - 3)) + '...' }
        Out-UI " $($g.V)" 'Muted' -NoNewline
        Out-UI $label $r.Color -NoNewline
        Out-UI $value.PadRight($room) 'Value' -NoNewline
        Out-UI " $($g.V)" 'Muted'
    }
    Out-UI (" $($g.BL)" + ($g.H * ($w - 3)) + $g.BR) 'Muted'
}
function Read-UIAnswer([string]$Label, [string]$Hint) {
    Out-UI ' ? ' 'Accent' -NoNewline; Out-UI $Label 'Value' -NoNewline; Out-UI "  $Hint $($ui.G.Arrow) " 'Muted' -NoNewline
    [string](Read-Host)
}

function Get-UICell([string]$Text, [int]$Width) {
    if ($Text.Length -gt $Width) { $Text = $Text.Substring(0, [Math]::Max(1, $Width - 3)) + '...' }
    $Text.PadRight($Width)
}

# ---- Connection ----
$PlatformUrl = Get-1EServer
$token = (Get-1EAuthToken).Token
if ([string]::IsNullOrEmpty($PlatformUrl) -or [string]::IsNullOrEmpty($token)) {
    Out-UI "  $($ui.G.Bad) Not signed in. Sign in first (Connect-1ETenant)." 'Err'
    return
}

Write-Host ''
Out-UI "  Publish product pack" 'Accent' -NoNewline; Out-UI "  $($ui.G.Dot)  $PlatformUrl" 'Muted'
Write-Host ''

# ---- Step 1: zip path (typed or pasted; quotes and whitespace stripped; Enter cancels) ----
while ($true) {
    $answer = Read-UIAnswer 'Product pack zip' '(path, Enter to cancel)'
    $path = $answer.Trim()
    if ($path.StartsWith('& ')) { $path = $path.Substring(2).Trim() }
    $path = $path.Trim('"', "'", ' ', "`t")
    if (-not $path) { Out-UI "  $($ui.G.Dot) Cancelled, nothing changed." 'Muted'; Write-Host ''; return }
    try { $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path) } catch { $full = $path }
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { Out-UI "  $($ui.G.Bad) File not found: $path" 'Err'; continue }
    if ([IO.Path]::GetExtension($full) -ne '.zip') { Out-UI "  $($ui.G.Bad) Not a .zip file: $path" 'Err'; continue }
    break
}
$zipName = Split-Path -Leaf $full

# ---- Step 2: read the pack (read-only) ----
# Same layout Publish-1EProductPack expects at the root of the zip
$types = [ordered]@{
    Check        = @{ Label = 'Check fragment';        Plural = 'Check fragments' }
    Fix          = @{ Label = 'Fix fragment';          Plural = 'Fix fragments' }
    Precondition = @{ Label = 'Precondition fragment'; Plural = 'Precondition fragments' }
    Trigger      = @{ Label = 'Trigger template';      Plural = 'Trigger templates' }
    Instruction  = @{ Label = 'Instruction';           Plural = 'Instructions' }
    Rule         = @{ Label = 'Rule';                  Plural = 'Rules' }
    Policy       = @{ Label = 'Policy';                Plural = 'Policies' }
}
$items = New-Object System.Collections.Generic.List[object]
$sets = New-Object System.Collections.Generic.List[string]
$wrapper = $null
Show-UIProgress "  $($ui.G.Arrow) Reading $zipName..."
try {
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($full)
    try {
        foreach ($e in $zip.Entries) {
            $key = ($e.FullName -replace '\\', '/').TrimStart('/')
            $type = $null; $set = $null
            if ($key -match '^Fragments/(Check|Fix|Precondition)/[^/]+$') { $type = $Matches[1] }
            elseif ($key -match '^TriggerTemplates/[^/]+$') { $type = 'Trigger' }
            elseif ($key -match '^InstructionSets/([^/]+)/[^/]+$') { $type = 'Instruction'; $set = $Matches[1] }
            elseif ($key -match '^Rules/[^/]+$') { $type = 'Rule' }
            elseif ($key -match '^Policies/[^/]+$') { $type = 'Policy' }
            elseif (-not $wrapper -and $key -match '^([^/]+)/(Fragments|TriggerTemplates|InstructionSets|Rules|Policies)/') { $wrapper = $Matches[1] }
            if (-not $type) { continue }
            # Fragments and instructions carry the name on the root element; rules, policies and trigger templates in a <Name> child
            $name = $null; $xmlText = $null
            try {
                $doc = New-Object System.Xml.XmlDocument
                $s = $e.Open(); try { $doc.Load($s) } finally { $s.Dispose() }
                $root = $doc.DocumentElement
                $name = $root.GetAttribute('Name')
                if (-not $name) { $n = $root.SelectSingleNode('Name'); if ($n) { $name = $n.InnerText.Trim() } }
                if ($type -eq 'Rule') { $xmlText = $doc.OuterXml }
            } catch { }
            if (-not $name) { $name = [IO.Path]::GetFileNameWithoutExtension($key) }
            if ($set -and -not $sets.Contains($set)) { $sets.Add($set) }
            $items.Add([pscustomobject]@{ Type = $type; Name = $name; Key = $key; Set = $set; Status = '?'; Result = $null; Reason = $null; Xml = $xmlText })
        }
    } finally { $zip.Dispose() }
} catch {
    Clear-UIProgress
    Out-UI "  $($ui.G.Bad) Could not open $zipName as a zip file  " 'Err' -NoNewline; Out-UI (Get-UIReason $_) 'Muted'
    Write-Host ''; return
}
Clear-UIProgress

if ($items.Count -eq 0) {
    Out-UI "  $($ui.G.Bad) $zipName does not have the product pack layout." 'Err'
    if ($wrapper) { Out-UI "    The pack folders are inside '$wrapper/'. Zip the contents of that folder so they are at the root." 'Muted' }
    else { Out-UI "    Expected Fragments\Check|Fix|Precondition, TriggerTemplates, InstructionSets\<set>, Rules or Policies at the root." 'Muted' }
    Out-UI "  $($ui.G.Dot) Nothing was published." 'Muted'
    Write-Host ''; return
}

# ---- New or Update, by name, against the tenant ----
function Get-NameSet([scriptblock]$Get) {
    $set = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    try { foreach ($o in @(& $Get 6>$null 3>$null)) { if ($o -and $o.Name) { [void]$set.Add([string]$o.Name) } } } catch { return $null }
    return , $set
}
$present = @($items | ForEach-Object { $_.Type } | Select-Object -Unique)
$lookups = [ordered]@{
    Fragment    = @{ Types = @('Check', 'Fix', 'Precondition'); What = 'fragments';          Get = { Get-1EAllFragment -ErrorAction Stop } }
    Trigger     = @{ Types = @('Trigger');     What = 'trigger templates';                  Get = { Get-1EAllTriggerTemplate -ErrorAction Stop } }
    Instruction = @{ Types = @('Instruction'); What = 'instructions';                       Get = { Get-1EInstruction -ErrorAction Stop } }
    Rule        = @{ Types = @('Rule');        What = 'rules';                              Get = { Get-1EAllRule -ErrorAction Stop } }
    Policy      = @{ Types = @('Policy');      What = 'policies';                           Get = { Get-1EAllPolicy -ErrorAction Stop } }
}
$unchecked = New-Object System.Collections.Generic.List[string]
foreach ($l in $lookups.Values) {
    if (-not @($l.Types | Where-Object { $present -contains $_ }).Count) { continue }
    Show-UIProgress "  $($ui.G.Arrow) Checking existing $($l.What) on the tenant..."
    $names = Get-NameSet $l.Get
    if ($null -eq $names) { $unchecked.Add($l.What); continue }
    foreach ($it in $items) { if ($l.Types -contains $it.Type) { $it.Status = if ($names.Contains($it.Name)) { 'Update' } else { 'New' } } }
}
$newSets = @()
if ($sets.Count) {
    Show-UIProgress "  $($ui.G.Arrow) Checking existing instruction sets on the tenant..."
    $setNames = Get-NameSet { Get-1EInstructionSet -ErrorAction Stop }
    if ($null -eq $setNames) { $unchecked.Add('instruction sets') } else { $newSets = @($sets | Where-Object { -not $setNames.Contains($_) }) }
}
Clear-UIProgress

# Publish order, as Publish-1EProductPack uploads them
$order = @($types.Keys)
$items = @($items | Sort-Object @{ Expression = { [array]::IndexOf($order, $_.Type) } }, Key)

# ---- Preview table ----
$typeW = 6; foreach ($it in $items) { $typeW = [Math]::Max($typeW, $types[$it.Type].Label.Length) }
$nameW = [Math]::Max(16, (Get-UIWidth) - 1 - (2 + $typeW + 2 + 6 + 2))
Out-UI ('  ' + (Get-UICell 'Type' $typeW) + '  ' + (Get-UICell 'Status' 6) + '  Name') 'Muted'
foreach ($it in $items) {
    $sc = switch ($it.Status) { 'New' { 'Ok' } 'Update' { 'Accent' } default { 'Warn' } }
    $label = $types[$it.Type].Label
    $shown = if ($it.Set) { "$($it.Name)  ($($it.Set))" } else { $it.Name }
    Out-UI ('  ' + (Get-UICell $label $typeW) + '  ') 'Muted' -NoNewline
    Out-UI ((Get-UICell $it.Status 6) + '  ') $sc -NoNewline
    Out-UI (Get-UICell $shown $nameW).TrimEnd() 'Value'
}

function Get-CountText([object[]]$List) {
    $n = @($List | Where-Object { $_.Status -eq 'New' }).Count
    $u = @($List | Where-Object { $_.Status -eq 'Update' }).Count
    $q = @($List | Where-Object { $_.Status -eq '?' }).Count
    $parts = @("$n new", "$u update"); if ($q) { $parts += "$q unknown" }
    "$(@($List).Count)  ($($parts -join ', '))"
}
$rows = @()
foreach ($t in $types.Keys) {
    $list = @($items | Where-Object { $_.Type -eq $t })
    if ($list.Count) { $rows += @{ Mark = $ui.G.Dot; Label = $types[$t].Plural; Value = (Get-CountText $list); Color = 'Accent' } }
    if ($t -eq 'Instruction' -and $sets.Count) {
        $setText = if ($unchecked -contains 'instruction sets') { "$($sets.Count)" } else { "$($sets.Count)  ($($newSets.Count) new)" }
        $rows += @{ Mark = $ui.G.Dot; Label = 'Instruction sets'; Value = $setText; Color = 'Accent' }
    }
}
$rows += @{ Mark = $ui.G.Arrow; Label = 'Total'; Value = (Get-CountText $items); Color = 'Value' }
Write-UIBox "Preview  $($ui.G.Dot)  $zipName" $rows
if ($unchecked.Count) { Out-UI "  ! Could not read existing $($unchecked -join ', ') from the tenant; shown as '?'." 'Warn' }
Out-UI "  $($ui.G.Dot) Preview only so far: nothing has been published." 'Muted'
Write-Host ''

# ---- Step 3: -Force (only matters when the pack has rules) ----
$force = $false
if (@($items | Where-Object { $_.Type -eq 'Rule' }).Count) {
    $a = Read-UIAnswer "Overwrite existing rule parameters with the pack's values (-Force)?" '[y/N]'
    $force = $a.Trim() -match '^(y|yes)$'
}

# ---- Step 4: confirm ----
$a = Read-UIAnswer "Publish $zipName to $PlatformUrl$(if ($force) { ' with -Force' })?" '[y/N]'
if ($a.Trim() -notmatch '^(y|yes)$') { Out-UI "  $($ui.G.Dot) Cancelled, nothing changed." 'Muted'; Write-Host ''; return }

# ---- ps1etoolkit workaround ----
# The launcher already patches this when it imports the module; repeat it here in case the module was imported again since.
# Bug: for a fragment without parameters ("[]") the module's SetFragParamValsForRule sets ParameterJson to $null in PS 5.1,
# so RuleFromXml fails with a misleading "The specified ... fragment X does not exist".
$toolkit = Get-Module ps1etoolkit | Sort-Object Version -Descending | Select-Object -First 1
if ($toolkit) {
    try {
        & $toolkit {
            if ($script:PS1E_LauncherPatched -or -not (Test-Path function:script:SetFragParamValsForRule)) { return }
            function script:SetFragParamValsForRule($xmlParams, $frag) {
                $dictParam = @{}
                if (-not (IsNullOrEmpty $frag.ParameterJson)) {
                    foreach ($param in $xmlParams.Parameter) { $dictParam[$param.Name] = $param.Value }
                    # PS 5.1 emits a JSON array as one object: unwrap it so each parameter is an element
                    $fp = @((ConvertFrom-Json $frag.ParameterJson) | ForEach-Object { $_ })
                    foreach ($param in $fp) { $param.Value = $dictParam[$param.Name] }
                    $frag.ParameterJson = if ($fp.Count) { ConvertTo-Json -InputObject $fp -Depth 10 } else { '[]' }
                    return $frag
                }
                $frag.ParameterJson = '[]'
                return $frag
            }
            $script:PS1E_LauncherPatched = 'SetFragParamValsForRule'
        }
    } catch { }
}

# The module turns every problem reading a rule's fragment into "The specified <kind> fragment X does not exist".
# Repeat its steps for that fragment to find the real cause.
function Get-RuleFailureCause($Item, [string]$Message) {
    if (-not $toolkit -or -not $Item -or $Item.Type -ne 'Rule' -or -not $Item.Xml) { return $null }
    if ($Message -notmatch 'The specified (check|fix|precondition) fragment (.*) does not exist') { return $null }
    $kind = $Matches[1]; $name = $Matches[2].Trim()
    try { $doc = [xml]$Item.Xml } catch { return $null }
    $node = switch ($kind) { 'check' { $doc.Rule.Check } 'fix' { $doc.Rule.Fix } default { $doc.Rule.Precondition } }
    $params = if ($node) { $node.Parameters } else { $null }
    try {
        & $toolkit {
            param($name, $params)
            $ErrorActionPreference = 'Stop'
            try { $f = Get-Fragment -Name $name 6>$null 3>$null } catch { return "fragment lookup failed: $($_.Exception.Message)" }
            if (-not $f) { return "no fragment named '$name' on the tenant" }
            try { $f = SetFragParamValsForRule $params $f; $null = ConvertFrom-Json $f.ParameterJson } catch { return "fragment parameters: $($_.Exception.Message)" }
            $null
        } $name $params
    } catch { $null }
}

# ---- Step 5: publish. The module's Write-Information / Write-Host output becomes the details log, not screen output ----
$log = New-Object System.Collections.Generic.List[string]
$errors = New-Object System.Collections.Generic.List[object]
$createdSets = New-Object System.Collections.Generic.List[string]
$state = @{ Current = $null; Done = 0; Seen = @{} }
$kinds = @{ 'Check Fragment' = 'Check'; 'Fix Fragment' = 'Fix'; 'Precondition Fragment' = 'Precondition'; 'Trigger Template' = 'Trigger'; 'instruction' = 'Instruction'; 'rule' = 'Rule'; 'policy' = 'Policy' }
function Complete-Current { if ($state.Current -and -not $state.Current.Result) { $state.Current.Result = 'Published' } }
$failure = $null
$p = @{ File = $full; InformationAction = 'Continue' }
if ($force) { $p.Force = $true }
Show-UIProgress "  $($ui.G.Arrow) Publishing $zipName..."
try {
    Publish-1EProductPack @p 6>&1 3>&1 2>&1 | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) {
            # A pack without one of the folders (e.g. no InstructionSets) makes the module list a missing path: harmless, not logged
            if ($_.Exception -is [System.Management.Automation.ItemNotFoundException] -or [string]$_.FullyQualifiedErrorId -like 'PathNotFound*') { return }
            $log.Add("ERROR $($_.Exception.Message)")
            $errors.Add($_)
            return
        }
        if ($_ -is [System.Management.Automation.WarningRecord]) { $log.Add("WARN  $($_.Message)"); return }
        if ($_ -isnot [System.Management.Automation.InformationRecord]) { return }
        $msg = [string]$_.MessageData
        $log.Add($msg)
        if ($_.Tags -contains 'PSHOST') { return }
        if ($msg -match 'Uploading (Check Fragment|Fix Fragment|Precondition Fragment|Trigger Template|instruction|rule|policy) (.+)$') {
            $file = ($Matches[2].Trim() -replace '\\', '/')
            if ($state.Seen.ContainsKey($file)) { return }
            $state.Seen[$file] = $true
            Complete-Current
            $type = $kinds[$Matches[1]]
            $it = $items | Where-Object { $_.Type -eq $type -and $file.EndsWith('/' + $_.Key, [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
            if (-not $it) { $it = [pscustomobject]@{ Type = $type; Name = [IO.Path]::GetFileNameWithoutExtension($file); Key = $file; Set = $null; Status = '?'; Result = $null; Reason = $null }; $items += $it }
            $state.Current = $it; $state.Done++
            Show-UIProgress ("  {0} Publishing {1}/{2}  {3}  {4}" -f $ui.G.Arrow, $state.Done, $items.Count, $types[$type].Label, $it.Name)
        } elseif ($msg -match 'Trigger Template Upload reported error,\s*continuing processing\s*(.*)$') {
            if ($state.Current) { $state.Current.Result = 'Skipped'; $state.Current.Reason = $Matches[1] }
        } elseif ($msg -match 'Creating instruction set (.+)$') {
            $createdSets.Add($Matches[1].Trim())
        }
    }
    Complete-Current
} catch {
    $failure = $_
    $log.Add("FAILED $($_.Exception.Message)")
    if ($state.Current) { $state.Current.Result = 'Failed' }
}
Clear-UIProgress

$logFile = Join-Path ([IO.Path]::GetTempPath()) ('ps1e-publish-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { [IO.File]::WriteAllLines($logFile, [string[]]$log) } catch { $logFile = $null }

# ---- Details only for problems ----
foreach ($it in @($items | Where-Object { $_.Result -eq 'Skipped' })) {
    $why = ($it.Reason -replace '<[^>]+>', ' ' -replace '\s+', ' ').Trim()
    if ($why.Length -gt 120) { $why = $why.Substring(0, 117) + '...' }
    Out-UI "  ! " 'Warn' -NoNewline; Out-UI "Trigger template '$($it.Name)' skipped (already exists?)" 'Value' -NoNewline; Out-UI "  $why" 'Muted'
}
if ($failure) {
    $what = if ($state.Current) { "$($types[$state.Current.Type].Label) '$($state.Current.Name)'" } else { 'Publish' }
    $reason = Get-UIReason $failure
    $cause = Get-RuleFailureCause $state.Current ([string]$failure.Exception.Message)
    if (-not $cause -and $failure.Exception.InnerException) { $cause = [string]$failure.Exception.InnerException.Message }
    if ($cause) {
        $cause = ($cause -replace '\s+', ' ').Trim()
        if ($cause.Length -gt 160) { $cause = $cause.Substring(0, 157) + '...' }
        try { if ($logFile) { [IO.File]::AppendAllText($logFile, "CAUSE  $cause`r`n") } } catch { }
        $reason += "  (cause: $cause)"
    }
    Write-UIError $what $reason
}
foreach ($e in $errors) { Write-UIError 'Publish' (Get-UIReason $e) }

# ---- Summary ----
$rows = @()
foreach ($t in $types.Keys) {
    $list = @($items | Where-Object { $_.Type -eq $t })
    if (-not $list.Count) { continue }
    $ok = @($list | Where-Object { $_.Result -eq 'Published' }).Count
    $skip = @($list | Where-Object { $_.Result -eq 'Skipped' }).Count
    $value = "$ok of $($list.Count)"
    if ($skip) { $value += "  ($skip skipped, already exists)" }
    $mark = if ($ok -eq $list.Count) { $ui.G.Ok } elseif ($skip -and ($ok + $skip) -eq $list.Count) { '!' } else { $ui.G.Dot }
    $color = if ($ok -eq $list.Count) { 'Ok' } elseif ($skip -and ($ok + $skip) -eq $list.Count) { 'Warn' } else { 'Muted' }
    $rows += @{ Mark = $mark; Label = $types[$t].Plural; Value = $value; Color = $color }
    if ($t -eq 'Instruction' -and $createdSets.Count) { $rows += @{ Mark = $ui.G.Ok; Label = 'Instruction sets'; Value = "$($createdSets.Count) created"; Color = 'Ok' } }
}
$failedCount = @($items | Where-Object { $_.Result -eq 'Failed' }).Count + $errors.Count
$notReached = @($items | Where-Object { -not $_.Result }).Count
$rows += @{ Mark = $ui.G.Bad; Label = 'Failed'; Value = $failedCount; Color = $(if ($failedCount) { 'Err' } else { 'Muted' }) }
if ($notReached) { $rows += @{ Mark = $ui.G.Dot; Label = 'Not published'; Value = "$notReached  (stopped after the failure)"; Color = 'Warn' } }
$title = if ($failure -or $errors.Count) { "Publish failed  $($ui.G.Dot)  $zipName" } else { "Published  $($ui.G.Dot)  $zipName" }
Write-UIBox $title $rows

# ---- Step 6: per policy in the pack (only after a clean publish): enable its disabled Fix rules, then assign it to management groups ----
$showFixHint = [bool]@($items | Where-Object { $_.Type -eq 'Rule' -and $_.Result -eq 'Published' }).Count
$packPolicies = @($items | Where-Object { $_.Type -eq 'Policy' -and $_.Result -eq 'Published' })
$policies = @()
if (-not $failure -and -not $errors.Count -and $packPolicies.Count) {
    Show-UIProgress "  $($ui.G.Arrow) Reading the pack's policies from the tenant..."
    $tenantPolicies = @()
    try { $tenantPolicies = @(Get-1EAllPolicy -ErrorAction Stop 6>$null 3>$null | Where-Object { $_ }) } catch { }
    foreach ($pp in $packPolicies) {
        $pol = $tenantPolicies | Where-Object { [string]$_.Name -eq $pp.Name } | Select-Object -First 1
        if ($pol) { $policies += $pol }
    }
    Clear-UIProgress
}
function Get-DisabledFixRules($Policy) {
    $disabled = @()
    try {
        foreach ($r in @(Get-1EPolicyRule -Id $Policy.Id -Full -ErrorAction Stop 6>$null 3>$null | Where-Object { $_ })) {
            if (-not $r.PSObject.Properties['FixFragmentId']) { try { $r = Get-1ERule -Id $r.Id -ErrorAction Stop 6>$null 3>$null } catch { continue } }
            if ($r.FixFragmentId -and [int]$r.FixFragmentId -gt 0 -and -not $r.Enabled) { $disabled += $r }
        }
    } catch { }
    , $disabled
}
function Invoke-EnableFixRules($Policy) {
    if (-not $showFixHint) { return }
    Show-UIProgress "  $($ui.G.Arrow) Checking Fix rules in policy '$($Policy.Name)'..."
    $rules = Get-DisabledFixRules $Policy
    Clear-UIProgress
    $n = @($rules).Count
    if (-not $n) { return }
    Write-Host ''
    Out-UI "  Fix rules in policy '$($Policy.Name)'" 'Accent'
    foreach ($r in $rules) { Out-UI "  $($ui.G.Dot) " 'Muted' -NoNewline; Out-UI "$($r.Name)  " 'Value' -NoNewline; Out-UI 'disabled' 'Muted' }
    $a = Read-UIAnswer "Enable $n fix rule(s) in policy '$($Policy.Name)'?" '[y/N]'
    if ($a.Trim() -notmatch '^(y|yes)$') { Out-UI "  $($ui.G.Dot) Left disabled." 'Muted'; return }
    $ok = 0; $bad = 0; $i = 0
    foreach ($r in $rules) {
        $i++
        Show-UIProgress ("  {0} Enabling {1}/{2}  {3}" -f $ui.G.Arrow, $i, $n, $r.Name)
        try {
            Update-1ERule -Id $r.Id -Enable -ErrorAction Stop 6>$null 3>$null | Out-Null
            Clear-UIProgress; Out-UI "  $($ui.G.Ok) " 'Ok' -NoNewline; Out-UI "Enabled  $($r.Name)" 'Value'
            $ok++
        } catch { Clear-UIProgress; Write-UIError "Rule '$($r.Name)'" (Get-UIReason $_); $bad++ }
    }
    Clear-UIProgress
    Write-UIBox "Fix rules  $($ui.G.Dot)  $($Policy.Name)" @(
        @{ Mark = $ui.G.Ok; Label = 'Enabled'; Value = "$ok of $n"; Color = $(if ($ok -eq $n) { 'Ok' } else { 'Muted' }) },
        @{ Mark = $ui.G.Bad; Label = 'Failed'; Value = $bad; Color = $(if ($bad) { 'Err' } else { 'Muted' }) })
    return (-not $bad)
}
function Invoke-AssignPolicy($Policy) {
    Show-UIProgress "  $($ui.G.Arrow) Reading management group assignments..."
    $groups = $null; $assigned = $null
    try { $groups = @(Get-1EManagementGroup -ErrorAction Stop 6>$null 3>$null | Where-Object { $_ }) } catch { }
    try { $assigned = @(Get-1EPolicyAssignment -ErrorAction Stop 6>$null 3>$null | Where-Object { $_ -and [string]$_.PolicyId -eq [string]$Policy.Id } | ForEach-Object { [string]$_.ManagementGroupId }) } catch { }
    Clear-UIProgress
    $nameOf = @{}; foreach ($g in @($groups | Where-Object { $_ })) { $nameOf[[string]$g.Id] = [string]$g.Name }
    Write-Host ''
    if ($null -eq $assigned) { Out-UI "  Policy '$($Policy.Name)' is assigned to: " 'Accent' -NoNewline; Out-UI '(could not read the assignments)' 'Warn' }
    elseif (-not $assigned.Count) { Out-UI "  Policy '$($Policy.Name)' is assigned to: " 'Accent' -NoNewline; Out-UI 'none' 'Muted' }
    else {
        Out-UI "  Policy '$($Policy.Name)' is assigned to:" 'Accent'
        foreach ($id in $assigned) { $nm = if ($nameOf.ContainsKey($id)) { $nameOf[$id] } else { 'management group' }; Out-UI "  $($ui.G.Dot) " 'Muted' -NoNewline; Out-UI "$nm ($id)" 'Value' }
    }
    $a = Read-UIAnswer "Assign policy '$($Policy.Name)' to a management group?" '[y/N]'
    if ($a.Trim() -notmatch '^(y|yes)$') { return }
    if ($null -eq $groups -or $groups.Count -eq 0) { Out-UI "  $($ui.G.Bad) Could not read the management groups from the tenant." 'Err'; return }
    $idW = 2; foreach ($g in $groups) { $idW = [Math]::Max($idW, ([string]$g.Id).Length) }
    Write-Host ''
    Out-UI ('  ' + ('Id'.PadLeft($idW)) + '  Name') 'Muted'
    foreach ($g in ($groups | Sort-Object { [string]$_.Name })) {
        Out-UI ('  ' + ([string]$g.Id).PadLeft($idW) + '  ') 'Accent' -NoNewline
        if (@($assigned) -contains [string]$g.Id) { Out-UI "$($g.Name)  " 'Value' -NoNewline; Out-UI '(assigned)' 'Ok' } else { Out-UI $g.Name 'Value' }
    }
    $picks = @()
    while ($true) {
        $a = Read-UIAnswer 'Management group Id(s), comma-separated (Enter cancels)' ''
        $tokens = @($a -split '[,;\s]+' | Where-Object { $_ })
        if (-not $tokens.Count) { Out-UI "  $($ui.G.Dot) No management group assigned." 'Muted'; return }
        $unknown = @($tokens | Where-Object { -not $nameOf.ContainsKey($_) })
        if ($unknown.Count) { Out-UI "  ! Unknown Id: $($unknown -join ', ')" 'Warn'; continue }
        $picks = @($tokens | Select-Object -Unique); break
    }
    $ok = 0; $skip = 0; $bad = 0; $i = 0
    foreach ($id in $picks) {
        $i++; $label = "$($nameOf[$id]) ($id)"
        Show-UIProgress ("  {0} Assigning {1}/{2}  {3}" -f $ui.G.Arrow, $i, $picks.Count, $label)
        try {
            Add-1EPolicyAssignment -Id $Policy.Id -ManagementGroupId ([int]$id) -ErrorAction Stop 6>$null 3>$null | Out-Null
            Clear-UIProgress; Out-UI "  $($ui.G.Ok) " 'Ok' -NoNewline; Out-UI "Assigned  $label" 'Value'
            $ok++
        } catch {
            Clear-UIProgress
            if ([string]$_.Exception.Message -match 'already associated') { Out-UI "  ! " 'Warn' -NoNewline; Out-UI "$label  " 'Value' -NoNewline; Out-UI 'skipped, already assigned' 'Muted'; $skip++ }
            else { Write-UIError "Management group '$($nameOf[$id])' ($id)" (Get-UIReason $_); $bad++ }
        }
    }
    Clear-UIProgress
    $rows = @(@{ Mark = $ui.G.Ok; Label = 'Assigned'; Value = "$ok of $($picks.Count)"; Color = $(if ($ok -eq $picks.Count) { 'Ok' } else { 'Muted' }) })
    if ($skip) { $rows += @{ Mark = '!'; Label = 'Skipped'; Value = "$skip  (already assigned)"; Color = 'Warn' } }
    $rows += @{ Mark = $ui.G.Bad; Label = 'Failed'; Value = $bad; Color = $(if ($bad) { 'Err' } else { 'Muted' }) }
    Write-UIBox "Assignments  $($ui.G.Dot)  $($Policy.Name)" $rows
}
foreach ($pol in $policies) {
    if (Invoke-EnableFixRules $pol) { $showFixHint = $false }
    Invoke-AssignPolicy $pol
}
if ($showFixHint) {
    Out-UI "  $($ui.G.Dot) New Fix rules are created disabled (new Check rules enabled). Enable them when you're ready." 'Muted'
}
if ($logFile) { Out-UI "  $($ui.G.Dot) Details: $logFile" 'Muted' }
Write-Host ''

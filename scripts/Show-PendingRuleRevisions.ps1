<#
.SYNOPSIS
Lists pending Guaranteed State (Endpoint Automation) rule revisions (read-only, nothing is approved or changed).
#>

# ============================================================
# Show Pending Endpoint Automation Rule Revisions (read-only)
# Assumption: Already authenticated via Set-1EServer
# Output    : one progress line, a table of pending revisions, errors only, summary box at the end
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

# ---- Connection ----
$PlatformUrl = Get-1EServer
$token = (Get-1EAuthToken).Token

if ([string]::IsNullOrEmpty($token)) {
    Out-UI "  $($ui.G.Bad) No active auth token found. Sign in first (Connect-1ETenant)." 'Err'
    return
}

$headers = @{
    "X-Tachyon-Authenticate" = $token
    "X-Tachyon-Consumer"     = "GuaranteedState"
    "Content-Type"           = "application/json"
}

Write-Host ''
Out-UI "  Pending rule revisions" 'Accent' -NoNewline; Out-UI "  $($ui.G.Dot)  $PlatformUrl  $($ui.G.Dot)  read-only" 'Muted'
Write-Host ''

# ---- Retrieve rule revisions (same source and filter as Approve-PendingRuleRevisions) ----
Show-UIProgress "  $($ui.G.Arrow) Retrieving rule revisions..."
try {
    $allChanges = Invoke-RestMethod `
        -Uri "https://$PlatformUrl/Consumer/Rules/Approval/Changes" `
        -Headers $headers `
        -Method Get `
        -ErrorAction Stop
} catch {
    Write-UIError 'Could not retrieve pending changes' (Get-UIReason $_)
    return
}
Clear-UIProgress

# Pending = latest revision in Pending state (Status = 0)
$all            = @($allChanges | Where-Object { $_ })
$pendingChanges = @($all | Where-Object { $_.Revisions -and $_.Revisions[0].Status -eq 0 })
$other          = $all.Count - $pendingChanges.Count

if ($pendingChanges.Count -eq 0) {
    Out-UI "  $($ui.G.Ok) No pending rule revisions." 'Ok'
    Write-Host ''
    return
}

# ---- Table: Rule | Revision | Modified by | Modified ----
$rows = foreach ($item in $pendingChanges) {
    $rev = $item.Revisions[0]
    $when = ''
    foreach ($k in 'ModifiedTime', 'ModifiedDate', 'ModificationTime', 'Modified', 'CreatedTime', 'CreatedDate') {
        if ($rev.PSObject.Properties[$k] -and $rev.$k) {
            $d = [datetime]::MinValue
            if ($rev.$k -is [datetime]) { $when = $rev.$k.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
            elseif ([datetime]::TryParse([string]$rev.$k, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$d)) {
                $when = $d.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
            else { $when = [string]$rev.$k }
            break
        }
    }
    [pscustomobject]@{
        Rule = if ($item.Rule.Name) { [string]$item.Rule.Name } else { "rule $($item.Rule.Id)" }
        Rev  = [string]$rev.Revision
        By   = [string]$rev.ModifiedBy
        When = $when
    }
}
$rows = @($rows)
$revW  = 3; $byW = 11; $whenW = 0
foreach ($r in $rows) { $revW = [Math]::Max($revW, $r.Rev.Length); $byW = [Math]::Max($byW, $r.By.Length); $whenW = [Math]::Max($whenW, $r.When.Length) }
if ($whenW) { $whenW = [Math]::Max($whenW, 8) }
$byW  = [Math]::Min($byW, 40)
$fixed = 2 + 2 + $revW + 2 + $byW + $(if ($whenW) { 2 + $whenW } else { 0 })
$ruleW = [Math]::Max(16, (Get-UIWidth) - 1 - $fixed)
$maxName = 4; foreach ($r in $rows) { $maxName = [Math]::Max($maxName, $r.Rule.Length) }
$ruleW = [Math]::Min($ruleW, $maxName)

function Get-Cell([string]$Text, [int]$Width) {
    if ($Text.Length -gt $Width) { $Text = $Text.Substring(0, [Math]::Max(1, $Width - 3)) + '...' }
    $Text.PadRight($Width)
}

$hdr = '  ' + (Get-Cell 'Rule' $ruleW) + '  ' + 'Rev'.PadLeft($revW) + '  ' + (Get-Cell 'Modified by' $byW)
if ($whenW) { $hdr += '  ' + (Get-Cell 'Modified' $whenW) }
Out-UI $hdr.TrimEnd() 'Muted'
foreach ($r in $rows) {
    Out-UI ('  ' + (Get-Cell $r.Rule $ruleW) + '  ') 'Value' -NoNewline
    Out-UI $r.Rev.PadLeft($revW) 'Accent' -NoNewline
    $tail = '  ' + (Get-Cell $r.By $byW)
    if ($whenW) { $tail += '  ' + (Get-Cell $r.When $whenW) }
    Out-UI $tail.TrimEnd() 'Muted'
}

# ---- Summary ----
Write-UISummary 'Summary' @(
    @{ Mark = '!';        Label = 'Pending'; Value = "$($pendingChanges.Count)  (awaiting approval)"; Color = 'Warn' }
    @{ Mark = $ui.G.Dot;  Label = 'Other';   Value = "$other  (not pending)"; Color = 'Muted' }
)
Out-UI "  $($ui.G.Dot) Read-only: nothing was approved or changed. To approve, run Approve-PendingRuleRevisions." 'Muted'
Write-Host ''
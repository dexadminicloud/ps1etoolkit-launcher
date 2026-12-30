<#
.SYNOPSIS
Offline end-to-end test of bootstrap.ps1. Uses a stub module and a local HTTP server, so GitHub is not needed.

.DESCRIPTION
Copies the repo to a temp folder and adds a stub ps1etoolkit module. The stub's psm1 does the same on-disk
Test-ModuleManifest check as the real module, and its Set-Server just records the server name. The test also adds a
script that it tampers with after hashing. It regenerates manifest.json and serves the copy from a local HttpListener
and runs bootstrap.ps1 the way the one-liner does (downloaded over HTTP and run from memory) in a child Windows PowerShell 5.1
(and PowerShell 7, if installed) with Read-Host mocked, and checks the results.

.EXAMPLE
.\tests\Test-Bootstrap.ps1
#>
[CmdletBinding()]
param([int]$Port = 18765)

$ErrorActionPreference = 'Stop'
$repo  = Split-Path -Parent $PSScriptRoot
$work  = Join-Path ([IO.Path]::GetTempPath()) ("ps1e-launcher-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$serve = Join-Path $work 'repo'
$base  = "http://localhost:$Port"
$failures = New-Object System.Collections.Generic.List[string]
function Assert([bool]$Condition, [string]$Message) {
    if ($Condition) { Write-Host "  PASS  $Message" -ForegroundColor Green } else { Write-Host "  FAIL  $Message" -ForegroundColor Red; $failures.Add($Message) }
}

# ---------- build the test repo ----------
New-Item -ItemType Directory -Path $serve -Force | Out-Null
Copy-Item -Path (Join-Path $repo '*') -Destination $serve -Recurse -Force -Exclude 'tests'
# Keep an untouched copy that has the real module (if present) for scenario R
$real = Join-Path $work 'real'
$hasRealModule = Test-Path (Join-Path $repo 'module\ps1etoolkit.psm1')
if ($hasRealModule) { Copy-Item -LiteralPath $serve -Destination $real -Recurse }
Remove-Item (Join-Path $serve 'module\*.ps*1') -Force -ErrorAction SilentlyContinue

Set-Content -LiteralPath (Join-Path $serve 'module\ps1etoolkit.psd1') -Encoding ASCII -Value @'
@{
RootModule           = 'PS1EToolkit.psm1'
ModuleVersion        = '9.9.9'
GUID                 = '0b2c4f43-3f0b-4b8a-9d55-2a7f0d1c0001'
PowerShellVersion    = '5.1'
FunctionsToExport    = @('Set-Server', 'Get-Server', 'Get-AuthToken', 'Get-Version', 'Get-AllPolicy', 'Get-PolicyRule', 'Get-Rule', 'Update-Rule', 'Get-AllFragment', 'Get-AllRule', 'Get-AllTriggerTemplate', 'Get-Instruction', 'Get-InstructionSet', 'Publish-ProductPack', 'Get-PolicyAssignment', 'Get-ManagementGroup', 'Add-PolicyAssignment')
DefaultCommandPrefix = '1E'
}
'@
Set-Content -LiteralPath (Join-Path $serve 'module\ps1etoolkit.psm1') -Encoding ASCII -Value @'
# Stub. Like the real module, it reads its own manifest from disk (fails when imported in-memory)
$manifestpath = $PSScriptRoot + "\PS1EToolkit.psd1"
$MODULE = Test-ModuleManifest $manifestpath
$script:TACHYONURL = ""
function Set-Server { [CmdletBinding()] param([Parameter(Mandatory=$true)][string]$Server)
    if ($Server -like '*bad*') { throw "cannot reach $Server" }
    $script:TACHYONURL = $Server; $global:PS1E_TEST_SERVER = $Server; $global:PS1E_TEST_LOGINS++ }
function Get-Server { $script:TACHYONURL }
function Get-Version { if ($script:TACHYONURL) { '9.0.0.1' } }
function Get-AuthToken { if ($script:TACHYONURL) { $min = if ($null -ne $global:PS1E_TEST_EXPIRY_MIN) { $global:PS1E_TEST_EXPIRY_MIN } else { 59 }; [pscustomobject]@{ Token = 'stub'; IssuePrincipal = 'jane.doe@contoso.com'; ExpiryTime = [DateTime]::UtcNow.AddMinutes($min) } } }
# Policy/rule cmdlets for Toggle-PolicyRuleDescriptionDot. They print 'module noise' that the script must hide.
function Get-AllPolicy { Write-Host 'module noise'; [pscustomobject]@{ Id = 7; Name = 'Baseline'; Enabled = $true }; [pscustomobject]@{ Id = 8; Name = 'Pilot'; Enabled = $false }
    if ($global:PS1E_TEST_PACKPOLICY) { [pscustomobject]@{ Id = 9; Name = 'Pack Policy'; Enabled = $true } } }
function Get-PolicyRule { param([int]$Id, [switch]$Full) Write-Host 'module noise'
    # Policy 9 (published by the pack): disabled fix rules 301/304/305 (305 fails to enable), an enabled fix rule and a check rule
    if ($Id -eq 9) { @(@(301, 5, $false), @(302, 6, $true), @(303, $null, $false), @(304, 7, $false), @(305, 8, $false)) | ForEach-Object { [pscustomobject]@{ Id = $_[0]; Name = "Pack Fix $($_[0])"; FixFragmentId = $_[1]; Enabled = $_[2] } }; return }
    $(if ($Id -eq 8) { 201..202 } else { 101..104 }) | ForEach-Object { [pscustomobject]@{ Id = $_; Name = "Rule $_" } } }
function Get-Rule { param([int]$Id) Write-Host 'module noise'; $d = @{ 101 = 'Ends with dot.'; 102 = 'No dot'; 103 = ''; 104 = 'Locked' }[$Id]; [pscustomobject]@{ Id = $Id; Name = "Rule $Id"; Description = $d } }
function Update-Rule { param([int]$Id, [string]$Description, [switch]$Enable) Write-Host 'module noise'
    if ($Enable) { if ($Id -eq 305) { throw 'Rule is locked by another user' }; $global:PS1E_TEST_ENABLED += @($Id); return [pscustomobject]@{ Raw = '{"json":1}' } }
    if ($Id -eq 104) { throw 'Rule is locked by another user' }
    $global:PS1E_TEST_UPDATES += @("$Id=$Description"); [pscustomobject]@{ Raw = '{"json":1}' } }
# Product pack cmdlets for Publish-ProductPack. Nothing is published anywhere: the stub expands the zip and emits the same
# Write-Information lines as the real Publish-1EProductPack (incl. the doubled trigger-template line and its 'already exists' error).
# Management groups for Publish-ProductPack: policy 9 is already assigned to group 12; group 13 fails
function Get-PolicyAssignment { Write-Host 'module noise'; [pscustomobject]@{ Id = 1; PolicyId = 7; ManagementGroupId = 11 }; [pscustomobject]@{ Id = 2; PolicyId = 9; ManagementGroupId = 12 } }
function Get-ManagementGroup { Write-Host 'module noise'; @(@(11, 'All London'), @(12, 'Pilot devices'), @(13, 'Broken group'), @(14, 'Sales laptops')) | ForEach-Object { [pscustomobject]@{ Id = $_[0]; Name = $_[1]; UsableId = $_[0] + 100 } } }
function Add-PolicyAssignment { [CmdletBinding()] param([int]$Id, [int]$ManagementGroupId) Write-Host 'module noise'
    if ($ManagementGroupId -eq 12) { throw 'The specified management group is already associated with the policy' }
    if ($ManagementGroupId -eq 13) { throw 'Access denied for management group 13' }
    $global:PS1E_TEST_ASSIGNED += @("$Id>$ManagementGroupId"); [pscustomobject]@{ Raw = '{"json":1}' } }
function Get-AllFragment { Write-Host 'module noise'; 'Pack-Check-One', 'Pack-Pre-One', 'Other-Frag' | ForEach-Object { [pscustomobject]@{ Name = $_ } } }
function Get-AllRule { Write-Host 'module noise'; [pscustomobject]@{ Name = 'Pack Rule Check' } }
function Get-AllTriggerTemplate { Write-Host 'module noise'; [pscustomobject]@{ Name = 'Pack Trigger' } }
function Get-Instruction { Write-Host 'module noise'; [pscustomobject]@{ Name = 'Other-Instr' } }
function Get-InstructionSet { Write-Host 'module noise'; [pscustomobject]@{ Name = 'Default' } }
function Publish-ProductPack { [CmdletBinding()] param([Parameter(Mandatory=$true)][string]$File, [switch]$Force)
    Write-Host 'module noise'
    $global:PS1E_TEST_PUBLISH += @("$(Split-Path -Leaf $File)|$([bool]$Force)")
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('ps1e-pp-' + [guid]::NewGuid().ToString('N'))
    $ProgressPreference = 'SilentlyContinue'
    Expand-Archive -LiteralPath $File -DestinationPath $tmp
    try {
        foreach ($k in 'Check', 'Fix', 'Precondition') { foreach ($f in Get-ChildItem (Join-Path $tmp "Fragments\$k")) { Write-Information -MessageData ([string](Get-Date) + " Uploading $k Fragment " + $f.FullName) } }
        foreach ($f in Get-ChildItem (Join-Path $tmp 'TriggerTemplates')) {
            Write-Information -MessageData ([string](Get-Date) + ' Uploading Trigger Template ' + $f.FullName)
            Write-Information -MessageData ([string](Get-Date) + ' Uploading Trigger Template ' + $f.FullName)
            Write-Information -MessageData ([string](Get-Date) + ' Trigger Template Upload reported error,continuing processing The remote server returned an error: (409) Conflict.') }
        foreach ($s in Get-ChildItem (Join-Path $tmp 'InstructionSets')) {
            Write-Information -MessageData ([string](Get-Date) + ' Creating instruction set ' + $s.Name)
            foreach ($f in Get-ChildItem $s.FullName) { Write-Information -MessageData ([string](Get-Date) + ' Uploading instruction ' + $f.FullName) } }
        foreach ($f in Get-ChildItem (Join-Path $tmp 'Rules')) {
            Write-Information -MessageData ([string](Get-Date) + ' Uploading rule ' + $f.FullName)
            # The module's real RuleFromXml/SetFragParamValsForRule (appended below) read the rule's fragments and parameters
            $x = [xml](Get-Content -LiteralPath $f.FullName -Raw)
            if ($x.Rule.Check -and (Get-Command RuleFromXml -ErrorAction SilentlyContinue)) {
                $r = RuleFromXml $x
                $fmt = { param($ps) (@($ps | ForEach-Object { $_ } | Where-Object { $_ }) | ForEach-Object { "$($_.Name):$($_.Value)" }) -join ',' }
                $global:PS1E_TEST_RULEPARAMS += @("$($x.Rule.Name)|check=$(& $fmt $r.CheckParameters)|fix=$(& $fmt $r.FixParameters)") } }
        foreach ($f in Get-ChildItem (Join-Path $tmp 'Policies')) {
            Write-Information -MessageData ([string](Get-Date) + ' Uploading policy ' + $f.FullName); $global:PS1E_TEST_PACKPOLICY = $true
            Write-Information -MessageData ([string](Get-Date) + ' Verifying rule Pack Rule Check') }
        [pscustomobject]@{ Raw = '{"json":1}' }
    } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
'@
# The module's real rule-reading code, so the launcher's SetFragParamValsForRule workaround is tested against it
$fragStubs = @'
function Get-Fragment { param($Name)
    $j = @{ 'Pack-Check-One' = '[]'; 'Frag-One' = '[{"Name":"Path","Value":null}]'; 'Frag-Two' = '[{"Name":"A","Value":null},{"Name":"B","Value":null}]'; 'Frag-BadJson' = 'not json' }[[string]$Name]
    if ($null -eq $j) { throw "Fragment '$Name' not found (404)" }
    [pscustomobject]@{ Id = 1; Name = $Name; ParameterJson = $j } }
function GetTriggersFromXml($xmlDoc) { , @(@{ Id = 1 }) }   # not a PSCustomObject: 5.1 stringifies one as '', which IsNullOrEmpty treats as empty
function getRuleTypeFromXml($t) { if ($t -eq 'Fix') { 1 } else { 0 } }
'@
function Get-FunctionText([string]$File, [string[]]$Names) {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($File, [ref]$null, [ref]$null)
    (@($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $Names -contains $n.Name }, $true)) | ForEach-Object { $_.Extent.Text }) -join "`n`n"
}
$ruleCheck0 = '<Rule><Name>Pack Rule Check</Name><Type>Check</Type><Check><Template>Pack-Check-One</Template><Parameters /></Check></Rule>'
$ruleFix12  = '<Rule><Name>Pack Rule Fix</Name><Type>Fix</Type><Check><Template>Frag-One</Template><Parameters><Parameter Name="Path" Value="C:\x" /></Parameters></Check><Fix><Template>Frag-Two</Template><Parameters><Parameter Name="A" Value="1" /><Parameter Name="B" Value="2" /></Parameters></Fix></Rule>'
$ruleBad    = '<Rule><Name>Broken Rule</Name><Type>Check</Type><Check><Template>Frag-BadJson</Template></Check></Rule>'
if ($hasRealModule) {
    $ruleCode = Get-FunctionText (Join-Path $repo 'module\ps1etoolkit.psm1') @('RuleFromXml', 'SetFragParamValsForRule', 'IsNullOrEmpty')
    Add-Content -LiteralPath (Join-Path $serve 'module\ps1etoolkit.psm1') -Encoding ASCII -Value ("`n" + $fragStubs + "`n" + $ruleCode)
    # Unit: the bug reproduces with the module's own function, and the launcher's Repair-ToolkitModule fixes 0, 1 and 2 parameters
    $um = New-Module -Name ps1etoolkit-unit -ScriptBlock ([scriptblock]::Create($fragStubs + "`n" + $ruleCode))
    $orig = try { & $um { $f = SetFragParamValsForRule $null (Get-Fragment 'Pack-Check-One'); $null = ConvertFrom-Json $f.ParameterJson; "ok:$($f.ParameterJson)" } } catch { 'threw' }
    Assert ($orig -eq 'threw') "unit: module's own SetFragParamValsForRule breaks a parameterless fragment ($orig)"
    . ([scriptblock]::Create((Get-FunctionText (Join-Path $repo 'bootstrap.ps1') @('Repair-ToolkitModule'))))
    Repair-ToolkitModule $um
    $cases = @(& $um { param($xs) foreach ($x in $xs) {
        $r = RuleFromXml ([xml]$x)
        $fmt = { param($ps) (@($ps | ForEach-Object { $_ } | Where-Object { $_ }) | ForEach-Object { "$($_.Name):$($_.Value)" }) -join ',' }
        "$(& $fmt $r.CheckParameters)|$(& $fmt $r.FixParameters)|$($r.CheckFragment.ParameterJson -replace '\s', '')" } } @($ruleCheck0, $ruleFix12))
    Assert ($cases[0] -eq '||[]') "unit: patched, 0 params -> ParameterJson '[]' ($($cases[0]))"
    Assert ($cases[1] -eq 'Path:C:\x|A:1,B:2|[{"Name":"Path","Value":"C:\\x"}]') "unit: patched, 1 param stays a JSON array, 2 params keep their values ($($cases[1]))"
    $bad = try { & $um { RuleFromXml ([xml]$args[0]) } $ruleBad; 'ok' } catch { $_.Exception.Message }
    Assert ($bad -eq 'The specified check fragment Frag-BadJson does not exist') "unit: other fragment problems still fail ($bad)"
    Remove-Module $um
}
# Unit: box rows end with a space before the border and line up, with 1-, 2- and 3-digit counts
$ppSrc = [IO.File]::ReadAllText((Join-Path $repo 'scripts\Publish-ProductPack.ps1'))
$boxCode = $ppSrc.Substring(0, $ppSrc.IndexOf('# ---- Connection ----')) + @'

$script:buf = New-Object System.Text.StringBuilder
function Write-Host { param([Parameter(Position = 0)]$Object, [switch]$NoNewline, $ForegroundColor) [void]$script:buf.Append([string]$Object); if (-not $NoNewline) { [void]$script:buf.Append("`n") } }
function Get-UIWidth { 120 }
function Get-BoxLines { $script:buf.Length = 0
    Write-UIBox 'Preview - x.zip' @(@{ Mark = '-'; Label = 'Check fragments'; Value = '9  (0 new, 9 update)' }, @{ Mark = '-'; Label = 'Fix fragments'; Value = '24  (0 new, 24 update)' },
        @{ Mark = '-'; Label = 'Instruction sets'; Value = '1 created' }, @{ Mark = '-'; Label = 'Rules'; Value = '3 of 5  (2 skipped)' }, @{ Mark = '>'; Label = 'Total'; Value = '133  (1 new, 132 update)' })
    @($script:buf.ToString() -split "`n" | Where-Object { $_ }) }
Export-ModuleMember -Function Get-BoxLines
'@
$boxMod = New-Module -Name ps1e-box-unit -ScriptBlock ([scriptblock]::Create($boxCode))
$bl = @(Get-BoxLines); Remove-Module $boxMod
$rowsOk = $bl.Count -eq 7 -and @($bl[1..5] | Where-Object { $_[-2] -eq ' ' }).Count -eq 5
Assert ($rowsOk -and @($bl | ForEach-Object { $_.Length } | Select-Object -Unique).Count -eq 1 -and $bl[2] -match '\s  24  \(0 new' -and $bl[1] -match '\s   9  \(0 new' -and $bl[4] -match ' 3 of 5  \(2') "unit: box borders line up, counts right-aligned`n$($bl -join "`n")"

# REST mock for Show-/Approve-PendingRuleRevisions: 2 pending (one fails to approve) + 1 already approved
$mocks = Join-Path $work 'mocks.ps1'
New-Item -ItemType Directory -Path $work -Force | Out-Null
Set-Content -LiteralPath $mocks -Encoding ASCII -Value @'
function global:Invoke-RestMethod { param($Uri, $Headers, $Method, $Body, $ErrorAction)
    if ($Uri -notlike '*/Rules/Approval/*') { return Microsoft.PowerShell.Utility\Invoke-RestMethod @PSBoundParameters }
    if ($Uri -like '*/Approval/Changes') {
        return @(
            [pscustomobject]@{ Rule = @{ Id = 1; Name = 'Rule Alpha' }; Revisions = @([pscustomobject]@{ Id = 11; Status = 0; Revision = 2; ModifiedBy = 'CONTOSO\bob'; ModifiedDate = '2026-12-01T10:15:00' }) },
            [pscustomobject]@{ Rule = @{ Id = 2; Name = 'Rule Beta' }; Revisions = @([pscustomobject]@{ Id = 21; Status = 0; Revision = 3; ModifiedBy = 'CONTOSO\amy'; ModifiedDate = '2026-12-02T08:05:00' }) },
            [pscustomobject]@{ Rule = @{ Id = 3; Name = 'Rule Gamma' }; Revisions = @([pscustomobject]@{ Id = 31; Status = 1; Revision = 1; ModifiedBy = 'CONTOSO\bob' }) })
    }
    $b = $Body | ConvertFrom-Json
    if ($b.RuleId -eq 2) { throw 'Conflict: revision changed by another user' }
    $global:PS1E_TEST_APPROVED += @("$($b.RuleId)/$($b.RuleRevisionId)"); '{"raw":"json"}' }
'@
$marker = Join-Path $work 'tampered-script-ran.txt'
Set-Content -LiteralPath (Join-Path $serve 'scripts\Zz-Tampered.ps1') -Encoding ASCII -Value "<#`n.SYNOPSIS`nTest: tampered after hashing`n#>`n'ok' | Out-Null"
Remove-Item (Join-Path $serve 'manifest.json') -ErrorAction SilentlyContinue
& (Join-Path $serve 'tools\Update-Manifest.ps1') -RepoRoot $serve | Out-Null
# Tamper with the script after hashing. If it ever runs, it writes the marker file.
Set-Content -LiteralPath (Join-Path $serve 'scripts\Zz-Tampered.ps1') -Encoding ASCII -Value "Set-Content -LiteralPath '$marker' -Value pwned"

# ---------- local HTTP server (stands in for raw.githubusercontent.com) ----------
$log = Join-Path $work 'http.log'
$server = Start-Job -ArgumentList $Port, $serve, $log -ScriptBlock {
    param($Port, $Root, $Log)
    $l = New-Object System.Net.HttpListener
    $l.Prefixes.Add("http://localhost:$Port/"); $l.Start()
    while ($l.IsListening) {
        $ctx = $l.GetContext(); $req = $ctx.Request; $res = $ctx.Response
        if ($req.Url.AbsolutePath -eq '/__stop') { $res.Close(); $l.Stop(); break }
        Add-Content -LiteralPath $Log -Value ("{0} {1} auth={2} ua={3}" -f $req.HttpMethod, $req.Url.AbsolutePath, [bool]$req.Headers['Authorization'], $req.UserAgent)
        $file = Join-Path $Root ([uri]::UnescapeDataString($req.Url.AbsolutePath.TrimStart('/')) -replace '/', '\')
        if (Test-Path -LiteralPath $file -PathType Leaf) {
            $b = [IO.File]::ReadAllBytes($file); $res.ContentType = 'text/plain; charset=utf-8'; $res.OutputStream.Write($b, 0, $b.Length)
        } else { $res.StatusCode = 404 }
        $res.Close()
    }
}
$deadline = (Get-Date).AddSeconds(20)
do {
    Start-Sleep -Milliseconds 300
    try { Invoke-WebRequest "$base/manifest.json" -UseBasicParsing | Out-Null; $up = $true } catch { $up = $false }
} until ($up -or (Get-Date) -gt $deadline -or $server.State -ne 'Running')
if (-not $up) { Receive-Job $server; throw "Mock HTTP server did not start on $base" }

# ---------- child-session runner ----------
function Invoke-Child([string]$Exe, [string]$Name, [string[]]$Answers, [hashtable]$Env, [string]$Mode = 'web', [string]$After = '') {
    $appData = Join-Path $work "$Name-localappdata"
    New-Item -ItemType Directory -Path $appData -Force | Out-Null
    $result = Join-Path $work "$Name-result.json"
    $driver = Join-Path $work "$Name-driver.ps1"
    $answerList = ($Answers | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
    $envLines = ($Env.GetEnumerator() | ForEach-Object { "`$env:$($_.Key) = '$($_.Value)'" }) -join "`n"
    # Children start with -File <driver>. No process command line or driver contains a download-and-execute one-liner,
    # which endpoint protection flags (e.g. Defender 'ClickFix'). 'web' mode downloads bootstrap.ps1 to a temp file with
    # Invoke-WebRequest, reads it, deletes the file and runs the text as a script block in the caller's scope (like the one-liner).
    $run = if ($Mode -eq 'web') {
        '. ([scriptblock]::Create((Get-TestBootstrap)))'
    } else { ". '$serve\bootstrap.ps1'" }
    Set-Content -LiteralPath $driver -Encoding UTF8 -Value @"
`$env:LOCALAPPDATA = '$appData'
$envLines
function global:Get-TestBootstrap {
    `$file = Join-Path `$env:TEMP ('ps1e-bootstrap-' + [guid]::NewGuid().ToString('N') + '.ps1')
    `$pp = `$ProgressPreference; `$ProgressPreference = 'SilentlyContinue'
    try { Invoke-WebRequest -Uri "`$env:PS1E_BASE/bootstrap.ps1" -UseBasicParsing -OutFile `$file; Get-Content -LiteralPath `$file -Raw }
    finally { `$ProgressPreference = `$pp; Remove-Item -LiteralPath `$file -Force -ErrorAction SilentlyContinue }
}
`$global:Answers = New-Object System.Collections.Queue
foreach (`$a in @($answerList)) { `$global:Answers.Enqueue(`$a) }
function global:Read-Host { param([Parameter(Position=0)][object]`$Prompt, [switch]`$AsSecureString)
    if (`$global:Answers.Count -eq 0) { throw 'MOCK: no more answers' }
    `$a = `$global:Answers.Dequeue(); Write-Host "[mock] `${Prompt}: `$a"; `$a }
function global:Clear-Host { Write-Host '[mock] Clear-Host' }
. '$mocks'
$run
Write-Host '[driver] launcher returned'
$After
`$m = @(Get-Module ps1etoolkit)
@{ ModulePath  = if (`$m) { `$m[0].Path } else { `$null }
   ModuleCount = `$m.Count
   Server      = `$global:PS1E_TEST_SERVER
   Remaining   = `$global:Answers.Count
   Menu        = [bool](Get-Command Show-1EScripts -ErrorAction SilentlyContinue)
   OldNames    = [bool](Get-Command Show-1EScriptMenu, 1emenu -ErrorAction SilentlyContinue)
   Updates     = @(`$global:PS1E_TEST_UPDATES) -join ';'
   Approved    = @(`$global:PS1E_TEST_APPROVED) -join ';'
   Published   = @(`$global:PS1E_TEST_PUBLISH) -join ';'
   RuleParams  = @(`$global:PS1E_TEST_RULEPARAMS) -join ';'
   Enabled     = @(`$global:PS1E_TEST_ENABLED) -join ';'
   Assigned    = @(`$global:PS1E_TEST_ASSIGNED) -join ';'
   Patched     = [string]`$(`$tk = Get-Module ps1etoolkit | Select-Object -First 1; if (`$tk) { & `$tk { `$script:PS1E_LauncherPatched } })
   Cmd         = [bool](Get-Command Get-1EServer -ErrorAction SilentlyContinue) } | ConvertTo-Json | Set-Content -LiteralPath '$result'
"@
    # stdin is redirected (as in CI/remote runs) so the tenant prompt uses its Read-Host fallback, which the driver mocks
    $out = '' | & $Exe -NoProfile -ExecutionPolicy Bypass -File $driver 2>&1 | Out-String
    $r = if (Test-Path $result) { Get-Content $result -Raw | ConvertFrom-Json } else { $null }
    [pscustomobject]@{ Output = $out; Result = $r; AppData = $appData }
}

# Menu positions come from the generated manifest
$names = @((Get-Content (Join-Path $serve 'manifest.json') -Raw | ConvertFrom-Json).scripts | ForEach-Object { $_.name })
$iApprove = [array]::IndexOf($names, 'Approve-PendingRuleRevisions') + 1
$iShow = [array]::IndexOf($names, 'Show-PendingRuleRevisions') + 1
$iToggle = [array]::IndexOf($names, 'Toggle-PolicyRuleDescriptionDot') + 1
$iTampered = [array]::IndexOf($names, 'Zz-Tampered') + 1
$iPublish = [array]::IndexOf($names, 'Publish-ProductPack') + 1

# Fake product packs for Publish-ProductPack (Compress-Archive in 5.1 writes '\' entry names, which the script must handle)
$zipDir = Join-Path $work 'pack zips'
New-Item -ItemType Directory -Path $zipDir -Force | Out-Null
function New-TestZip([string]$Name, [hashtable]$Files) {
    $src = Join-Path $work "$Name-src"
    foreach ($k in $Files.Keys) { $f = Join-Path $src $k; New-Item -ItemType Directory -Path (Split-Path $f) -Force | Out-Null; Set-Content -LiteralPath $f -Value $Files[$k] -Encoding ASCII }
    $zip = Join-Path $zipDir "$Name.zip"
    $pp = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
    Compress-Archive -Path (Join-Path $src '*') -DestinationPath $zip -Force
    $ProgressPreference = $pp
    $zip
}
$goodZip = New-TestZip 'My Pack' @{
    'Fragments\Check\chk1.xml'           = '<InstructionDefinition Name="Pack-Check-One" />'
    'Fragments\Check\chk2.xml'           = '<InstructionDefinition Name="Pack-Check-Two" />'
    'Fragments\Fix\fix1.xml'             = '<InstructionDefinition Name="Pack-Fix-One" />'
    'Fragments\Precondition\pre1.xml'    = '<InstructionDefinition Name="Pack-Pre-One" />'
    'TriggerTemplates\tt1.xml'           = '<TriggerTemplate><Name>Pack Trigger</Name></TriggerTemplate>'
    'InstructionSets\Pack Set\inst1.xml' = '<InstructionDefinition Name="Pack-Instr-One" />'
    'Rules\rule1.xml'                    = $ruleCheck0
    'Rules\rule2.xml'                    = $ruleFix12
    'Policies\pol1.xml'                  = '<Policy><Name>Pack Policy</Name></Policy>' }
$failZip = New-TestZip 'fail-pack' @{
    'Fragments\Check\chk1.xml' = '<InstructionDefinition Name="Pack-Check-One" />'
    'Rules\fail-rule.xml'      = $ruleBad
    'Policies\pol1.xml'        = '<Policy><Name>Pack Policy</Name></Policy>' }
$notPackZip = New-TestZip 'not-a-pack' @{ 'readme.txt' = 'hello' }
$wrapZip = New-TestZip 'wrapped-pack' @{ 'Inner\Rules\r.xml' = '<Rule><Name>R</Name></Rule>' }
$notesTxt = Join-Path $zipDir 'notes.txt'; Set-Content -LiteralPath $notesTxt -Value 'x'

$exes = @('powershell.exe')
if (Get-Command pwsh -ErrorAction SilentlyContinue) { $exes += 'pwsh' }

try {
    foreach ($exe in $exes) {
        $tag = if ($exe -eq 'pwsh') { 'ps7' } else { 'ps51' }
        $verOut = & $exe -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'
        Write-Host "`n=== $exe (PowerShell $verOut) ===" -ForegroundColor Cyan

        # Scenario A: happy path, run like the one-liner. Bad tenant first (retry), then success -> Clear-Host + logo + welcome panel, no menu.
        # Afterwards the driver opens Show-1EScripts: an empty Enter (quiet re-prompt), all three scripts, the tampered script, an invalid choice, and quit.
        $env1 = @{ PS1E_BASE = $base }
        $a = Invoke-Child $exe "$tag-A" @('bad.example.com', 'https://Tenant.Example.com/consumer/', '', "$iShow", "$iApprove", "$iToggle", '7', "$iTampered", '42', 'q') $env1 -After 'Show-1EScripts; $p = & prompt; Write-Host "[prompt-ret] <$p>"'
        $beforeMenu = ($a.Output -split '\[driver\] launcher returned')[0]
        $afterMenu  = ($a.Output -split '\[driver\] launcher returned')[-1]
        Write-Host (($beforeMenu -split "`n" | Where-Object { $_.Trim() }) | Select-Object -Last 22 | Out-String)
        Assert ($a.Result.ModulePath -like "$($a.AppData)\ps1etoolkit\9.9.9\*") "[$tag] module imported from disk under LOCALAPPDATA ($($a.Result.ModulePath))"
        Assert ($a.Result.Cmd) "[$tag] 1E-prefixed cmdlets available after launcher exits"
        Assert ($a.Result.Server -eq 'Tenant.Example.com') "[$tag] Set-1EServer got normalized host after failed attempt ($($a.Result.Server))"
        Assert ($a.Output -match "Login to 'bad.example.com' failed") "[$tag] failed login reported and retried"
        $clearAt = $beforeMenu.IndexOf('[mock] Clear-Host')
        Assert (([regex]::Matches($beforeMenu, '\[mock\] Clear-Host')).Count -eq 1 -and $clearAt -gt $beforeMenu.IndexOf("Login to 'bad.example.com' failed")) "[$tag] screen cleared once, only after the successful login"
        $afterClear = $beforeMenu.Substring($clearAt)
        Assert ($afterClear -match 'PowerShell Toolkit launcher' -and $afterClear.IndexOf('PowerShell Toolkit launcher') -lt $afterClear.IndexOf('1E PowerShell Toolkit')) "[$tag] logo shown above the welcome panel after the clear"
        Assert ($beforeMenu -match 'Toolkit\s+9\.9\.9' -and $beforeMenu -match 'launcher http://localhost') "[$tag] welcome: toolkit version + launcher"
        Assert ($beforeMenu -match 'Tenant\s+https://Tenant\.Example\.com') "[$tag] welcome: tenant URL"
        Assert ($beforeMenu -match 'Signed in\s+jane\.doe@contoso\.com') "[$tag] welcome: authenticated user"
        Assert ($beforeMenu -match 'Platform\s+9\.0\.0\.1' -and $beforeMenu -match 'Token\s+expires \d\d:\d\d') "[$tag] welcome: platform version + token expiry"
        Assert ($beforeMenu -match '\* connected' -and $beforeMenu -match 'Shell\s+PowerShell') "[$tag] welcome: connected state + shell"
        Assert ($beforeMenu -match 'Show-1EScripts\s+script menu' -and $a.Output -notmatch '1emenu|Show-1EScriptMenu') "[$tag] welcome hints Show-1EScripts, old name/alias never shown"
        Assert ($beforeMenu -notmatch 'ps1etoolkit scripts') "[$tag] no automatic menu after login"
        Assert ($a.Result.Menu -and -not $a.Result.OldNames) "[$tag] Show-1EScripts available after launcher exits; Show-1EScriptMenu / 1emenu gone"
        Assert ($afterMenu -match 'Approve-PendingRuleRevisions' -and $afterMenu -match 'Show-PendingRuleRevisions' -and $afterMenu -match 'Toggle-PolicyRuleDescriptionDot' -and $afterMenu -match 'Publish-ProductPack' -and $afterMenu -notmatch 'Sample-') "[$tag] menu lists the four scripts, no samples"
        $menuText = (($afterMenu -split "`n") | Where-Object { $_ -match '^\s*\|' } | ForEach-Object { ($_ -replace '^\s*\|\s*(\d+\s+\S+\s+)?', '' -replace '\|\s*$', '').Trim() }) -join ' '
        Assert ($menuText -match "prompts for a Policy ID, and toggles the trailing '\.' on each rule's\s+description\." -and $afterMenu -notmatch 'trailing.*\.\.\.') "[$tag] menu shows the full description (wrapped, not truncated)"
        Assert ($afterMenu -notmatch "Invalid choice ''" -and ([regex]::Matches($afterMenu, 'ps1etoolkit scripts')).Count -eq 6) "[$tag] empty Enter re-prompts quietly (no message, no redraw)"
        $showOut = if ($afterMenu -match '(?s)  Pending rule revisions\s+-\s+Tenant\.Example\.com\s+-\s+read-only(.*?)Approve pending rule revisions') { $Matches[1] } else { '' }
        Assert ($showOut -match 'Rule\s+Rev\s+Modified by\s+Modified' -and $showOut -match 'Rule Alpha\s+2\s+CONTOSO\\bob\s+2026-12-01 10:15' -and $showOut -match 'Rule Beta\s+3\s+CONTOSO\\amy\s+2026-12-02 08:05' -and $showOut -notmatch 'Gamma') "[$tag] show pending: table lists only the pending revisions"
        Assert ($showOut -match 'Pending\s+2\s+\(awaiting approval\)' -and $showOut -match 'Other\s+1\s+\(not pending\)' -and $showOut -match 'Read-only: nothing was approved' -and $showOut -notmatch 'json|\[X\]') "[$tag] show pending: summary, read-only note, no raw JSON or errors"
        Assert ($afterMenu -match 'Approve pending rule revisions\s+-\s+Tenant\.Example\.com') "[$tag] approve script saw the live connection"
        Assert ($a.Result.Approved -eq '1/11' -and $afterMenu -match '\[X\] Rule Beta \(revision 3\)\s+Conflict: revision changed by another user') "[$tag] approve: pending approved, failure shown with name + reason"
        Assert ($afterMenu -match 'Approved\s+1\s' -and $afterMenu -match 'Skipped\s+1\s+\(not pending\)' -and $afterMenu -match 'Failed\s+1\s') "[$tag] approve: summary counts"
        Assert ($afterMenu -match "Approving 2/2\s+Rule Beta" -and $afterMenu -notmatch 'Rule Alpha.*approved|\[SUCCESS\]|\[INFO\]|json') "[$tag] approve: progress line only, no per-item success lines or raw JSON"
        Assert ($afterMenu -match 'Id\s+Rules\s+Policy' -and $afterMenu -match '7\s+4\s+Baseline' -and $afterMenu -match '8\s+2\s+Pilot') "[$tag] toggle: policy list shows rule counts"
        Assert ($a.Result.Updates -eq '101=Ends with dot;102=No dot.') "[$tag] toggle: descriptions toggled ($($a.Result.Updates))"
        Assert ($afterMenu -match '\[X\] \[104\] Rule 104\s+Rule is locked by another user' -and $afterMenu -match 'Changed\s+2\s+\(1 added, 1 removed\)' -and $afterMenu -match 'Unchanged\s+1' -and $afterMenu -match 'Policy\s+Baseline \(ID 7\)') "[$tag] toggle: error detail + summary counts"
        Assert ($afterMenu -notmatch 'module noise|\[LIVE\]|WHATIF') "[$tag] toggle: module output hidden, no WhatIf/live banner"
        Assert ($afterMenu -match 'SHA256 mismatch for .scripts/Zz-Tampered.ps1') "[$tag] tampered script rejected"
        Assert (-not (Test-Path $marker)) "[$tag] tampered script never executed"
        Assert ($afterMenu -match "Invalid choice '42'") "[$tag] invalid menu choice handled"
        Assert ($a.Result.Remaining -eq 0) "[$tag] all mocked answers consumed (menu looped until Q)"
        $aRecent = Join-Path $a.AppData 'ps1etoolkit\recent-tenants.json'
        Assert ((Test-Path $aRecent) -and (Get-Content -Raw $aRecent).Trim() -eq '["tenant.example.com"]') "[$tag] only the successful login is saved to recent tenants"
        Assert ($afterMenu -match 'Ps1EToolkit\s*\[prompt-ret\] <> >') "[$tag] prompt is 'Ps1EToolkit> ' after login (console-colour fallback)"
        # Scenario E: skip login with Q (no clear, not-connected panel), then re-run the one-liner in the same window and open the menu
        $e = Invoke-Child $exe "$tag-E" @('q', 'q', 'q') $env1 -After ". ([scriptblock]::Create((Get-TestBootstrap))); Show-1EScripts; Restore-1EPrompt; Write-Host `"[restored] <`$(& prompt)>`""
        Assert ($e.Output -notmatch '\[mock\] Clear-Host') "[$tag] Q-skip: screen not cleared"
        Assert ($e.Output -match 'Login skipped' -and $e.Output -match 'o not connected' -and $e.Output -notmatch 'Signed in') "[$tag] Q-skip: not-connected panel without user info"
        Assert ($e.Result.ModuleCount -eq 1 -and $e.Output -notmatch '9\.9\.9 9\.9\.9') "[$tag] re-run in same window: one module, version shown once"
        Assert ($e.Result.Menu -and $e.Output -match 'ps1etoolkit scripts' -and $e.Result.Remaining -eq 0) "[$tag] re-run: menu command still works"
        Assert ($e.Output -notmatch 'launcher error|script menu error') "[$tag] re-run: no errors"
        Assert ($e.Output -match '\[restored\] <PS [^>]+> >') "[$tag] Restore-1EPrompt brings back the original prompt after a re-run"

        # Scenario S: session reuse in the same window. Log in; re-run + Enter keeps the session (no re-login, module kept);
        # re-run + 'n' logs in to another tenant; expired token -> no question; PS1E_TENANT same host -> silent reuse, other host -> login.
        $rerun = '. ([scriptblock]::Create((Get-TestBootstrap)))'
        $sAfter = @(
            "Write-Host '[seg2]'; $rerun"
            "Write-Host '[seg3]'; $rerun"
            "Write-Host '[seg4]'; `$global:PS1E_TEST_EXPIRY_MIN = -5; $rerun"
            "Write-Host '[seg5]'; `$global:PS1E_TEST_EXPIRY_MIN = 59; `$env:PS1E_TENANT = 'https://Other.example.com/'; $rerun"
            "Write-Host '[seg6]'; `$env:PS1E_TENANT = 'third.example.com'; $rerun; Remove-Item Env:PS1E_TENANT"
            "Write-Host `"[logins] `$global:PS1E_TEST_LOGINS`""
        ) -join "`n"
        $s = Invoke-Child $exe "$tag-S" @('tenant.example.com', '', 'n', 'other.example.com', 'q') $env1 -After $sAfter
        $seg = $s.Output -split '\[seg\d\]'
        Assert ($seg.Count -eq 6) "[$tag] session: all re-runs executed"
        Assert ($seg[1] -match 'Continue as jane\.doe@contoso\.com on tenant\.example\.com\s+\(expires \d\d:\d\d\) \[Y/n\]' -and $seg[1] -notmatch 'Tachyon tenant') "[$tag] session: re-run asks to continue, no tenant prompt"
        Assert ($seg[1] -match 'ps1etoolkit 9\.9\.9 already loaded' -and $seg[1] -match '\[mock\] Clear-Host' -and $seg[1] -match 'Signed in\s+jane\.doe@contoso\.com') "[$tag] session: Enter keeps module + session, clears and shows welcome"
        Assert ($seg[2] -match 'Continue as' -and $seg[2] -match 'Tachyon tenant' -and $seg[2] -match 'Tenant\s+https://other\.example\.com') "[$tag] session: 'n' falls through to the tenant prompt"
        Assert ($seg[3] -notmatch 'Continue as' -and $seg[3] -match 'Tachyon tenant' -and $seg[3] -match 'Login skipped') "[$tag] session: expired token is treated as no session"
        Assert ($seg[4] -notmatch 'Continue as|Tachyon tenant' -and $seg[4] -match 'Signed in' -and $seg[4] -match '\[mock\] Clear-Host') "[$tag] session: PS1E_TENANT matching the session reuses it silently"
        Assert ($seg[5] -notmatch 'Continue as' -and $seg[5] -match 'Tenant\s+https://third\.example\.com') "[$tag] session: PS1E_TENANT for another tenant logs in"
        Assert ($s.Output -match '\[logins\] 3' -and $s.Result.Remaining -eq 0 -and $s.Result.ModuleCount -eq 1) "[$tag] session: 3 logins total (reuse did not re-login), one module"
        Assert ($s.Output -notmatch 'launcher error') "[$tag] session: no errors"

        # Scenario T: recent tenants for the tenant prompt. Starts with a corrupt recent-tenants.json (= empty list, empty Enter re-asks),
        # then logins save the normalised host (newest first, de-duplicated, max 10); failed logins are not saved; empty Enter uses
        # the last tenant. stdin is redirected, so the prompt falls back to Read-Host. The ReadKey editor's key handling is unit-tested.
        $tApp = Join-Path $work "$tag-T-localappdata\ps1etoolkit"
        New-Item -ItemType Directory -Path $tApp -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $tApp 'recent-tenants.json') -Value '{ not json' -Encoding ASCII
        $tAfter = @'
$lm = Get-Module ps1etoolkit.launcher
$rf = Join-Path $env:LOCALAPPDATA 'ps1etoolkit\recent-tenants.json'
Write-Host "[recent1] $(Get-Content -Raw $rf)"
Write-Host '[t2]'; Connect-1ETenant | Out-Null; Write-Host "[server] $global:PS1E_TEST_SERVER"
Write-Host '[t3]'; Connect-1ETenant | Out-Null; Write-Host "[recent3] $(Get-Content -Raw $rf)"
Write-Host '[t4]'; Connect-1ETenant | Out-Null; Write-Host "[recent4] $(Get-Content -Raw $rf)"
Write-Host '[t5]'; Connect-1ETenant | Out-Null; Write-Host "[recent5] $(Get-Content -Raw $rf)"
& $lm { 1..12 | ForEach-Object { Save-RecentTenant "h$_.example.com" } }
$r = & $lm { Get-RecentTenants }
Write-Host "[cap] $($r.Count) $($r[0]) $($r[9])"
Write-Host "[keyinput] $(& $lm { Test-KeyInput })"
$edit = & $lm {
    $r = [string[]]@('a.example.com', 'b.example.com'); $st = @{ Buf = ''; Pos = 0; Hist = -1; Draft = '' }
    function K($key, $ch = [char]0) { $null = Step-TenantEdit $st ([ConsoleKey]$key) ([char]$ch) $r; "$($st.Buf)|$($st.Pos)" }
    $out = @(K X 'x'; K Y 'y'; K UpArrow; K UpArrow; K UpArrow; K DownArrow; K DownArrow; K Home; K Z 'z'; K End; K Backspace; K LeftArrow; K Delete; K Escape)
    ($out -join ',') + ',' + (Step-TenantEdit $st ([ConsoleKey]::Enter) ([char]13) $r)
}
Write-Host "[edit] $edit"
'@
        $tt = Invoke-Child $exe "$tag-T" @('', 'https://One.Example.com/path', '', 'two.example.com', 'ONE.example.com', 'bad.example.com', 'q') $env1 -After $tAfter
        $tseg = $tt.Output -split '\[t\d\]'
        Assert ($tseg.Count -eq 5) "[$tag] recent: all steps executed"
        Assert ($tseg[0] -match 'e\.g\. tenant\.example\.com' -and ([regex]::Matches($tseg[0], 'Tachyon tenant')).Count -eq 2 -and $tt.Output -notmatch 'launcher error') "[$tag] recent: corrupt file = empty list, empty Enter asks again"
        Assert ($tseg[0] -match '\[recent1\] \["one\.example\.com"\]') "[$tag] recent: successful login saved as normalised host"
        Assert ($tseg[1] -match 'Enter = one\.example\.com, Q to skip' -and $tseg[1] -notmatch 'Up/Down' -and $tseg[1] -match '\[server\] one\.example\.com') "[$tag] recent: hint shows the last tenant; empty Enter uses it"
        Assert ($tseg[2] -match '\[recent3\] \["two\.example\.com","one\.example\.com"\]') "[$tag] recent: newest first"
        Assert ($tseg[3] -match '\[recent4\] \["one\.example\.com","two\.example\.com"\]') "[$tag] recent: de-duplicated (case-insensitive), moved to the top"
        Assert ($tseg[4] -match "Login to 'bad\.example\.com' failed" -and $tseg[4] -match '\[recent5\] \["one\.example\.com","two\.example\.com"\]') "[$tag] recent: failed login not saved"
        Assert ($tt.Output -match '\[cap\] 10 h12\.example\.com h3\.example\.com') "[$tag] recent: at most 10 kept"
        Assert ($tt.Output -match '\[keyinput\] False') "[$tag] recent: redirected input falls back to Read-Host"
        Assert ($tt.Output -match '\[edit\] x\|1,xy\|2,a\.example\.com\|13,b\.example\.com\|13,b\.example\.com\|13,a\.example\.com\|13,xy\|2,xy\|0,zxy\|1,zxy\|3,zx\|2,zx\|1,z\|1,\|0,submit') "[$tag] recent: line editor keys (type, Up/Down history only, Home/End, Backspace/Delete, Left, Esc, Enter)"
        Assert ($tt.Result.Remaining -eq 0) "[$tag] recent: all answers consumed"

        # Scenario P: Publish-ProductPack against stub cmdlets. Runs: bad paths then a quoted pack -> preview, -Force y, confirm n (cancel);
        # the pack again -> publish; a zip without the pack layout; a pack inside a wrapper folder; a pack whose rule fails (-Force y); Enter cancels.
        $pAns = @('tenant.example.com',
            "$iPublish", '"C:\nope\missing.zip"', $notesTxt, "`"$goodZip`"", 'y', 'n',
            "$iPublish", "  '$goodZip'  ", '', 'y', 'y', 'y', '99, x', '12, 13,14',
            "$iPublish", $notPackZip,
            "$iPublish", $wrapZip,
            "$iPublish", $failZip, 'y', 'yes',
            "$iPublish", '',
            'q')
        $pp = Invoke-Child $exe "$tag-P" $pAns $env1 -After 'Show-1EScripts'
        $pAfter = ($pp.Output -split '\[driver\] launcher returned')[-1]
        $ps = $pAfter -split 'Publish product pack\s+-\s+tenant\.example\.com'
        Assert ($ps.Count -eq 7) "[$tag] publish: all six runs reached the script ($($ps.Count - 1))"
        if ($ps.Count -ne 7) { Write-Host $pAfter.Substring([Math]::Max(0, $pAfter.Length - 6000)) }
        if ($ps.Count -eq 7) {
            Write-Host (($ps[1] + $ps[2] + $ps[5]) -split "`n" | Where-Object { $_.Trim() -and $_ -notmatch '^\s*\|' } | Select-Object -First 70 | Out-String)
            Assert ($ps[1] -match 'File not found: C:\\nope\\missing\.zip' -and $ps[1] -match 'Not a \.zip file: .*notes\.txt' -and $ps[1] -match 'Check fragment\s+Update\s+Pack-Check-One') "[$tag] publish: quotes stripped, missing file and non-zip re-ask"
            Assert ($ps[1] -match 'Check fragment\s+New\s+Pack-Check-Two' -and $ps[1] -match 'Fix fragment\s+New\s+Pack-Fix-One' -and $ps[1] -match 'Precondition fragment\s+Update\s+Pack-Pre-One' -and $ps[1] -match 'Trigger template\s+Update\s+Pack Trigger' -and $ps[1] -match 'Instruction\s+New\s+Pack-Instr-One\s+\(Pack Set\)' -and $ps[1] -match 'Rule\s+Update\s+Pack Rule Check' -and $ps[1] -match 'Rule\s+New\s+Pack Rule Fix' -and $ps[1] -match 'Policy\s+New\s+Pack Policy') "[$tag] publish: preview marks New/Update by name"
            Assert ($ps[1] -match 'Check fragments\s+2\s+\(1 new, 1 update\)' -and $ps[1] -match 'Instruction sets\s+1\s+\(1 new\)' -and $ps[1] -match 'Total\s+9\s+\(5 new, 4 update\)') "[$tag] publish: preview totals"
            Assert ($ps[1] -match '-Force\)\?\s+\[y/N\]' -and $ps[1] -match 'Publish My Pack\.zip to tenant\.example\.com with -Force\?\s+\[y/N\]' -and $ps[1] -match 'Cancelled, nothing changed' -and $ps[1] -notmatch 'Published\s+-') "[$tag] publish: -Force prompt, confirm N cancels"
            Assert ($ps[2] -match 'Publishing 9/9\s+Policy\s+Pack Policy' -and $ps[2] -match 'Published\s+-\s+My Pack\.zip' -and $ps[2] -match 'Check fragments\s+2 of 2' -and $ps[2] -match 'Instruction sets\s+1\s+created' -and $ps[2] -match 'Rules\s+2 of 2' -and $ps[2] -match 'Policies\s+1 of 1' -and $ps[2] -match 'Failed\s+0') "[$tag] publish: progress line + summary counts"
            Assert ($ps[2] -match "! Trigger template 'Pack Trigger' skipped \(already exists\?\)\s+The remote server returned an error: \(409\) Conflict\." -and $ps[2] -match 'Trigger templates\s+0 of 1\s+\(1 skipped, already exists\)') "[$tag] publish: trigger-template warning"
            Assert ($ps[2] -match 'Details: .*ps1e-publish-\d{8}-\d{6}\.log') "[$tag] publish: details log"
            Assert ($ps[2] -match "Fix rules in policy 'Pack Policy'" -and $ps[2] -match 'Pack Fix 301\s+disabled' -and $ps[2] -match 'Pack Fix 304\s+disabled' -and $ps[2] -match 'Pack Fix 305\s+disabled' -and $ps[2] -notmatch 'Pack Fix 30[23]' -and $ps[2] -match "Enable 3 fix rule\(s\) in policy 'Pack Policy'\?\s+\[y/N\]") "[$tag] publish: lists only the policy's disabled fix rules and asks to enable them"
            Assert ($ps[2] -match 'Enabled\s+Pack Fix 301' -and $ps[2] -match 'Enabled\s+Pack Fix 304' -and $ps[2] -match "\[X\] Rule 'Pack Fix 305'\s+Rule is locked by another user" -and $ps[2] -match 'Fix rules\s+-\s+Pack Policy' -and $ps[2] -match 'Enabled\s+2 of 3' -and $ps[2] -match 'New Fix rules are created disabled') "[$tag] publish: Y enables each rule, one failure doesn't stop the others, summary box"
            Assert ($ps[2] -match "Policy 'Pack Policy' is assigned to:\s+-\s+Pilot devices \(12\)" -and $ps[2] -match "Assign policy 'Pack Policy' to a management group\?\s+\[y/N\]" -and $ps[2] -match '\s11\s+All London' -and $ps[2] -match '\s12\s+Pilot devices\s+\(assigned\)' -and $ps[2] -match 'Unknown Id: 99, x' ) "[$tag] publish: shows current assignments, lists groups with assigned marked, re-asks on unknown Ids"
            Assert ($ps[2] -match "! Pilot devices \(12\)\s+skipped, already assigned" -and $ps[2] -match "\[X\] Management group 'Broken group' \(13\)\s+Access denied" -and $ps[2] -match 'Assigned\s+Sales laptops \(14\)' -and $ps[2] -match 'Assignments\s+-\s+Pack Policy' -and $ps[2] -match 'Assigned\s+1 of 3' -and $ps[2] -match 'Skipped\s+1\s+\(already assigned\)') "[$tag] publish: assigns each pick; already-assigned skipped, a failure doesn't stop the others, summary box"
            Assert ($ps[1] -notmatch 'Enable \d+ fix|Assign policy' -and $ps[5] -notmatch 'Enable \d+ fix|Assign policy') "[$tag] publish: no enable/assign prompts when cancelled or the publish failed"
            Assert ($ps[3] -match 'not-a-pack\.zip does not have the product pack layout' -and $ps[3] -match 'Nothing was published' -and $ps[3] -notmatch '\[y/N\]') "[$tag] publish: non-pack zip stops"
            Assert ($ps[4] -match "inside 'Inner/'" -and $ps[4] -notmatch '\[y/N\]') "[$tag] publish: wrapper folder explained"
            Assert ($ps[5] -match "\[X\] Rule 'Broken Rule'\s+The specified check fragment Frag-BadJson does not exist\s+\(cause: fragment parameters: " -and $ps[5] -match 'Publish failed\s+-\s+fail-pack\.zip' -and $ps[5] -match 'Check fragments\s+1 of 1' -and $ps[5] -match 'Rules\s+0 of 1' -and $ps[5] -match 'Failed\s+1' -and $ps[5] -match 'Not published\s+1' -and $ps[5] -notmatch 'created disabled|Cannot find path') "[$tag] publish: failure shows the error only, missing folders ignored"
            Assert ($ps[6] -match 'Cancelled, nothing changed' -and $ps[6] -cnotmatch 'Preview') "[$tag] publish: Enter on the path cancels"
        }
        Assert ($pp.Result.Patched -eq 'SetFragParamValsForRule' -and $pp.Result.RuleParams -eq 'Pack Rule Check|check=|fix=;Pack Rule Fix|check=Path:C:\x|fix=A:1,B:2') "[$tag] publish: launcher patched the module; 0-, 1- and 2-parameter rules published ($($pp.Result.RuleParams))"
            Assert ($pp.Result.Enabled -eq '301;304' -and $pp.Result.Assigned -eq '9>14') "[$tag] publish: only disabled fix rules enabled ($($pp.Result.Enabled)); assigned ($($pp.Result.Assigned))"
            Assert ($pp.Result.Published -eq 'My Pack.zip|False;fail-pack.zip|True') "[$tag] publish: only confirmed runs published, -Force passed ($($pp.Result.Published))"
        Assert ($pAfter -notmatch 'module noise|Uploading|"json"|launcher error' -and $pp.Result.Remaining -eq 0) "[$tag] publish: no module noise or raw output; all answers consumed ($($pp.Result.Remaining) left; $([regex]::Match($pAfter, '(?i).{0,60}(module noise|Uploading|"json"|launcher error).{0,60}').Value))"
        # Scenario B: wrong owner/repo/ref (404) gives a clear message and no module is loaded
        $b = Invoke-Child $exe "$tag-B" @() @{ PS1E_BASE = "$base/no-such-ref" } 'dot'
        Assert ($b.Output -match 'HTTP 404') "[$tag] missing repo/ref -> HTTP 404 message"
        Assert (-not $b.Result.ModulePath) "[$tag] missing repo/ref -> module not loaded"

        # Scenario C: local-folder base, run as a file, with PS1E_TENANT preset (no login prompt), the module already cached,
        # and Unicode box drawing forced on (exercises the glyph path even though output is redirected)
        Copy-Item -Path (Join-Path $a.AppData 'ps1etoolkit') -Destination (Join-Path $work "$tag-C-localappdata\ps1etoolkit") -Recurse -Force
        $c = Invoke-Child $exe "$tag-C" @("$iApprove", 'q') @{ PS1E_BASE = $serve; PS1E_TENANT = 'local.example.com'; PS1E_UNICODE = '1'; PS1E_ANSI = '1' } 'dot' -After 'Write-Host "[prompt-ret] <$(& prompt)>"; Show-1EScripts'
        $cOut = $c.Output -replace "$([char]27)\[[0-9;]*m", ''
        Assert ($cOut -match 'module/ps1etoolkit.psm1\s+cached') "[$tag] module cache reused on second run"
        Assert ($c.Result.Server -eq 'local.example.com' -and $c.Result.Remaining -eq 0) "[$tag] PS1E_TENANT skips the login prompt"
        Assert ($c.Output.Contains("$([char]27)[38;2;86;182;194m  Approve pending rule revisions") -and $cOut -match 'Approved\s+1') "[$tag] VT console: script uses the launcher's 24-bit colours"
        Assert ($cOut -match 'Tenant\s+https://local\.example\.com' -and $cOut -notmatch 'launcher error') "[$tag] Unicode panel rendered without errors"
        Assert ($c.Output.Contains("$([char]27)[38;2;86;182;194m") -and $c.Output.Contains("$([char]27)[38;2;152;195;121m")) "[$tag] VT console: 24-bit teal + green colours emitted"
        Assert ($c.Output.Contains("[prompt-ret] <$([char]27)[38;2;86;182;194mPs1EToolkit$([char]27)[0m> >")) "[$tag] VT console: prompt is teal 'Ps1EToolkit' + '> '"

        # Scenario R: the real ps1etoolkit module with the committed manifest. Skip login (Q), then menu: list its cmdlets, quit.
        if ($hasRealModule) {
            $ver = (Get-Content (Join-Path $real 'manifest.json') -Raw | ConvertFrom-Json).module.version
            $rr = Invoke-Child $exe "$tag-R" @('q', 'q') @{ PS1E_BASE = $real } 'dot' -After 'Show-1EScripts'
            Assert ($rr.Result.ModulePath -like "$($rr.AppData)\ps1etoolkit\$ver\*") "[$tag] REAL module $ver hash-verified and imported from disk"
            Assert ($rr.Result.Cmd -and $rr.Output -match 'Approve-PendingRuleRevisions') "[$tag] REAL module exposes Get-1EServer; script menu opens"
            Assert ($rr.Output -match "Toolkit\s+$([regex]::Escape($ver))" -and $rr.Output -match 'not connected') "[$tag] REAL module welcome panel (not connected)"
            Assert ($rr.Output -notmatch 'launcher error|script menu error') "[$tag] REAL module run had no launcher errors"
        }
    }

    # Scenario D: tampered module file aborts before import (only needs one engine)
    $badRepo = Join-Path $work 'badrepo'
    Copy-Item $serve $badRepo -Recurse
    Add-Content -LiteralPath (Join-Path $badRepo 'module\ps1etoolkit.psm1') -Value '# tampered'
    $d = Invoke-Child 'powershell.exe' 'D' @() @{ PS1E_BASE = $badRepo } 'dot'
    Assert ($d.Output -match 'SHA256 mismatch for .module/ps1etoolkit.psm1') "[D] tampered module rejected"
    Assert (-not $d.Result.ModulePath) "[D] tampered module not imported"

    $httpLog = Get-Content $log
    Assert (-not ($httpLog -match 'auth=True')) "HTTP log: no Authorization header sent (public repo)"
    Assert ([bool]($httpLog -match 'ua=ps1etoolkit-launcher')) "HTTP log: launcher sends its User-Agent"
} finally {
    try { Invoke-WebRequest "$base/__stop" -UseBasicParsing -TimeoutSec 5 | Out-Null } catch { }
    Wait-Job $server -Timeout 10 | Out-Null
    Stop-Job $server -ErrorAction SilentlyContinue; Remove-Job $server -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($failures.Count) { Write-Host "$($failures.Count) check(s) FAILED" -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green

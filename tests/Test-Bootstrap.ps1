<#
.SYNOPSIS
Offline end-to-end test of bootstrap.ps1. Uses a stub module and a local HTTP server, so GitHub is not needed.

.DESCRIPTION
Copies the repo to a temp folder and adds a stub ps1etoolkit module. The stub's psm1 does the same on-disk
Test-ModuleManifest check as the real module, and its Set-Server just records the server name. The test also adds a
script that it tampers with after hashing. It regenerates manifest.json and serves the copy from a local HttpListener
and runs bootstrap.ps1 through 'irm | iex' in a child Windows PowerShell 5.1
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
FunctionsToExport    = @('Set-Server', 'Get-Server', 'Get-AuthToken', 'Get-Version')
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
function Invoke-Child([string]$Exe, [string]$Name, [string[]]$Answers, [hashtable]$Env, [string]$Mode = 'irm', [string]$After = '') {
    $appData = Join-Path $work "$Name-localappdata"
    New-Item -ItemType Directory -Path $appData -Force | Out-Null
    $result = Join-Path $work "$Name-result.json"
    $driver = Join-Path $work "$Name-driver.ps1"
    $answerList = ($Answers | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
    $envLines = ($Env.GetEnumerator() | ForEach-Object { "`$env:$($_.Key) = '$($_.Value)'" }) -join "`n"
    $run = if ($Mode -eq 'irm') {
        "irm `"`$env:PS1E_BASE/bootstrap.ps1`" | iex"
    } else { ". '$serve\bootstrap.ps1'" }
    Set-Content -LiteralPath $driver -Encoding UTF8 -Value @"
`$env:LOCALAPPDATA = '$appData'
$envLines
`$global:Answers = New-Object System.Collections.Queue
foreach (`$a in @($answerList)) { `$global:Answers.Enqueue(`$a) }
function global:Read-Host { param([Parameter(Position=0)][object]`$Prompt, [switch]`$AsSecureString)
    if (`$global:Answers.Count -eq 0) { throw 'MOCK: no more answers' }
    `$a = `$global:Answers.Dequeue(); Write-Host "[mock] `${Prompt}: `$a"; `$a }
function global:Clear-Host { Write-Host '[mock] Clear-Host' }
$run
Write-Host '[driver] launcher returned'
$After
`$m = @(Get-Module ps1etoolkit)
@{ ModulePath  = if (`$m) { `$m[0].Path } else { `$null }
   ModuleCount = `$m.Count
   Server      = `$global:PS1E_TEST_SERVER
   Remaining   = `$global:Answers.Count
   Menu        = [bool](Get-Command Show-1EScriptMenu -ErrorAction SilentlyContinue) -and [bool](Get-Alias 1emenu -ErrorAction SilentlyContinue)
   Cmd         = [bool](Get-Command Get-1EServer -ErrorAction SilentlyContinue) } | ConvertTo-Json | Set-Content -LiteralPath '$result'
"@
    $out = & $Exe -NoProfile -ExecutionPolicy Bypass -File $driver 2>&1 | Out-String
    $r = if (Test-Path $result) { Get-Content $result -Raw | ConvertFrom-Json } else { $null }
    [pscustomobject]@{ Output = $out; Result = $r; AppData = $appData }
}

$exes = @('powershell.exe')
if (Get-Command pwsh -ErrorAction SilentlyContinue) { $exes += 'pwsh' }

try {
    foreach ($exe in $exes) {
        $tag = if ($exe -eq 'pwsh') { 'ps7' } else { 'ps51' }
        $verOut = & $exe -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'
        Write-Host "`n=== $exe (PowerShell $verOut) ===" -ForegroundColor Cyan

        # Scenario A: happy path via irm | iex. Bad tenant first (retry), then success -> Clear-Host + welcome panel, no menu.
        # Afterwards the driver calls the menu command: each sample script, the tampered script, an invalid choice, and quit.
        $env1 = @{ PS1E_BASE = $base }
        $a = Invoke-Child $exe "$tag-A" @('bad.example.com', 'https://Tenant.Example.com/consumer/', '2', '3', '*Server*', '5', '42', 'q') $env1 -After 'Show-1EScriptMenu; $p = & prompt; Write-Host "[prompt-ret] <$p>"'
        $beforeMenu = ($a.Output -split '\[driver\] launcher returned')[0]
        $afterMenu  = ($a.Output -split '\[driver\] launcher returned')[-1]
        Write-Host (($beforeMenu -split "`n" | Where-Object { $_.Trim() }) | Select-Object -Last 22 | Out-String)
        Assert ($a.Result.ModulePath -like "$($a.AppData)\ps1etoolkit\9.9.9\*") "[$tag] module imported from disk under LOCALAPPDATA ($($a.Result.ModulePath))"
        Assert ($a.Result.Cmd) "[$tag] 1E-prefixed cmdlets available after launcher exits"
        Assert ($a.Result.Server -eq 'Tenant.Example.com') "[$tag] Set-1EServer got normalized host after failed attempt ($($a.Result.Server))"
        Assert ($a.Output -match "Login to 'bad.example.com' failed") "[$tag] failed login reported and retried"
        Assert (([regex]::Matches($beforeMenu, '\[mock\] Clear-Host')).Count -eq 1 -and $beforeMenu.IndexOf('[mock] Clear-Host') -gt $beforeMenu.IndexOf("Login to 'bad.example.com' failed")) "[$tag] screen cleared once, only after the successful login"
        Assert ($beforeMenu -match 'Toolkit\s+9\.9\.9' -and $beforeMenu -match 'launcher http://localhost') "[$tag] welcome: toolkit version + launcher"
        Assert ($beforeMenu -match 'Tenant\s+https://Tenant\.Example\.com') "[$tag] welcome: tenant URL"
        Assert ($beforeMenu -match 'Signed in\s+jane\.doe@contoso\.com') "[$tag] welcome: authenticated user"
        Assert ($beforeMenu -match 'Platform\s+9\.0\.0\.1' -and $beforeMenu -match 'Token\s+expires \d\d:\d\d') "[$tag] welcome: platform version + token expiry"
        Assert ($beforeMenu -match '\* connected' -and $beforeMenu -match 'Shell\s+PowerShell') "[$tag] welcome: connected state + shell"
        Assert ($beforeMenu -notmatch 'ps1etoolkit scripts') "[$tag] no automatic menu after login"
        Assert ($a.Result.Menu) "[$tag] Show-1EScriptMenu / 1emenu available after launcher exits"
        Assert ($afterMenu -match 'Approve-PendingRuleRevisions' -and $afterMenu -match 'Toggle-PolicyRuleDescriptionDot') "[$tag] menu lists the published scripts"
        Assert ($afterMenu -match 'Hello from the ps1etoolkit launcher') "[$tag] menu: sample script 1 ran"
        Assert ($afterMenu -match 'Tachyon server\s+: Tenant.Example.com') "[$tag] script saw the live connection"
        Assert ($afterMenu -match 'Get-1EServer' -and $afterMenu -match 'Set-1EServer') "[$tag] menu: sample script 2 listed module commands"
        Assert ($afterMenu -match 'SHA256 mismatch for .scripts/Zz-Tampered.ps1') "[$tag] tampered script rejected"
        Assert (-not (Test-Path $marker)) "[$tag] tampered script never executed"
        Assert ($afterMenu -match "Invalid choice '42'") "[$tag] invalid menu choice handled"
        Assert ($a.Result.Remaining -eq 0) "[$tag] all mocked answers consumed (menu looped until Q)"
        Assert ($afterMenu -match 'Ps1EToolkit\s*\[prompt-ret\] <> >') "[$tag] prompt is 'Ps1EToolkit> ' after login (console-colour fallback)"

        # Scenario E: skip login with Q (no clear, not-connected panel), then re-run the one-liner in the same window and open the menu
        $e = Invoke-Child $exe "$tag-E" @('q', 'q', 'q') $env1 -After "irm `"`$env:PS1E_BASE/bootstrap.ps1`" | iex; 1emenu; Restore-1EPrompt; Write-Host `"[restored] <`$(& prompt)>`""
        Assert ($e.Output -notmatch '\[mock\] Clear-Host') "[$tag] Q-skip: screen not cleared"
        Assert ($e.Output -match 'Login skipped' -and $e.Output -match 'o not connected' -and $e.Output -notmatch 'Signed in') "[$tag] Q-skip: not-connected panel without user info"
        Assert ($e.Result.ModuleCount -eq 1 -and $e.Output -notmatch '9\.9\.9 9\.9\.9') "[$tag] re-run in same window: one module, version shown once"
        Assert ($e.Result.Menu -and $e.Output -match 'ps1etoolkit scripts' -and $e.Result.Remaining -eq 0) "[$tag] re-run: menu command still works"
        Assert ($e.Output -notmatch 'launcher error|script menu error') "[$tag] re-run: no errors"
        Assert ($e.Output -match '\[restored\] <PS [^>]+> >') "[$tag] Restore-1EPrompt brings back the original prompt after a re-run"

        # Scenario S: session reuse in the same window. Log in; re-run + Enter keeps the session (no re-login, module kept);
        # re-run + 'n' logs in to another tenant; expired token -> no question; PS1E_TENANT same host -> silent reuse, other host -> login.
        $rerun = "irm `"`$env:PS1E_BASE/bootstrap.ps1`" | iex"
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
        # Scenario B: wrong owner/repo/ref (404) gives a clear message and no module is loaded
        $b = Invoke-Child $exe "$tag-B" @() @{ PS1E_BASE = "$base/no-such-ref" } 'dot'
        Assert ($b.Output -match 'HTTP 404') "[$tag] missing repo/ref -> HTTP 404 message"
        Assert (-not $b.Result.ModulePath) "[$tag] missing repo/ref -> module not loaded"

        # Scenario C: local-folder base, run as a file, with PS1E_TENANT preset (no login prompt), the module already cached,
        # and Unicode box drawing forced on (exercises the glyph path even though output is redirected)
        Copy-Item -Path (Join-Path $a.AppData 'ps1etoolkit') -Destination (Join-Path $work "$tag-C-localappdata\ps1etoolkit") -Recurse -Force
        $c = Invoke-Child $exe "$tag-C" @() @{ PS1E_BASE = $serve; PS1E_TENANT = 'local.example.com'; PS1E_UNICODE = '1'; PS1E_ANSI = '1' } 'dot' -After 'Write-Host "[prompt-ret] <$(& prompt)>"'
        $cOut = $c.Output -replace "$([char]27)\[[0-9;]*m", ''
        Assert ($cOut -match 'module/ps1etoolkit.psm1\s+cached') "[$tag] module cache reused on second run"
        Assert ($c.Result.Server -eq 'local.example.com' -and $c.Result.Remaining -eq 0) "[$tag] PS1E_TENANT skips the login prompt"
        Assert ($cOut -match 'Tenant\s+https://local\.example\.com' -and $cOut -notmatch 'launcher error') "[$tag] Unicode panel rendered without errors"
        Assert ($c.Output.Contains("$([char]27)[38;2;86;182;194m") -and $c.Output.Contains("$([char]27)[38;2;152;195;121m")) "[$tag] VT console: 24-bit teal + green colours emitted"
        Assert ($c.Output.Contains("[prompt-ret] <$([char]27)[38;2;86;182;194mPs1EToolkit$([char]27)[0m> >")) "[$tag] VT console: prompt is teal 'Ps1EToolkit' + '> '"

        # Scenario R: the real ps1etoolkit module with the committed manifest. Skip login (Q), then menu: list its cmdlets, quit.
        if ($hasRealModule) {
            $ver = (Get-Content (Join-Path $real 'manifest.json') -Raw | ConvertFrom-Json).module.version
            $rr = Invoke-Child $exe "$tag-R" @('q', '2', '*-1EServer', 'q') @{ PS1E_BASE = $real } 'dot' -After '1emenu'
            Assert ($rr.Result.ModulePath -like "$($rr.AppData)\ps1etoolkit\$ver\*") "[$tag] REAL module $ver hash-verified and imported from disk"
            Assert ($rr.Result.Cmd -and $rr.Output -match 'Set-1EServer') "[$tag] REAL module exposes Get-1EServer/Set-1EServer"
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

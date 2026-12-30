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
FunctionsToExport    = @('Set-Server', 'Get-Server')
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
    $script:TACHYONURL = $Server; $global:PS1E_TEST_SERVER = $Server }
function Get-Server { $script:TACHYONURL }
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
function Invoke-Child([string]$Exe, [string]$Name, [string[]]$Answers, [hashtable]$Env, [string]$Mode = 'irm') {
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
$run
`$m = Get-Module ps1etoolkit
@{ ModulePath = if (`$m) { `$m.Path } else { `$null }
   Server     = `$global:PS1E_TEST_SERVER
   Remaining  = `$global:Answers.Count
   Cmd        = [bool](Get-Command Get-1EServer -ErrorAction SilentlyContinue) } | ConvertTo-Json | Set-Content -LiteralPath '$result'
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

        # Scenario A: full happy path via irm | iex. Bad tenant first (retry), then each script, the tampered script, an invalid choice, and quit.
        $env1 = @{ PS1E_BASE = $base }
        $a = Invoke-Child $exe "$tag-A" @('bad.example.com', 'https://Tenant.Example.com/consumer/', '1', '2', '*Server*', '3', '42', 'q') $env1
        Write-Host ($a.Output -split "`n" | Select-Object -Last 45 | Out-String)
        Assert ($a.Result.ModulePath -like "$($a.AppData)\ps1etoolkit\9.9.9\*") "[$tag] module imported from disk under LOCALAPPDATA ($($a.Result.ModulePath))"
        Assert ($a.Result.Cmd) "[$tag] 1E-prefixed cmdlets available after launcher exits"
        Assert ($a.Result.Server -eq 'Tenant.Example.com') "[$tag] Set-1EServer got normalized host after failed attempt ($($a.Result.Server))"
        Assert ($a.Output -match "Login to 'bad.example.com' failed") "[$tag] failed login reported and retried"
        Assert ($a.Output -match 'Hello from the ps1etoolkit launcher') "[$tag] sample script 1 ran"
        Assert ($a.Output -match 'Tachyon server\s+: Tenant.Example.com') "[$tag] script saw the live connection"
        Assert ($a.Output -match 'Get-1EServer' -and $a.Output -match 'Set-1EServer') "[$tag] sample script 2 listed module commands"
        Assert ($a.Output -match 'SHA256 mismatch for .scripts/Zz-Tampered.ps1') "[$tag] tampered script rejected"
        Assert (-not (Test-Path $marker)) "[$tag] tampered script never executed"
        Assert ($a.Output -match "Invalid choice '42'") "[$tag] invalid menu choice handled"
        Assert ($a.Result.Remaining -eq 0) "[$tag] all mocked answers consumed (menu looped until Q)"

        # Scenario B: wrong owner/repo/ref (404) gives a clear message and no module is loaded
        $b = Invoke-Child $exe "$tag-B" @() @{ PS1E_BASE = "$base/no-such-ref" } 'dot'
        Assert ($b.Output -match 'HTTP 404') "[$tag] missing repo/ref -> HTTP 404 message"
        Assert (-not $b.Result.ModulePath) "[$tag] missing repo/ref -> module not loaded"

        # Scenario C: local-folder base, run as a file, with PS1E_TENANT preset (no login prompt) and the module already cached
        Copy-Item -Path (Join-Path $a.AppData 'ps1etoolkit') -Destination (Join-Path $work "$tag-C-localappdata\ps1etoolkit") -Recurse -Force
        $c = Invoke-Child $exe "$tag-C" @('q') @{ PS1E_BASE = $serve; PS1E_TENANT = 'local.example.com' } 'dot'
        Assert ($c.Output -match 'cached\s+module/ps1etoolkit.psm1') "[$tag] module cache reused on second run"
        Assert ($c.Result.Server -eq 'local.example.com' -and $c.Result.Remaining -eq 0) "[$tag] PS1E_TENANT skips the login prompt"

        # Scenario R: the real ps1etoolkit module with the committed manifest. Skip login (Q), list its cmdlets, quit.
        if ($hasRealModule) {
            $ver = (Get-Content (Join-Path $real 'manifest.json') -Raw | ConvertFrom-Json).module.version
            $rr = Invoke-Child $exe "$tag-R" @('q', '2', '*-1EServer', 'q') @{ PS1E_BASE = $real } 'dot'
            Assert ($rr.Result.ModulePath -like "$($rr.AppData)\ps1etoolkit\$ver\*") "[$tag] REAL module $ver hash-verified and imported from disk"
            Assert ($rr.Result.Cmd -and $rr.Output -match 'Set-1EServer') "[$tag] REAL module exposes Get-1EServer/Set-1EServer"
            Assert ($rr.Output -notmatch 'launcher error') "[$tag] REAL module run had no launcher errors"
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

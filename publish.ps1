<#
.SYNOPSIS
Publishes this folder to GitHub as a public repo, tags the release and smoke-tests the live raw URLs.

.DESCRIPTION
Run from the repo folder on a machine with git and gh, where you are logged in to github.com (gh auth login):
    powershell -NoProfile -ExecutionPolicy Bypass -File .\publish.ps1

Steps: check prerequisites -> git init/commit -> create the repo (or reuse an existing one) and push main ->
create and push the tag -> download bootstrap.ps1/manifest.json from raw.githubusercontent.com and verify every
module and script SHA256 -> print the user one-liner. It does not log in to Tachyon. Safe to re-run.

.PARAMETER ForceTag
Move the tag to the current commit if it already exists elsewhere (local and remote).
#>
[CmdletBinding()]
param(
    [string]$Owner = 'dexadminicloud',
    [string]$Repo  = 'ps1etoolkit-launcher',
    [string]$Tag   = 'v1.2.41',
    [switch]$ForceTag,
    [switch]$SkipSmokeTest,
    # Testing only: alternative base URL for the smoke test instead of raw.githubusercontent.com
    [string]$RawBase
)

# git/gh write progress to stderr. Keep 'Continue' and check $LASTEXITCODE explicitly.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location -LiteralPath $root

function Step([string]$Text) { Write-Host "`n==> $Text" -ForegroundColor Cyan }
function Fail([string]$Text) { Write-Host "ERROR: $Text" -ForegroundColor Red; exit 1 }
function Invoke-Native {
    param([Parameter(Mandatory)][string]$Exe, [Parameter(ValueFromRemainingArguments)][string[]]$Rest)
    & $Exe @Rest
    if ($LASTEXITCODE -ne 0) { Fail "$Exe $($Rest -join ' ') failed (exit $LASTEXITCODE)" }
}

$fullName = "$Owner/$Repo"
$oneLiner = "irm https://raw.githubusercontent.com/$fullName/$Tag/bootstrap.ps1 | iex"
if (-not $RawBase) { $RawBase = "https://raw.githubusercontent.com/$fullName/$Tag" }
$rawBase  = $RawBase.TrimEnd('/')

# ---------------------------------------------------------------- prerequisites
Step 'Checking prerequisites'
foreach ($tool in 'git', 'gh') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { Fail "$tool is not installed or not on PATH." }
}
& gh auth status -h github.com
if ($LASTEXITCODE -ne 0) { Fail 'Not logged in to github.com. Run: gh auth login -h github.com' }

foreach ($f in 'bootstrap.ps1', 'manifest.json', 'module\ps1etoolkit.psd1', 'module\ps1etoolkit.psm1', 'tools\Update-Manifest.ps1', '.gitattributes') {
    if (-not (Test-Path -LiteralPath (Join-Path $root $f))) { Fail "Missing $f. Run this from the repo folder." }
}
$boot = Get-Content -LiteralPath (Join-Path $root 'bootstrap.ps1') -Raw
foreach ($pair in @(@('Owner', $Owner), @('Repo', $Repo), @('Ref', $Tag))) {
    if ($boot -notmatch ("\[string\]\`$" + $pair[0] + "\s*=.*else \{ '" + [regex]::Escape($pair[1]) + "' \}")) {
        Fail "bootstrap.ps1 default `$$($pair[0]) is not '$($pair[1])'. Update it (or pass matching -Owner/-Repo/-Tag)."
    }
}
& (Join-Path $root 'tools\Update-Manifest.ps1') -Check
if ($LASTEXITCODE -ne 0) { Fail 'manifest.json is stale. Run .\tools\Update-Manifest.ps1 first.' }

# ---------------------------------------------------------------- git commit
Step 'Preparing local git repository'
if (-not (Test-Path -LiteralPath (Join-Path $root '.git'))) {
    Invoke-Native git -c init.defaultBranch=main init -q
}
Invoke-Native git config core.autocrlf false
Invoke-Native git config core.safecrlf false

$name  = (& git config user.name)
$email = (& git config user.email)
if (-not $name -or -not $email) {
    $login = (& gh api user --jq .login); $id = (& gh api user --jq .id)
    if (-not $login) { Fail 'Could not read the GitHub user from gh to set the git identity.' }
    if (-not $name)  { Invoke-Native git config user.name $login }
    if (-not $email) { Invoke-Native git config user.email "$id+$login@users.noreply.github.com" }
    Write-Host "Set the repo-local git identity to $login (GitHub noreply email)."
}

Invoke-Native git add -A
$pending = & git status --porcelain
$hasCommit = $true
& git rev-parse --verify --quiet HEAD *> $null
if ($LASTEXITCODE -ne 0) { $hasCommit = $false }
if ($pending -or -not $hasCommit) {
    $msg = if ($hasCommit) { "Update ps1etoolkit launcher ($Tag)" } else { "ps1etoolkit launcher $Tag" }
    Invoke-Native git commit -m $msg -m 'Co-authored-by: Copilot App <223556219+Copilot@users.noreply.github.com>'
} else {
    Write-Host 'Nothing new to commit.'
}
Invoke-Native git branch -M main
$head = (& git rev-parse HEAD).Trim()

# ---------------------------------------------------------------- GitHub repo + push
Step "Publishing to github.com/$fullName"
& gh repo view $fullName --json name *> $null
$repoExists = ($LASTEXITCODE -eq 0)
$remoteUrl = (& git remote get-url origin 2>$null)
if (-not $repoExists) {
    if ($remoteUrl) { Invoke-Native git remote remove origin }
    Invoke-Native gh repo create $fullName --public --description '1E Tachyon PowerShell Toolkit launcher (one-line installer)' --source . --remote origin --push
} else {
    Write-Host 'Repo already exists. Pushing to it.'
    $url = "https://github.com/$fullName.git"
    if (-not $remoteUrl) { Invoke-Native git remote add origin $url }
    elseif ($remoteUrl -notmatch [regex]::Escape($fullName)) { Fail "origin points to $remoteUrl, not $fullName. Fix it with: git remote set-url origin $url" }
    Invoke-Native git push -u origin main
}
$visibility = (& gh repo view $fullName --json visibility --jq .visibility)
if ($visibility -ne 'PUBLIC') { Fail "Repo visibility is '$visibility'. It must be PUBLIC for irm | iex to work (gh repo edit $fullName --visibility public --accept-visibility-change-consequences)." }

# ---------------------------------------------------------------- tag
Step "Tagging $Tag"
$localTag = (& git rev-parse --verify --quiet "refs/tags/$Tag^{commit}" 2>$null)
if ($localTag -and $localTag.Trim() -ne $head) {
    if (-not $ForceTag) { Fail "Tag $Tag already exists on another commit ($($localTag.Trim())). Use a new -Tag (and set `$Ref in bootstrap.ps1), or re-run with -ForceTag." }
    Invoke-Native git tag -f -a $Tag -m "ps1etoolkit launcher $Tag"
} elseif (-not $localTag) {
    Invoke-Native git tag -a $Tag -m "ps1etoolkit launcher $Tag"
} else {
    Write-Host "Tag $Tag already points at HEAD."
}
if ($ForceTag) { Invoke-Native git push -f origin "refs/tags/$Tag" } else { Invoke-Native git push origin "refs/tags/$Tag" }
# Annotated tags: the peeled ref (^{}) carries the commit SHA.
$remoteTag = @(& git ls-remote --tags origin "refs/tags/$Tag" "refs/tags/$Tag^{}")
if (-not ($remoteTag -match "^$head\s")) { Fail "Remote tag $Tag does not point at $head." }

# ---------------------------------------------------------------- live smoke test
if (-not $SkipSmokeTest) {
    Step "Smoke test against $rawBase"
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $tmp = Join-Path $root '.publish-tmp'
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    function Get-Raw([string]$Path) {
        $out = Join-Path $tmp ([IO.Path]::GetFileName($Path))
        for ($i = 1; $i -le 12; $i++) {
            try { Invoke-WebRequest -Uri "$rawBase/$Path" -OutFile $out -UseBasicParsing -ErrorAction Stop; return $out }
            catch { Write-Host "  waiting for raw.githubusercontent.com ($Path, attempt $i/12): $($_.Exception.Message)"; Start-Sleep -Seconds 10 }
        }
        Fail "Could not download $rawBase/$Path"
    }
    $bad = 0
    try {
        $bootRaw = Get-Raw 'bootstrap.ps1'
        if ((Get-FileHash $bootRaw).Hash -eq (Get-FileHash (Join-Path $root 'bootstrap.ps1')).Hash) { Write-Host '  OK  bootstrap.ps1 matches local copy' -ForegroundColor Green }
        else { Write-Host '  BAD bootstrap.ps1 differs from local copy' -ForegroundColor Red; $bad++ }
        try { $null = [ScriptBlock]::Create((Get-Content -LiteralPath $bootRaw -Raw)); Write-Host '  OK  bootstrap.ps1 parses' -ForegroundColor Green }   # parses as iex would, without running it
        catch { Write-Host "  BAD bootstrap.ps1 does not parse: $($_.Exception.Message)" -ForegroundColor Red; $bad++ }

        $manifest = Get-Content -LiteralPath (Get-Raw 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($e in @($manifest.module.files) + @($manifest.scripts | Where-Object { $_ })) {
            $h = (Get-FileHash -LiteralPath (Get-Raw $e.path) -Algorithm SHA256).Hash
            if ($h -eq $e.sha256) { Write-Host "  OK  $($e.path)" -ForegroundColor Green }
            else { Write-Host "  BAD $($e.path) (got $h, manifest $($e.sha256))" -ForegroundColor Red; $bad++ }
        }
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($bad) { Fail "$bad file(s) failed the live hash check. Check .gitattributes / core.autocrlf, then re-run." }
}

Write-Host "`nPublished $fullName@$Tag ($head)." -ForegroundColor Green
Write-Host "Repo: https://github.com/$fullName"
Write-Host "`nUser one-liner (paste in PowerShell):" -ForegroundColor Cyan
Write-Host "  $oneLiner" -ForegroundColor Yellow

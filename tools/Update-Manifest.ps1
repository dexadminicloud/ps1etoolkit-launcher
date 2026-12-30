<#
.SYNOPSIS
Regenerates manifest.json (SHA256 hashes, module version, script list) from module\ and scripts\.

.DESCRIPTION
Run this from any folder after you add, change or remove a file in module\ or scripts\, then commit manifest.json along with those files.
Existing script names and descriptions in manifest.json are kept. A new script gets its name from the file name
and its description from the comment-based help .SYNOPSIS. Edit manifest.json to change either one.

.PARAMETER Check
Only verify. Exits with code 1 if manifest.json is out of date. Useful in CI or as a pre-commit check.

.EXAMPLE
.\tools\Update-Manifest.ps1
#>
[CmdletBinding()]
param(
    [string]$RepoRoot,
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
if (-not $RepoRoot) { $RepoRoot = Split-Path -Parent $PSScriptRoot }
$RepoRoot     = (Resolve-Path -LiteralPath $RepoRoot).ProviderPath
$manifestPath = Join-Path $RepoRoot 'manifest.json'

$old = $null
if (Test-Path -LiteralPath $manifestPath) {
    $old = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-Sha256([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

function Test-NonAsciiWithoutBom([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    return (-not $hasBom) -and ($bytes | Where-Object { $_ -gt 127 } | Select-Object -First 1) -ne $null
}

# ---- module ----
$moduleDir   = Join-Path $RepoRoot 'module'
$moduleFiles = @(Get-ChildItem -LiteralPath $moduleDir -File | Where-Object { $_.Extension -in '.psd1', '.psm1' } | Sort-Object Name)
$version = '0.0.0'
$psd1 = $moduleFiles | Where-Object Extension -eq '.psd1' | Select-Object -First 1
if ($psd1) {
    $version = [string](Import-PowerShellDataFile -LiteralPath $psd1.FullName).ModuleVersion
} else {
    Write-Warning "No module files in $moduleDir yet. Copy ps1etoolkit.psd1/.psm1 there and re-run (see module\README.md)."
}

$module = [ordered]@{
    name    = 'ps1etoolkit'
    version = $version
    files   = @($moduleFiles | ForEach-Object { [ordered]@{ path = "module/$($_.Name)"; sha256 = Get-Sha256 $_.FullName } })
}

# ---- scripts ----
$scriptFiles = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'scripts') -Filter '*.ps1' -File | Sort-Object Name)
$known = @{}
$order = New-Object System.Collections.Generic.List[string]
foreach ($s in @($old.scripts | Where-Object { $_ })) { $known[$s.path] = $s; $order.Add($s.path) }

$byPath = @{}
foreach ($f in $scriptFiles) {
    $path = "scripts/$($f.Name)"
    if (Test-NonAsciiWithoutBom $f.FullName) {
        Write-Warning "$path contains non-ASCII characters but no UTF-8 BOM. Windows PowerShell 5.1 will mis-read it, so save it as 'UTF-8 with BOM'."
    }
    $prev = $known[$path]
    $name = if ($prev -and $prev.name) { $prev.name } else { $f.BaseName }
    $desc = if ($prev -and $prev.description) { $prev.description } else {
        $help = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$null).GetHelpContent()
        if ($help -and $help.Synopsis) { (($help.Synopsis.Trim() -split '\r?\n\s*\r?\n')[0] -replace '\s+', ' ').Trim() } else { '' }
    }
    $byPath[$path] = [ordered]@{ name = $name; description = $desc; path = $path; sha256 = Get-Sha256 $f.FullName }
}

# Keep the existing menu order. New scripts go at the end, alphabetically. Scripts whose files are gone are dropped.
$scripts = @()
foreach ($p in $order) { if ($byPath.ContainsKey($p)) { $scripts += $byPath[$p]; $byPath.Remove($p) } }
foreach ($p in ($byPath.Keys | Sort-Object)) { $scripts += $byPath[$p] }

$manifest = [ordered]@{ schema = 1; module = $module; scripts = $scripts }
$json = ($manifest | ConvertTo-Json -Depth 6) -replace "`r`n", "`n"

if ($Check) {
    $current = if (Test-Path -LiteralPath $manifestPath) { Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json | ConvertTo-Json -Depth 6 -Compress } else { '' }
    if ($current -ne ($manifest | ConvertTo-Json -Depth 6 -Compress)) { Write-Host 'manifest.json is OUT OF DATE. Run tools\Update-Manifest.ps1.' -ForegroundColor Red; exit 1 }
    Write-Host 'manifest.json is up to date.' -ForegroundColor Green
    return
}

[IO.File]::WriteAllText($manifestPath, $json + "`n", (New-Object System.Text.UTF8Encoding $false))
Write-Host "Updated $manifestPath : module $version ($($module.files.Count) files), $($scripts.Count) script(s)." -ForegroundColor Green

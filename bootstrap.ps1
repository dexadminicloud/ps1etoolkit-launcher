<#
    ps1etoolkit launcher - bootstrap.ps1

    Loads the 1E Tachyon PowerShell Toolkit (ps1etoolkit) from this public GitHub repo, logs in to a
    Tachyon tenant, then offers a menu of extra scripts. Each file is SHA256-verified against manifest.json.

    Typical use (see README.md):
      irm https://raw.githubusercontent.com/<owner>/<repo>/<ref>/bootstrap.ps1 | iex

    Optional environment overrides (all optional):
      PS1E_OWNER / PS1E_REPO / PS1E_REF   Override the repo coordinates below.
      PS1E_TENANT                Tachyon server name, so the login prompt is skipped.
      PS1E_BASE                  Testing only: local folder or http(s) base URL that serves the repo files.

    Keep this file plain ASCII without a BOM. Windows PowerShell 5.1 can mis-decode anything else when it is piped through irm | iex.
#>

function Start-PS1ELauncher {
    [CmdletBinding()]
    param(
        # ===================== CONFIGURE THESE THREE VALUES =====================
        [string]$Owner = $(if ($env:PS1E_OWNER) { $env:PS1E_OWNER } else { 'dexadminicloud' }),
        [string]$Repo  = $(if ($env:PS1E_REPO)  { $env:PS1E_REPO }  else { 'ps1etoolkit-launcher' }),
        [string]$Ref   = $(if ($env:PS1E_REF)   { $env:PS1E_REF }   else { 'v1.2.34' }),
        # ========================================================================
        [string]$Tenant  = $env:PS1E_TENANT,
        [string]$BaseUrl = $env:PS1E_BASE
    )

    $callerEAP = $ErrorActionPreference
    $ErrorActionPreference = 'Stop'
    $oldProgress = $ProgressPreference
    $ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow in 5.1 with the progress bar

    try {
        # 1. TLS 1.2 (GitHub rejects older protocols; Windows PowerShell 5.1 may not enable it by default)
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

        $localBase = $BaseUrl -and ($BaseUrl -notmatch '^https?://')
        if (-not $BaseUrl -and [string]::IsNullOrWhiteSpace($Owner)) {
            throw "bootstrap.ps1 is not configured: set `$Owner/`$Repo/`$Ref at the top of Start-PS1ELauncher (or PS1E_OWNER/PS1E_REPO/PS1E_REF)."
        }

        $webBase = if ($BaseUrl) { $BaseUrl.TrimEnd('/') } else { "https://raw.githubusercontent.com/$Owner/$Repo/$Ref" }

        function Get-RepoFile([string]$Path, [string]$OutFile) {
            if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
            if ($localBase) {
                Copy-Item -LiteralPath (Join-Path $BaseUrl ($Path -replace '/', '\')) -Destination $OutFile -Force
                return
            }
            $encPath = ($Path -split '/' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
            try {
                Invoke-WebRequest -Uri "$webBase/$encPath" -OutFile $OutFile -UseBasicParsing -UserAgent 'ps1etoolkit-launcher'
            } catch {
                $err = $_
                $code = $null
                if ($err.Exception.Response) { try { $code = [int]$err.Exception.Response.StatusCode } catch { } }
                $hint = switch ($code) {
                    404 { "not found at $webBase (check owner/repo/ref and that the file is committed)" }
                    default { $err.Exception.Message }
                }
                throw "Download of '$Path' failed (HTTP $code): $hint"
            }
        }

        function Test-FileHash([string]$File, [string]$Expected) {
            if ([string]::IsNullOrWhiteSpace($Expected)) { return $false }
            return (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Expected.Trim()
        }

        function Get-VerifiedFile($Entry, [string]$Target, [string]$StageDir) {
            $tmp = Join-Path $StageDir (Split-Path $Entry.path -Leaf)
            Get-RepoFile -Path $Entry.path -OutFile $tmp
            if (-not (Test-FileHash $tmp $Entry.sha256)) {
                Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
                throw "SHA256 mismatch for '$($Entry.path)'. File rejected (run tools\Update-Manifest.ps1 and commit if this change is intended)."
            }
            Move-Item -LiteralPath $tmp -Destination $Target -Force
        }

        Write-Host ''
        Write-Host "ps1etoolkit launcher  [$(if ($BaseUrl) { $BaseUrl } else { "$Owner/$Repo@$Ref" })]" -ForegroundColor Cyan

        $root      = Join-Path $env:LOCALAPPDATA 'ps1etoolkit'
        $stageDir  = Join-Path $root '.download'
        $scriptDir = Join-Path $root 'scripts'
        foreach ($d in $root, $stageDir, $scriptDir) { New-Item -ItemType Directory -Path $d -Force | Out-Null }

        # Process-scope only: lets the downloaded module and scripts run when the machine policy is Restricted/AllSigned
        if ((Get-ExecutionPolicy) -in 'Restricted', 'AllSigned', 'Undefined') {
            try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force } catch { Write-Warning "Could not relax execution policy for this session: $($_.Exception.Message)" }
        }

        # Manifest
        $manifestFile = Join-Path $stageDir 'manifest.json'
        Get-RepoFile -Path 'manifest.json' -OutFile $manifestFile
        $manifest = Get-Content -LiteralPath $manifestFile -Raw -Encoding UTF8 | ConvertFrom-Json
        $moduleFiles = @($manifest.module.files)
        if ($moduleFiles.Count -eq 0) { throw 'manifest.json lists no module files. Copy the module into module\ and run tools\Update-Manifest.ps1.' }

        # 2. Module: download into %LOCALAPPDATA%\ps1etoolkit\<version>, verify, and import from disk (the psm1 needs its psd1 on disk next to it)
        $modDir = Join-Path $root ([string]$manifest.module.version)
        New-Item -ItemType Directory -Path $modDir -Force | Out-Null
        foreach ($f in $moduleFiles) {
            $target = Join-Path $modDir (Split-Path $f.path -Leaf)
            if ((Test-Path -LiteralPath $target) -and (Test-FileHash $target $f.sha256)) {
                Write-Host "  cached   $($f.path)"
            } else {
                Get-VerifiedFile -Entry $f -Target $target -StageDir $stageDir
                Write-Host "  verified $($f.path)"
            }
        }
        $psd1 = @($moduleFiles | Where-Object { $_.path -like '*.psd1' })[0]
        if (-not $psd1) { throw 'manifest.json module files contain no .psd1.' }
        Push-Location -LiteralPath $modDir
        try {
            Import-Module (Join-Path '.' (Split-Path $psd1.path -Leaf)) -Force -Global -DisableNameChecking
        } finally {
            Pop-Location
        }
        $mod = Get-Module ps1etoolkit
        Write-Host "Loaded ps1etoolkit $($mod.Version) from $modDir" -ForegroundColor Green

        # 3. Log in to the Tachyon tenant (Set-1EServer expects a host name; it adds https:// itself)
        while ($true) {
            if ([string]::IsNullOrWhiteSpace($Tenant)) {
                $Tenant = Read-Host 'Tachyon tenant URL (e.g. tenant.example.com, Q to skip login)'
            }
            if ($Tenant -match '^\s*q\s*$') { Write-Warning 'Login skipped. Scripts that need a connection will fail.'; break }
            $server = ($Tenant.Trim() -replace '^[a-zA-Z]+://', '') -replace '[/?#].*$', ''
            if (-not $server) { $Tenant = $null; continue }
            try {
                Set-1EServer -Server $server -ErrorAction Stop
                Write-Host "Connected to $server" -ForegroundColor Green
                break
            } catch {
                Write-Warning "Login to '$server' failed: $($_.Exception.Message)"
                $Tenant = $null
            }
        }

        # 4. Script menu
        $scripts = @($manifest.scripts | Where-Object { $_ })
        while ($true) {
            Write-Host ''
            Write-Host '==== ps1etoolkit scripts ====' -ForegroundColor Cyan
            for ($i = 0; $i -lt $scripts.Count; $i++) {
                Write-Host ('{0,3}) {1}  - {2}' -f ($i + 1), $scripts[$i].name, $scripts[$i].description)
            }
            if ($scripts.Count -eq 0) { Write-Host '  (no scripts published yet)' }
            Write-Host '  Q) Quit (module stays loaded and connected in this window)'
            $choice = Read-Host 'Select'
            if ($null -eq $choice -or $choice -match '^\s*q') { break }

            $n = 0
            if (-not [int]::TryParse($choice.Trim(), [ref]$n) -or $n -lt 1 -or $n -gt $scripts.Count) {
                Write-Warning "Invalid choice '$choice'."
                continue
            }
            $entry = $scripts[$n - 1]
            try {
                $local = Join-Path $scriptDir (Split-Path $entry.path -Leaf)
                Get-VerifiedFile -Entry $entry -Target $local -StageDir $stageDir
                Write-Host "---- running $($entry.name) (SHA256 verified) ----" -ForegroundColor DarkCyan
                & {
                    $ErrorActionPreference = $callerEAP
                    & $local
                } | Out-Host
            } catch {
                Write-Warning "$($entry.name): $($_.Exception.Message)"
            }
        }
    } catch {
        Write-Host "ps1etoolkit launcher error: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        $ProgressPreference = $oldProgress
        $ErrorActionPreference = $callerEAP
    }
}

Start-PS1ELauncher

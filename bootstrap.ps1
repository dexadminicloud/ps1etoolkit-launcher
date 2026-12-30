<#
    ps1etoolkit launcher - bootstrap.ps1

    Loads the 1E Tachyon PowerShell Toolkit (ps1etoolkit) from this public GitHub repo, logs in to a Tachyon tenant and
    shows a welcome panel. Every downloaded file is SHA256-verified against manifest.json. Afterwards these commands stay
    available in the session:
      Show-1EScripts                     menu of extra scripts from manifest.json
      Connect-1ETenant [-Tenant <host>]  log in again / switch tenant
      Show-1EWelcome                     show the welcome panel again
      Restore-1EPrompt                   put back the original prompt

    Typical use (see README.md):
      irm https://raw.githubusercontent.com/<owner>/<repo>/<ref>/bootstrap.ps1 | iex

    Optional environment overrides (all optional):
      PS1E_OWNER / PS1E_REPO / PS1E_REF   Override the repo coordinates below.
      PS1E_TENANT                Tachyon server name, so the login prompt is skipped.
      PS1E_ASCII=1 / PS1E_UNICODE=1       Force plain ASCII or Unicode box drawing (default: auto-detect).
      PS1E_BASE                  Testing only: local folder or http(s) base URL that serves the repo files.

    Keep this file plain ASCII without a BOM. Windows PowerShell 5.1 can mis-decode anything else when it is piped
    through irm | iex. Unicode glyphs are built at runtime from [char] codes.
#>

function Start-PS1ELauncher {
    [CmdletBinding()]
    param(
        # ===================== CONFIGURE THESE THREE VALUES =====================
        [string]$Owner = $(if ($env:PS1E_OWNER) { $env:PS1E_OWNER } else { 'dexadminicloud' }),
        [string]$Repo  = $(if ($env:PS1E_REPO)  { $env:PS1E_REPO }  else { 'ps1etoolkit-launcher' }),
        [string]$Ref   = $(if ($env:PS1E_REF)   { $env:PS1E_REF }   else { 'v1.2.41' }),
        # ========================================================================
        [string]$Tenant  = $env:PS1E_TENANT,
        [string]$BaseUrl = $env:PS1E_BASE
    )

    # Everything lives in a small in-memory module so the menu/login/welcome commands outlive 'irm | iex'.
    $launcherModule = {
        param($Owner, $Repo, $Ref, $BaseUrl)

        $script:Cfg = @{
            Owner     = $Owner
            Repo      = $Repo
            Ref       = $Ref
            BaseUrl   = $BaseUrl
            LocalBase = [bool]($BaseUrl -and ($BaseUrl -notmatch '^https?://'))
            WebBase   = if ($BaseUrl) { $BaseUrl.TrimEnd('/') } else { "https://raw.githubusercontent.com/$Owner/$Repo/$Ref" }
            Label     = if ($BaseUrl) { $BaseUrl } else { $Ref }
            Root      = Join-Path $env:LOCALAPPDATA 'ps1etoolkit'
        }
        $script:Cfg.StageDir  = Join-Path $script:Cfg.Root '.download'
        $script:Cfg.ScriptDir = Join-Path $script:Cfg.Root 'scripts'
        $script:LastLoginFailed = $false
        $script:BoxOpen = $false

        # ---------------- console styling ----------------
        function Test-UnicodeConsole {
            if ($env:PS1E_ASCII -eq '1') { return $false }
            if ($env:PS1E_UNICODE -eq '1') { return $true }
            try { if ([Console]::IsOutputRedirected) { return $false } } catch { }
            if ($env:WT_SESSION -or $env:TERM_PROGRAM -or $env:ConEmuANSI -eq 'ON') { return $true }
            try { return [Console]::OutputEncoding.CodePage -eq 65001 } catch { return $false }
        }

        function Test-VTConsole {
            if ($env:PS1E_ANSI -eq '0') { return $false }
            if ($env:PS1E_ANSI -eq '1') { return $true }
            try { if ([Console]::IsOutputRedirected) { return $false } } catch { }
            if ($env:WT_SESSION) { return $true }
            try { return [bool]$Host.UI.SupportsVirtualTerminal } catch { return $false }
        }

        # Semantic colours: the One Half Dark tones of the console colours used up to v1.2.35, sent as 24-bit ANSI when the console supports VT so every theme/console looks alike; else the console colour itself
        $script:Pal = @{
            Accent    = @('86;182;194', 'Cyan')
            AccentDim = @('86;182;194', 'DarkCyan')
            Ok        = @('152;195;121', 'Green')
            Value     = @('220;223;228', 'White')
            Muted     = @('90;99;116', 'DarkGray')
            Cmd       = @('229;192;123', 'Yellow')
            Warn      = @('229;192;123', 'Yellow')
            Err       = @('224;108;117', 'Red')
        }
        $script:Esc = [string][char]27
        $script:VT = $false

        function W([string]$Text, [string]$Color = 'Plain', [switch]$NoNewline) {
            $p = $script:Pal[$Color]
            if (-not $p) { Write-Host $Text -NoNewline:$NoNewline }
            elseif ($script:VT) { Write-Host ('{0}[38;2;{1}m{2}{0}[0m' -f $script:Esc, $p[0], $Text) -NoNewline:$NoNewline }
            else { Write-Host $Text -NoNewline:$NoNewline -ForegroundColor $p[1] }
        }

        function Initialize-Style {
            $script:VT = Test-VTConsole
            $u = Test-UnicodeConsole
            $c = { param([int[]]$Codes) -join ($Codes | ForEach-Object { [char]$_ }) }
            $script:G = if ($u) {
                @{ U = $true; TL = & $c 0x256D; TR = & $c 0x256E; BL = & $c 0x2570; BR = & $c 0x256F; H = & $c 0x2500; V = & $c 0x2502
                   LT = & $c 0x251C; RT = & $c 0x2524; Ok = & $c 0x2713; Bad = & $c 0x2717; On = & $c 0x25CF; Off = & $c 0x25CB
                   Dot = & $c 0x00B7; Wait = & $c 0x283F; Ask = '?'; Arrow = & $c 0x203A; Warn = '!'; UpDown = & $c 0x2191, 0x2193 }
            } else {
                @{ U = $false; TL = '+'; TR = '+'; BL = '+'; BR = '+'; H = '-'; V = '|'; LT = '+'; RT = '+'
                   Ok = '[OK]'; Bad = '[X]'; On = '*'; Off = 'o'; Dot = '-'; Wait = '...'; Ask = '?'; Arrow = '>'; Warn = '!'; UpDown = 'Up/Down' }
            }
            $w = 0
            try { $w = [int]$Host.UI.RawUI.WindowSize.Width } catch { }
            if ($w -lt 20) { $w = 80 }
            $script:WinW = $w
            $script:BoxW = [Math]::Max(36, [Math]::Min(72, $w - 2))
        }

        function S([string]$Text, [string]$Color = 'Plain') { [pscustomobject]@{ T = $Text; C = $Color } }

        function Write-Segs([object[]]$Segs, [int]$Max) {
            $used = 0
            foreach ($s in $Segs) {
                $t = $s.T; $room = $Max - $used
                if ($room -le 0) { break }
                if ($t.Length -gt $room) { $t = if ($room -gt 3) { $t.Substring(0, $room - 3) + '...' } else { $t.Substring(0, $room) } }
                W $t $s.C -NoNewline
                $used += $t.Length
            }
            return $used
        }

        function Write-BoxLine([string]$Left, [string]$Title, [object[]]$Right, [string]$End) {
            $g = $script:G
            $rightLen = 0; foreach ($s in $Right) { $rightLen += $s.T.Length }
            $head = if ($Title) { "$Left$($g.H) " } else { $Left }
            $titleText = if ($Title) { "$Title " } else { '' }
            $tail = if ($Right) { 2 + $rightLen } else { 0 }
            $fill = [Math]::Max(1, $script:BoxW - $head.Length - $titleText.Length - $tail - $End.Length)
            W $head 'Muted' -NoNewline
            if ($Title) { W $titleText 'Value' -NoNewline }
            W ($g.H * $fill) 'Muted' -NoNewline
            if ($Right) { Write-Host ' ' -NoNewline; [void](Write-Segs $Right 999); Write-Host ' ' -NoNewline }
            W $End 'Muted'
        }
        function Write-BoxTop([string]$Title, [object[]]$Right) { Write-BoxLine (' ' + $script:G.TL) $Title $Right ($script:G.H + $script:G.TR); $script:BoxOpen = $true }
        function Write-BoxSep([string]$Title) { Write-BoxLine (' ' + $script:G.LT) $Title $null $script:G.RT }
        function Write-BoxBottom { Write-BoxLine (' ' + $script:G.BL) $null $null $script:G.BR; $script:BoxOpen = $false }
        function Write-BoxRow([object[]]$Segs) {
            $inner = $script:BoxW - 3
            W (' ' + $script:G.V) 'Muted' -NoNewline
            $used = Write-Segs $Segs $inner
            Write-Host (' ' * ($inner - $used)) -NoNewline
            W $script:G.V 'Muted'
        }
        function Write-Step([string]$Name, [string]$Status, [bool]$Ok = $true) {
            $g = $script:G
            $mark = if ($Ok) { $g.Ok } else { $g.Bad }
            $lead = "  $mark  "
            $nameW = [Math]::Max(10, $script:BoxW - 3 - $lead.Length - 20)
            Write-BoxRow @((S $lead $(if ($Ok) { 'Ok' } else { 'Err' })), (S ($Name.PadRight($nameW)) 'Value'), (S $Status 'Muted'))
        }
        function Write-Status([string]$Mark, [string]$Text, [string]$Color) { W " $Mark " $Color -NoNewline; W $Text $Color }
        function Write-Prompt([string]$Label, [string]$Hint) {
            W " $($script:G.Ask) " 'Accent' -NoNewline
            W $Label 'Value' -NoNewline
            W "  $Hint $($script:G.Arrow) " 'Muted' -NoNewline
        }

        function Write-Logo {
            $g = $script:G
            Write-Host ''
            if ($g.U -and $script:WinW -ge 80) {
                $map = @{ '#' = [char]0x2588; 'R' = [char]0x2557; 'F' = [char]0x2554; '=' = [char]0x2550; 'I' = [char]0x2551; 'L' = [char]0x255A; 'J' = [char]0x255D }
                $lines = @(
                    '   ##R#######R    ########R ######R  ######R ##R     ##R  ##R##R########R',
                    '  ###I##F====J    L==##F==J##F===##R##F===##R##I     ##I ##FJ##IL==##F==J',
                    '  L##I#####R         ##I   ##I   ##I##I   ##I##I     #####FJ ##I   ##I',
                    '   ##I##F==J         ##I   ##I   ##I##I   ##I##I     ##F=##R ##I   ##I',
                    '   ##I#######R       ##I   L######FJL######FJ#######R##I  ##R##I   ##I',
                    '   L=JL======J       L=J    L=====J  L=====J L======JL=J  L=JL=J   L=J')
                for ($i = 0; $i -lt $lines.Count; $i++) {
                    $sb = New-Object System.Text.StringBuilder
                    foreach ($ch in $lines[$i].ToCharArray()) { if ($map.ContainsKey([string]$ch)) { [void]$sb.Append($map[[string]$ch]) } else { [void]$sb.Append($ch) } }
                    W $sb.ToString() $(if ($i -lt 3) { 'Accent' } else { 'AccentDim' })
                }
            } elseif (-not $g.U -and $script:WinW -ge 60) {
                $lines = @(
                    '     _ _____   _____ ___   ___  _    _  _____ _____',
                    '    / | ____| |_   _/ _ \ / _ \| |  | |/ /_ _|_   _|',
                    '    | |  _|     | || | | | | | | |  | '' / | |  | |',
                    '    | | |___    | || |_| | |_| | |__| . \ | |  | |',
                    '    |_|_____|   |_| \___/ \___/|____|_|\_\___| |_|')
                for ($i = 0; $i -lt $lines.Count; $i++) { W $lines[$i] $(if ($i -lt 3) { 'Accent' } else { 'AccentDim' }) }
            } else {
                W '  1E TOOLKIT' 'Accent'
            }
            W "  PowerShell Toolkit launcher  $($g.Dot)  $($script:Cfg.Label)" 'Muted'
            Write-Host ''
        }

        # ---------------- download + verify ----------------
        function Get-RepoFile([string]$Path, [string]$OutFile) {
            if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
            if ($script:Cfg.LocalBase) {
                Copy-Item -LiteralPath (Join-Path $script:Cfg.BaseUrl ($Path -replace '/', '\')) -Destination $OutFile -Force
                return
            }
            $encPath = ($Path -split '/' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
            try {
                Invoke-WebRequest -Uri "$($script:Cfg.WebBase)/$encPath" -OutFile $OutFile -UseBasicParsing -UserAgent 'ps1etoolkit-launcher'
            } catch {
                $err = $_
                $code = $null
                if ($err.Exception.Response) { try { $code = [int]$err.Exception.Response.StatusCode } catch { } }
                $hint = switch ($code) {
                    404 { "not found (check the release tag and that the file is committed)" }
                    default { $err.Exception.Message }
                }
                throw "Download of '$Path' failed (HTTP $code): $hint"
            }
        }

        function Test-FileHash([string]$File, [string]$Expected) {
            if ([string]::IsNullOrWhiteSpace($Expected)) { return $false }
            return (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Expected.Trim()
        }

        function Get-VerifiedFile($Entry, [string]$Target) {
            $tmp = Join-Path $script:Cfg.StageDir (Split-Path $Entry.path -Leaf)
            Get-RepoFile -Path $Entry.path -OutFile $tmp
            if (-not (Test-FileHash $tmp $Entry.sha256)) {
                Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
                throw "SHA256 mismatch for '$($Entry.path)'. File rejected (run tools\Update-Manifest.ps1 and commit if this change is intended)."
            }
            Move-Item -LiteralPath $tmp -Destination $Target -Force
        }

        function Get-Manifest {
            foreach ($d in $script:Cfg.Root, $script:Cfg.StageDir, $script:Cfg.ScriptDir) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
            $file = Join-Path $script:Cfg.StageDir 'manifest.json'
            Get-RepoFile -Path 'manifest.json' -OutFile $file
            return Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
        }

        # ---------------- welcome panel ----------------
        function Get-LoadedToolkit { Get-Module ps1etoolkit | Sort-Object Version -Descending | Select-Object -First 1 }

        # Work around a ps1etoolkit bug without touching the (hash-pinned) module file: its private SetFragParamValsForRule
        # sets ParameterJson to $null for a fragment without parameters in PS 5.1 (an empty array piped to ConvertTo-Json gives
        # no output), so RuleFromXml then fails with a misleading "fragment ... does not exist". Replace it in the module's
        # script scope, where RuleFromXml resolves it, with a version that always keeps ParameterJson a JSON array.
        function Repair-ToolkitModule($Module) {
            if (-not $Module) { return }
            try {
                & $Module {
                    if (-not (Test-Path function:script:SetFragParamValsForRule)) { return }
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

        function Show-1EWelcome {
            [CmdletBinding()] param()
            if (-not $script:G) { Initialize-Style }
            $g = $script:G
            $rows = New-Object System.Collections.Generic.List[object]
            function Add-Row([string]$Label, [string]$Value) { if (-not [string]::IsNullOrWhiteSpace($Value)) { $rows.Add(@($Label, $Value)) } }

            $mod = $null; try { $mod = Get-LoadedToolkit } catch { }
            $server = $null
            try { if (Get-Command Get-1EServer -ErrorAction SilentlyContinue) { $server = [string](Get-1EServer -ErrorAction Stop) } } catch { }
            $connected = (-not [string]::IsNullOrWhiteSpace($server)) -and -not $script:LastLoginFailed

            try {
                $tk = if ($mod) { [string]$mod.Version } else { 'not loaded' }
                Add-Row 'Toolkit' "$tk   $($g.Dot)  launcher $(if ($script:Cfg.BaseUrl) { $script:Cfg.BaseUrl } else { $script:Cfg.Ref })"
            } catch { }
            if ($connected) {
                try { Add-Row 'Tenant' $(if ($server -match '^[a-zA-Z]+://') { $server } else { "https://$server" }) } catch { }
                try { if (Get-Command Get-1EVersion -ErrorAction SilentlyContinue) { Add-Row 'Platform' ([string](Get-1EVersion -ErrorAction Stop)) } } catch { }
                $tok = $null
                try { if (Get-Command Get-1EAuthToken -ErrorAction SilentlyContinue) { $tok = Get-1EAuthToken -ErrorAction Stop } } catch { }
                try {
                    if ($tok -and $tok.IssuePrincipal) { Add-Row 'Signed in' ([string]$tok.IssuePrincipal) }
                    elseif (-not ($tok -and $tok.Token)) { Add-Row 'Signed in' "$env:USERDOMAIN\$env:USERNAME (Windows / NTLM)" }
                } catch { }
                try {
                    if ($tok -and $tok.ExpiryTime) {
                        $exp = ([DateTime]$tok.ExpiryTime).ToUniversalTime()
                        $mins = [int][Math]::Floor(($exp - [DateTime]::UtcNow).TotalMinutes)
                        $left = if ($mins -lt 0) { 'expired' } elseif ($mins -ge 60) { 'in {0} h {1} min' -f [Math]::Floor($mins / 60), ($mins % 60) } else { "in $mins min" }
                        Add-Row 'Token' ('expires {0}  ({1})' -f $exp.ToLocalTime().ToString('HH:mm', [Globalization.CultureInfo]::InvariantCulture), $left)
                    }
                } catch { }
            } else {
                Add-Row 'Tenant' 'not connected - run Connect-1ETenant'
            }
            try { Add-Row 'Shell' ("PowerShell {0} {1}  {2}  {3}\{4}" -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition, $g.Dot, $env:USERDOMAIN, $env:USERNAME) } catch { }

            $state = if ($connected) { S "$($g.On) connected" 'Ok' } else { S "$($g.Off) not connected" 'Warn' }
            Write-BoxTop '1E PowerShell Toolkit' @($state)
            Write-BoxRow @()
            foreach ($r in $rows) { Write-BoxRow @((S ('  ' + $r[0].PadRight(12)) 'Accent'), (S $r[1] 'Value')) }
            Write-BoxRow @()
            Write-BoxSep 'Get started'
            $hints = @(
                @('Show-1EScripts', 'script menu'),
                @('Get-Command -Module ps1etoolkit', 'all toolkit cmdlets'),
                @('Get-Help <cmdlet> -Examples', 'help & examples'),
                @('Connect-1ETenant', 'switch tenant / sign in again'),
                @('Show-1EWelcome', 'show this panel again'))
            foreach ($h in $hints) { Write-BoxRow @((S ('  ' + $h[0].PadRight(34)) 'Cmd'), (S $h[1] 'Muted')) }
            Write-BoxBottom
            Write-Host ''
        }

        # ---------------- login ----------------
        function ConvertTo-TenantHost([string]$Tenant) { if ($Tenant) { ($Tenant.Trim() -replace '^[a-zA-Z]+://', '') -replace '[/?#].*$', '' } }

        # Recent tenants: hosts of successful logins, newest first, at most 10, in %LOCALAPPDATA%\ps1etoolkit\recent-tenants.json.
        # A missing or unreadable file is an empty list, never an error.
        function Get-RecentTenantFile { Join-Path $script:Cfg.Root 'recent-tenants.json' }
        function Get-RecentTenants {
            $list = New-Object System.Collections.Generic.List[string]
            try {
                $file = Get-RecentTenantFile
                if (Test-Path -LiteralPath $file) {
                    $data = [IO.File]::ReadAllText($file) | ConvertFrom-Json -ErrorAction Stop
                    foreach ($item in $data) {
                        $h = ConvertTo-TenantHost ([string]$item)
                        if ($h -and $h -match '^[A-Za-z0-9.-]+(:\d+)?$') {
                            $h = $h.ToLowerInvariant()
                            if (-not $list.Contains($h)) { $list.Add($h) }
                        }
                        if ($list.Count -ge 10) { break }
                    }
                }
            } catch { $list.Clear() }
            , $list.ToArray()
        }
        function Save-RecentTenant([string]$Server) {
            try {
                $h = ConvertTo-TenantHost $Server
                if (-not $h) { return }
                $h = $h.ToLowerInvariant()
                $old = Get-RecentTenants
                $list = @(@($h) + @($old | Where-Object { $_ -ne $h }) | Select-Object -First 10)
                New-Item -ItemType Directory -Path $script:Cfg.Root -Force | Out-Null
                [IO.File]::WriteAllText((Get-RecentTenantFile), (ConvertTo-Json -InputObject $list -Compress), (New-Object Text.UTF8Encoding $false))
            } catch { }
        }

        # Tenant input. Read-Host shares the console history, so Up would recall every earlier answer (y/n, menu numbers, q).
        # In a real console a small line editor is used instead; its Up/Down history holds only the recent tenants.
        # Without one (redirected input, ISE and other hosts, or PS1E_READKEY=0) it falls back to Read-Host.
        function Test-KeyInput {
            if ($env:PS1E_READKEY -eq '0') { return $false }
            if ($Host.Name -ne 'ConsoleHost') { return $false }
            try { return -not [Console]::IsInputRedirected } catch { return $false }
        }

        # Applies one key to the edit state @{ Buf; Pos; Hist; Draft }. Returns 'submit', 'changed', 'moved' or 'none'.
        function Step-TenantEdit($St, [ConsoleKey]$Key, [char]$Char, [string[]]$Recent) {
            $n = @($Recent | Where-Object { $_ }).Count
            switch ($Key) {
                'Enter'      { return 'submit' }
                'Escape'     { $St.Buf = ''; $St.Pos = 0; $St.Hist = -1; $St.Draft = ''; return 'changed' }
                'Backspace'  { if ($St.Pos -gt 0) { $St.Buf = $St.Buf.Remove($St.Pos - 1, 1); $St.Pos--; return 'changed' }; return 'none' }
                'Delete'     { if ($St.Pos -lt $St.Buf.Length) { $St.Buf = $St.Buf.Remove($St.Pos, 1); return 'changed' }; return 'none' }
                'LeftArrow'  { if ($St.Pos -gt 0) { $St.Pos-- }; return 'moved' }
                'RightArrow' { if ($St.Pos -lt $St.Buf.Length) { $St.Pos++ }; return 'moved' }
                'Home'       { $St.Pos = 0; return 'moved' }
                'End'        { $St.Pos = $St.Buf.Length; return 'moved' }
                'UpArrow' {
                    if ($St.Hist -ge $n - 1) { return 'none' }
                    if ($St.Hist -eq -1) { $St.Draft = $St.Buf }
                    $St.Hist++; $St.Buf = $Recent[$St.Hist]; $St.Pos = $St.Buf.Length; return 'changed'
                }
                'DownArrow' {
                    if ($St.Hist -lt 0) { return 'none' }
                    $St.Hist--
                    $St.Buf = if ($St.Hist -lt 0) { $St.Draft } else { $Recent[$St.Hist] }
                    $St.Pos = $St.Buf.Length; return 'changed'
                }
            }
            if ([int]$Char -ge 32 -and -not [char]::IsControl($Char)) {
                $St.Buf = $St.Buf.Insert($St.Pos, [string]$Char); $St.Pos++; return 'changed'
            }
            return 'none'
        }

        function Read-TenantLine([string[]]$Recent) {
            $st = @{ Buf = ''; Pos = 0; Hist = -1; Draft = '' }
            $left = [Console]::CursorLeft; $top = [Console]::CursorTop; $drawn = 0
            $setPos = {
                param([int]$i)
                $w = [Console]::BufferWidth; $a = $left + $i
                [Console]::SetCursorPosition($a % $w, [int][Math]::Min([Console]::BufferHeight - 1, $top + [Math]::Floor($a / $w)))
            }
            while ($true) {
                $k = [Console]::ReadKey($true)
                $r = Step-TenantEdit $st $k.Key $k.KeyChar $Recent
                if ($r -eq 'submit') { & $setPos $st.Buf.Length; [Console]::WriteLine(); return $st.Buf }
                if ($r -eq 'changed') {
                    & $setPos 0
                    $text = $st.Buf + (' ' * [Math]::Max(0, $drawn - $st.Buf.Length))
                    [Console]::Write($text)
                    $drawn = $st.Buf.Length
                    # Writing past the last buffer row scrolls the console up; keep the start row in step
                    $over = $top + [Math]::Floor(($left + $text.Length) / [Console]::BufferWidth) - ([Console]::BufferHeight - 1)
                    if ($over -gt 0) { $top = [Math]::Max(0, $top - $over) }
                }
                if ($r -eq 'changed' -or $r -eq 'moved') { & $setPos $st.Pos }
            }
        }

        function Read-TenantInput([string[]]$Recent) {
            if (Test-KeyInput) {
                try { return (Read-TenantLine $Recent) }
                catch [System.InvalidOperationException] { }
                catch [System.IO.IOException] { }
            }
            Read-Host
        }

        # An active session = a server is set and the module holds a token that is still valid for at least a minute.
        # ps1etoolkit keeps the server and token in module memory only, so this exists only in the same PowerShell window.
        function Get-ActiveSession {
            try {
                if (-not (Get-Command Get-1EServer -ErrorAction SilentlyContinue) -or -not (Get-Command Get-1EAuthToken -ErrorAction SilentlyContinue)) { return $null }
                $server = [string](Get-1EServer -ErrorAction Stop)
                if ([string]::IsNullOrWhiteSpace($server)) { return $null }
                $tok = Get-1EAuthToken -ErrorAction Stop
                if (-not $tok -or [string]::IsNullOrEmpty([string]$tok.Token) -or -not $tok.ExpiryTime) { return $null }
                $exp = ([DateTime]$tok.ExpiryTime).ToUniversalTime()
                if ($exp -le [DateTime]::UtcNow.AddMinutes(1)) { return $null }
                [pscustomobject]@{ Server = $server; Principal = [string]$tok.IssuePrincipal; Expiry = $exp }
            } catch { return $null }
        }

        # After a successful login / kept session: clear the launcher output, then logo + welcome panel
        function Show-1EHome {
            try { Clear-Host } catch { }
            Write-Logo
            Show-1EWelcome
        }

        function Use-ActiveSession {
            $script:LastLoginFailed = $false
            Show-1EHome
        }

        # Returns $true when the existing session was kept (welcome shown), $false to continue with the normal login.
        function Resume-ActiveSession([string]$Tenant) {
            $s = Get-ActiveSession
            if (-not $s) { return $false }
            if ($Tenant) {
                # PS1E_TENANT / -Tenant: keep the session silently if it's the same tenant, otherwise log in to the requested one
                if ((ConvertTo-TenantHost $Tenant) -ieq (ConvertTo-TenantHost $s.Server)) { Use-ActiveSession; return $true }
                return $false
            }
            $who = if ($s.Principal) { $s.Principal } else { 'current user' }
            $at = $s.Expiry.ToLocalTime().ToString('HH:mm', [Globalization.CultureInfo]::InvariantCulture)
            Write-Prompt "Continue as $who on $(ConvertTo-TenantHost $s.Server)" "(expires $at) [Y/n]"
            $answer = Read-Host
            if ($null -eq $answer -or $answer -match '^\s*(y(es)?)?\s*$') { Use-ActiveSession; return $true }
            return $false
        }
        function Connect-1ETenant {
            [CmdletBinding()]
            param([Parameter(Position = 0)][string]$Tenant)
            if (-not $script:G) { Initialize-Style }
            $g = $script:G
            if (-not (Get-Command Set-1EServer -ErrorAction SilentlyContinue)) { Write-Status $g.Bad 'ps1etoolkit is not loaded (Set-1EServer not found).' 'Err'; return $false }
            while ($true) {
                if ([string]::IsNullOrWhiteSpace($Tenant)) {
                    $recent = Get-RecentTenants
                    $hint = if ($recent.Count -eq 0) { '(e.g. tenant.example.com, Q to skip)' }
                            elseif (Test-KeyInput) { "(Enter = $($recent[0]), $($g.UpDown) recent, Q to skip)" }
                            else { "(Enter = $($recent[0]), Q to skip)" }
                    Write-Prompt 'Tachyon tenant' $hint
                    $Tenant = Read-TenantInput $recent
                    if ($null -ne $Tenant -and $Tenant.Trim() -eq '' -and $recent.Count -gt 0) { $Tenant = $recent[0] }
                }
                if ($null -eq $Tenant -or $Tenant -match '^\s*q\s*$') {
                    Write-Status $g.Warn 'Login skipped. Scripts that need a connection will fail.' 'Warn'
                    return $false
                }
                $server = ConvertTo-TenantHost $Tenant
                if (-not $server) { $Tenant = $null; continue }
                Write-Status $g.Wait "Signing in to $server - complete sign-in in your browser if prompted..." 'AccentDim'
                try {
                    Set-1EServer -Server $server -ErrorAction Stop
                    $script:LastLoginFailed = $false
                    Save-RecentTenant $server
                    Show-1EHome
                    return $true
                } catch {
                    $script:LastLoginFailed = $true
                    Write-Status $g.Bad "Login to '$server' failed: $($_.Exception.Message)" 'Err'
                    $Tenant = $null
                }
            }
        }

        # ---------------- script menu ----------------
        function Split-Text([string]$Text, [int]$Width) {
            $lines = New-Object System.Collections.Generic.List[string]
            $cur = ''
            foreach ($word in ($Text -split '\s+' | Where-Object { $_ })) {
                while ($word.Length -gt $Width) {
                    if ($cur) { $lines.Add($cur); $cur = '' }
                    $lines.Add($word.Substring(0, $Width)); $word = $word.Substring($Width)
                }
                if (-not $cur) { $cur = $word }
                elseif ($cur.Length + 1 + $word.Length -le $Width) { $cur = "$cur $word" }
                else { $lines.Add($cur); $cur = $word }
            }
            if ($cur -or $lines.Count -eq 0) { $lines.Add($cur) }
            return ,$lines.ToArray()
        }

        # The menu uses the whole console width so descriptions are not cut; long ones wrap under the description column
        # (or under the name when the window is too narrow for a side-by-side column).
        function Write-ScriptMenu([object[]]$Scripts, [int]$NameW) {
            $saved = $script:BoxW
            try {
                $script:BoxW = [Math]::Max(36, $script:WinW - 2)
                $inner = $script:BoxW - 3
                $lead = 6; $col = $lead + $NameW + 2
                $descW = $inner - $col - 1
                $stacked = $descW -lt 24
                if ($stacked) { $descW = $inner - 9 }
                Write-BoxTop 'ps1etoolkit scripts' $null
                for ($i = 0; $i -lt $Scripts.Count; $i++) {
                    $name = [string]$Scripts[$i].name
                    $desc = Split-Text ([string]$Scripts[$i].description) $descW
                    $num = S ('  {0,2}  ' -f ($i + 1)) 'Cmd'
                    if ($stacked) {
                        Write-BoxRow @($num, (S $name 'Value'))
                        foreach ($d in $desc) { if ($d) { Write-BoxRow @((S (' ' * 8) 'Plain'), (S $d 'Muted')) } }
                    } else {
                        Write-BoxRow @($num, (S ($name.PadRight($NameW + 2)) 'Value'), (S $desc[0] 'Muted'))
                        for ($k = 1; $k -lt $desc.Count; $k++) { Write-BoxRow @((S (' ' * $col) 'Plain'), (S $desc[$k] 'Muted')) }
                    }
                }
                if ($Scripts.Count -eq 0) { Write-BoxRow @((S '  (no scripts published yet)' 'Muted')) }
                $q = if ($stacked) { 'Quit' } else { 'Quit'.PadRight($NameW + 2) }
                Write-BoxRow @((S '   Q  ' 'Cmd'), (S $q 'Value'), (S $(if ($stacked) { '' } else { 'module stays loaded and connected' }) 'Muted'))
                Write-BoxBottom
            } finally {
                $script:BoxW = $saved
            }
        }

        function Show-1EScripts {
            [CmdletBinding()] param()
            $callerEAP = $ErrorActionPreference
            $ErrorActionPreference = 'Stop'
            $oldProgress = $ProgressPreference
            $ProgressPreference = 'SilentlyContinue'
            try {
                Initialize-Style
                $g = $script:G
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
                $manifest = Get-Manifest
                $scripts = @($manifest.scripts | Where-Object { $_ })
                $nameW = 10; foreach ($s in $scripts) { $nameW = [Math]::Max($nameW, ([string]$s.name).Length) }
                while ($true) {
                    Write-Host ''
                    Write-ScriptMenu $scripts $nameW
                    # Enter on its own just asks again (no message, no redraw)
                    do {
                        Write-Prompt 'Select' ''
                        $choice = Read-Host
                    } while ($null -ne $choice -and $choice.Trim() -eq '')
                    if ($null -eq $choice -or $choice -match '^\s*q') { break }

                    $n = 0
                    if (-not [int]::TryParse($choice.Trim(), [ref]$n) -or $n -lt 1 -or $n -gt $scripts.Count) {
                        Write-Status $g.Warn "Invalid choice '$choice'." 'Warn'
                        continue
                    }
                    $entry = $scripts[$n - 1]
                    try {
                        $local = Join-Path $script:Cfg.ScriptDir (Split-Path $entry.path -Leaf)
                        Get-VerifiedFile -Entry $entry -Target $local
                        Write-Status $g.Ok "$($entry.name)  SHA256 verified - running" 'Ok'
                        W (' ' + $g.H * ($script:BoxW - 1)) 'Muted'
                        try {
                            & {
                                $ErrorActionPreference = $callerEAP
                                & $local
                            } | Out-Host
                        } finally {
                            W (' ' + $g.H * ($script:BoxW - 1)) 'Muted'
                        }
                    } catch {
                        Write-Status $g.Bad "$($entry.name): $($_.Exception.Message)" 'Err'
                    }
                }
            } catch {
                W "ps1etoolkit script menu error: $($_.Exception.Message)" 'Err'
            } finally {
                $ProgressPreference = $oldProgress
                $ErrorActionPreference = $callerEAP
            }
        }

        # ---------------- prompt ----------------
        # The original prompt is saved once per window (re-runs keep the first saved copy) so Restore-1EPrompt can put it back.
        function Set-1EPrompt {
            if (-not (Get-Variable -Name PS1EOriginalPrompt -Scope Global -ErrorAction SilentlyContinue)) {
                $cur = Get-Item -Path function:\prompt -ErrorAction SilentlyContinue
                $global:PS1EOriginalPrompt = if ($cur) { $cur.ScriptBlock } else { $null }
            }
            $src = if ($script:VT) { '"$([char]27)[38;2;' + $script:Pal.Accent[0] + 'mPs1EToolkit$([char]27)[0m> "' }
                   else { "Write-Host 'Ps1EToolkit' -NoNewline -ForegroundColor $($script:Pal.Accent[1]); '> '" }
            Set-Item -Path function:global:prompt -Value ([scriptblock]::Create($src))
        }

        function Restore-1EPrompt {
            [CmdletBinding()] param()
            $v = Get-Variable -Name PS1EOriginalPrompt -Scope Global -ErrorAction SilentlyContinue
            if (-not $v) { return }
            $orig = if ($v.Value) { $v.Value } else { [scriptblock]::Create('"PS $($executionContext.SessionState.Path.CurrentLocation)$(''>'' * ($nestedPromptLevel + 1)) "') }
            Set-Item -Path function:global:prompt -Value $orig
            Remove-Variable -Name PS1EOriginalPrompt -Scope Global
        }

        # ---------------- first run ----------------
        function Invoke-PS1ELauncherCore([string]$Tenant) {
            $callerEAP = $ErrorActionPreference
            $ErrorActionPreference = 'Stop'
            $oldProgress = $ProgressPreference
            $ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow in 5.1 with the progress bar
            try {
                Initialize-Style
                Write-Logo
                if (-not $script:Cfg.BaseUrl -and [string]::IsNullOrWhiteSpace($script:Cfg.Owner)) {
                    throw "bootstrap.ps1 is not configured: set `$Owner/`$Repo/`$Ref at the top of Start-PS1ELauncher (or PS1E_OWNER/PS1E_REPO/PS1E_REF)."
                }
                Write-BoxTop 'Preparing' $null

                # 1. TLS 1.2 (GitHub rejects older protocols; Windows PowerShell 5.1 may not enable it by default)
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
                Write-Step 'TLS 1.2 enabled' ''

                # Process-scope only: lets the downloaded module and scripts run when the machine policy is Restricted/AllSigned
                if ((Get-ExecutionPolicy) -in 'Restricted', 'AllSigned', 'Undefined') {
                    try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force } catch { Write-Step 'Execution policy' 'not relaxed' $false }
                }

                $manifest = Get-Manifest
                Write-Step 'manifest.json' 'downloaded'
                $moduleFiles = @($manifest.module.files)
                if ($moduleFiles.Count -eq 0) { throw 'manifest.json lists no module files. Copy the module into module\ and run tools\Update-Manifest.ps1.' }

                # 2. Module: download into %LOCALAPPDATA%\ps1etoolkit\<version>, verify, and import from disk (the psm1 needs its psd1 on disk next to it)
                $modDir = Join-Path $script:Cfg.Root ([string]$manifest.module.version)
                New-Item -ItemType Directory -Path $modDir -Force | Out-Null
                $downloaded = $false
                foreach ($f in $moduleFiles) {
                    $target = Join-Path $modDir (Split-Path $f.path -Leaf)
                    if ((Test-Path -LiteralPath $target) -and (Test-FileHash $target $f.sha256)) {
                        Write-Step $f.path "cached $($script:G.Dot) SHA256"
                    } else {
                        try { Get-VerifiedFile -Entry $f -Target $target } catch { Write-Step $f.path 'rejected' $false; throw }
                        Write-Step $f.path "downloaded $($script:G.Dot) SHA256"
                        $downloaded = $true
                    }
                }
                $psd1 = @($moduleFiles | Where-Object { $_.path -like '*.psd1' })[0]
                if (-not $psd1) { throw 'manifest.json module files contain no .psd1.' }
                # Re-running the one-liner in the same window: if this exact cached version is already loaded, keep it so its
                # login session (held in module memory) survives. Otherwise unload any previous copy so only one ps1etoolkit is loaded.
                $mod = Get-LoadedToolkit
                $keep = $mod -and -not $downloaded -and ([string]$mod.Version -eq [string]$manifest.module.version) -and
                        ([string]$mod.ModuleBase).TrimEnd('\') -ieq $modDir.TrimEnd('\') -and @(Get-Module ps1etoolkit).Count -eq 1
                if ($keep) {
                    Write-Step "ps1etoolkit $($mod.Version) already loaded" ''
                } else {
                    Get-Module ps1etoolkit | Remove-Module -Force -ErrorAction SilentlyContinue
                    Push-Location -LiteralPath $modDir
                    try {
                        $mod = Import-Module (Join-Path '.' (Split-Path $psd1.path -Leaf)) -Force -Global -DisableNameChecking -PassThru |
                            Where-Object { $_.Name -eq 'ps1etoolkit' } | Select-Object -First 1
                    } finally {
                        Pop-Location
                    }
                    if (-not $mod) { $mod = Get-LoadedToolkit }
                    Write-Step "ps1etoolkit $($mod.Version) imported" ''
                }
                Repair-ToolkitModule $mod
                Write-BoxBottom
                Write-Host ''

                # 3. Reuse an unexpired session from this window, or log in (Set-1EServer expects a host name; it adds https:// itself).
                #    Success clears the screen and shows the welcome panel.
                $ErrorActionPreference = $callerEAP
                if (-not (Resume-ActiveSession $Tenant) -and -not (Connect-1ETenant -Tenant $Tenant)) {
                    Write-Host ''
                    Show-1EWelcome
                }
                try { Set-1EPrompt } catch { }
            } catch {
                if ($script:BoxOpen) { Write-BoxBottom }
                W " $($script:G.Bad) ps1etoolkit launcher error: $($_.Exception.Message)" 'Err'
            } finally {
                $ProgressPreference = $oldProgress
                $ErrorActionPreference = $callerEAP
            }
        }

        Export-ModuleMember -Function Show-1EScripts, Connect-1ETenant, Show-1EWelcome, Restore-1EPrompt
    }

    Get-Module ps1etoolkit.launcher | Remove-Module -Force -ErrorAction SilentlyContinue
    $m = New-Module -Name ps1etoolkit.launcher -ScriptBlock $launcherModule -ArgumentList $Owner, $Repo, $Ref, $BaseUrl |
        Import-Module -Global -Force -PassThru -DisableNameChecking
    & $m { param($t) Invoke-PS1ELauncherCore $t } $Tenant
}

Start-PS1ELauncher

<#
.SYNOPSIS
Approves all pending Guaranteed State (Endpoint Automation) rule revisions.
#>

# ============================================================
# Approve Pending Endpoint Automation Rule Revisions
# Assumption: Already authenticated via Set-1EServer
# Output    : one progress line, errors only (rule + short reason), summary box at the end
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
Out-UI "  Approve pending rule revisions" 'Accent' -NoNewline; Out-UI "  $($ui.G.Dot)  $PlatformUrl" 'Muted'
Write-Host ''

# ---- Step 1: Retrieve pending rule revisions ----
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

# Only revisions in Pending state (Status = 0) are approved; everything else is counted as skipped
$all            = @($allChanges | Where-Object { $_ })
$pendingChanges = @($all | Where-Object { $_.Revisions -and $_.Revisions[0].Status -eq 0 })
$skipped        = $all.Count - $pendingChanges.Count

if ($pendingChanges.Count -eq 0) {
    Out-UI "  $($ui.G.Ok) No pending rule revisions to approve." 'Ok'
    return
}

# ---- Step 2: Approve each pending revision ----
$approved = 0
$failed   = 0
$i        = 0
foreach ($item in $pendingChanges) {
    $i++
    $ruleId         = $item.Rule.Id
    $ruleRevisionId = $item.Revisions[0].Id
    $ruleName       = $item.Rule.Name
    $revision       = $item.Revisions[0].Revision

    Show-UIProgress ("  {0} Approving {1}/{2}  {3}" -f $ui.G.Arrow, $i, $pendingChanges.Count, $ruleName)

    $payload = @{
        RuleId         = $ruleId
        RuleRevisionId = $ruleRevisionId
        Comment        = "Approved via PowerShell automation"
    } | ConvertTo-Json

    try {
        Invoke-RestMethod `
            -Uri "https://$PlatformUrl/Consumer/Rules/Approval/Approve" `
            -Headers $headers `
            -Method Post `
            -Body $payload `
            -ErrorAction Stop | Out-Null
        $approved++
    } catch {
        Write-UIError "$ruleName (revision $revision)" (Get-UIReason $_)
        $failed++
    }
}
Clear-UIProgress

# ---- Summary ----
Write-UISummary 'Summary' @(
    @{ Mark = $ui.G.Ok;  Label = 'Approved'; Value = $approved; Color = 'Ok' }
    @{ Mark = $ui.G.Dot; Label = 'Skipped';  Value = "$skipped  (not pending)"; Color = 'Muted' }
    @{ Mark = $ui.G.Bad; Label = 'Failed';   Value = $failed; Color = $(if ($failed) { 'Err' } else { 'Muted' }) }
)
Write-Host ''
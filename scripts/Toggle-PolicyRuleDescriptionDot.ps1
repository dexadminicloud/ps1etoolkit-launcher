<#
.SYNOPSIS
Lists policies with their rule counts, prompts for a Policy ID, and toggles the trailing '.' on each rule's description.
#>

# ============================================================
# Purpose : Lists all Policies, prompts for a Policy ID, then
#           toggles the trailing "." on the Description of every
#           Rule attached to that Policy.
#             - If description ends with "." -> removes it
#             - If description has no "."    -> adds it
#           Rules with an empty description are left unchanged.
#
# Output  : one progress line, errors only (rule + short reason), summary box at the end
#
# Author  : Pawan Kumar
# Date    : 2026-11-19
# ============================================================
# Plain ASCII file so Windows PowerShell 5.1 reads it correctly; glyphs are built at runtime.

$ErrorActionPreference = 'Stop'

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

Write-Host ''
Out-UI "  Toggle trailing '.' on rule descriptions" 'Accent'
Write-Host ''

# ---- Step 1: List all Policies ----
Show-UIProgress "  $($ui.G.Arrow) Fetching policies..."
try {
    $allPolicies = @(Get-1EAllPolicy 6>$null | Where-Object { $_ })
} catch {
    Write-UIError 'Could not retrieve policies' (Get-UIReason $_)
    return
}
Clear-UIProgress

if ($allPolicies.Count -eq 0) {
    Out-UI "  ! No policies found." 'Warn'
    return
}

# Rule count per policy: from the policy object when the API includes its rules, otherwise one lookup per policy
$ruleCount = @{}
$n = 0
foreach ($p in $allPolicies) {
    $n++
    if ($p.PSObject.Properties['Rules'] -and $null -ne $p.Rules) { $ruleCount[[string]$p.Id] = [string]@($p.Rules | Where-Object { $_ }).Count; continue }
    Show-UIProgress ("  {0} Counting rules {1}/{2}  {3}" -f $ui.G.Arrow, $n, $allPolicies.Count, $p.Name)
    try { $ruleCount[[string]$p.Id] = [string]@(Get-1EPolicyRule -Id $p.Id 6>$null | Where-Object { $_ }).Count }
    catch { $ruleCount[[string]$p.Id] = '?' }
}
Clear-UIProgress

$idW = 4; foreach ($p in $allPolicies) { $idW = [Math]::Max($idW, ([string]$p.Id).Length) }
$rcW = 5; foreach ($v in $ruleCount.Values) { $rcW = [Math]::Max($rcW, $v.Length) }
Out-UI ("  {0}  {1}  {2}" -f 'Id'.PadLeft($idW), 'Rules'.PadLeft($rcW), 'Policy') 'Muted'
foreach ($p in $allPolicies) {
    Out-UI ("  {0}  " -f ([string]$p.Id).PadLeft($idW)) 'Accent' -NoNewline
    Out-UI ("{0}  " -f $ruleCount[[string]$p.Id].PadLeft($rcW)) 'Value' -NoNewline
    Out-UI ([string]$p.Name) 'Value' -NoNewline
    if ($p.Enabled) { Out-UI "  $($ui.G.Dot) enabled" 'Ok' } else { Out-UI "  $($ui.G.Dot) disabled" 'Muted' }
}
Write-Host ''

# ---- Step 2: Prompt for Policy ID ----
Out-UI ' ? ' 'Accent' -NoNewline; Out-UI 'Policy ID' 'Value' -NoNewline; Out-UI "  (Enter to cancel) $($ui.G.Arrow) " 'Muted' -NoNewline
$answer = Read-Host
if ([string]::IsNullOrWhiteSpace($answer)) {
    Out-UI "  $($ui.G.Dot) Cancelled, nothing changed." 'Muted'
    return
}
$selectedPolicyId = 0
$selectedPolicy = $null
if ([int]::TryParse($answer.Trim(), [ref]$selectedPolicyId)) {
    $selectedPolicy = $allPolicies | Where-Object { $_.Id -eq $selectedPolicyId } | Select-Object -First 1
}
if (-not $selectedPolicy) {
    Out-UI "  $($ui.G.Bad) Policy ID '$($answer.Trim())' not found. Nothing changed." 'Err'
    return
}

# ---- Step 3: Get Rules for selected Policy ----
Show-UIProgress "  $($ui.G.Arrow) Fetching rules for '$($selectedPolicy.Name)'..."
try {
    $rules = @(Get-1EPolicyRule -Id $selectedPolicyId 6>$null | Where-Object { $_ })
} catch {
    Write-UIError 'Could not retrieve rules' (Get-UIReason $_)
    return
}
Clear-UIProgress

if ($rules.Count -eq 0) {
    Out-UI "  ! No rules found for policy '$($selectedPolicy.Name)'. Nothing to do." 'Warn'
    return
}

# ---- Step 4: Toggle trailing "." on each Rule Description ----
$changed   = 0
$added     = 0
$removed   = 0
$unchanged = 0
$failed    = 0
$i         = 0

foreach ($r in $rules) {
    $i++
    $label = if ($r.Name) { [string]$r.Name } else { "rule $($r.Id)" }
    Show-UIProgress ("  {0} Updating {1}/{2}  {3}" -f $ui.G.Arrow, $i, $rules.Count, $label)
    try {
        $rule = Get-1ERule -Id $r.Id 6>$null
        if ($rule.Name) { $label = [string]$rule.Name }
        $desc = $rule.Description

        if ([string]::IsNullOrWhiteSpace($desc)) {
            $unchanged++
            continue
        }

        $trimmed = $desc.TrimEnd()
        if ($trimmed.EndsWith('.')) {
            $newDesc = $trimmed.TrimEnd('.')
            $isAdd   = $false
        } else {
            $newDesc = $trimmed + '.'
            $isAdd   = $true
        }

        Update-1ERule -Id $rule.Id -Description $newDesc 6>$null | Out-Null
        $changed++
        if ($isAdd) { $added++ } else { $removed++ }
    } catch {
        Write-UIError "[$($r.Id)] $label" (Get-UIReason $_)
        $failed++
    }
}
Clear-UIProgress

# ---- Summary ----
Write-UISummary 'Summary' @(
    @{ Mark = '';        Label = 'Policy';    Value = "$($selectedPolicy.Name) (ID $selectedPolicyId)"; Color = 'Accent' }
    @{ Mark = $ui.G.Ok;  Label = 'Changed';   Value = "$changed  ($added added, $removed removed)"; Color = 'Ok' }
    @{ Mark = $ui.G.Dot; Label = 'Unchanged'; Value = "$unchanged  (empty description)"; Color = 'Muted' }
    @{ Mark = $ui.G.Bad; Label = 'Failed';    Value = $failed; Color = $(if ($failed) { 'Err' } else { 'Muted' }) }
)
Write-Host ''
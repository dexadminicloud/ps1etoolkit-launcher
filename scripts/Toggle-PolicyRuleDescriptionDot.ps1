<#
.SYNOPSIS
Lists policies, prompts for a Policy ID, and toggles the trailing '.' on each rule's description.
#>

# ============================================================
# Purpose : Lists all Policies, prompts for a Policy ID, then
#           toggles the trailing "." on the Description of every
#           Rule attached to that Policy.
#             - If description ends with "." -> removes it
#             - If description has no "."    -> adds it
#
# WhatIf  : Set $WhatIf = $true  to preview only (no changes)
#           Set $WhatIf = $false to apply real changes
#
# Author  : Pawan Kumar
# Date    : 2026-11-19
# ============================================================
# This file is kept plain ASCII so Windows PowerShell 5.1 reads it correctly; emoji are built at runtime.

$WhatIf                = $false
$ErrorActionPreference = 'Stop'

$icoList  = [char]::ConvertFromUtf32(0x1F4CB)                  # clipboard
$icoFail  = [char]::ConvertFromUtf32(0x274C)                   # cross mark
$icoWarn  = [char]::ConvertFromUtf32(0x26A0) + [char]0xFE0F    # warning
$icoOk    = [char]::ConvertFromUtf32(0x2705)                   # check mark
$icoFind  = [char]::ConvertFromUtf32(0x1F50D)                  # magnifier left
$icoSkip  = [char]::ConvertFromUtf32(0x23ED) + [char]0xFE0F    # next track
$icoPeek  = [char]::ConvertFromUtf32(0x1F50E)                  # magnifier right
$dash     = [char]0x2014                                       # em dash

# ---- Step 1: List all Policies ----
Write-Host "`n$icoList Fetching all Policies..." -ForegroundColor Cyan

try {
    $allPolicies = Get-1EAllPolicy
} catch {
    throw "$icoFail Failed to retrieve policies: $_"
}

if (-not $allPolicies -or @($allPolicies).Count -eq 0) {
    Write-Host "$icoWarn No policies found." -ForegroundColor Yellow
    return
}

Write-Host "`n========== Available Policies ==========" -ForegroundColor Cyan
$allPolicies | ForEach-Object {
    [PSCustomObject]@{
        PolicyId   = $_.Id
        PolicyName = $_.Name
        Enabled    = $_.Enabled
    }
} | Format-Table -AutoSize
Write-Host "========================================" -ForegroundColor Cyan

# ---- Step 2: Prompt for Policy ID ----
$selectedPolicyId = [int](Read-Host "`nEnter Policy ID to process")

$selectedPolicy = $allPolicies | Where-Object { $_.Id -eq $selectedPolicyId }

if (-not $selectedPolicy) {
    throw "$icoFail Policy ID $selectedPolicyId not found. Aborting."
}

Write-Host "`n$icoOk Selected Policy: '$($selectedPolicy.Name)' (ID: $($selectedPolicy.Id))" -ForegroundColor Green

# ---- Step 3: Get Rules for selected Policy ----
Write-Host "`n$icoFind Fetching rules for Policy ID: $selectedPolicyId ..." -ForegroundColor Cyan

try {
    $rules = Get-1EPolicyRule -Id $selectedPolicyId
} catch {
    throw "$icoFail Failed to retrieve rules: $_"
}

if (-not $rules -or @($rules).Count -eq 0) {
    Write-Host "$icoWarn No rules found for Policy '$($selectedPolicy.Name)'. Nothing to do." -ForegroundColor Yellow
    return
}

Write-Host "$icoList Rules found: $(@($rules).Count)" -ForegroundColor Cyan

if ($WhatIf) {
    Write-Host "`n[WHATIF] Mode ON $dash No changes will be made`n" -ForegroundColor Yellow
} else {
    Write-Host "`n[LIVE] Mode ON $dash Changes WILL be applied`n" -ForegroundColor Red
}

# ---- Step 4: Toggle trailing "." on each Rule Description ----
$total   = 0
$updated = 0
$skipped = 0
$failed  = 0

foreach ($r in $rules) {
    $total++
    try {
        $rule = Get-1ERule -Id $r.Id
        $desc = $rule.Description

        if ([string]::IsNullOrWhiteSpace($desc)) {
            Write-Host "  $icoSkip  Skipped (empty desc) : [$($rule.Id)] $($rule.Name)" -ForegroundColor DarkGray
            $skipped++
            continue
        }

        $trimmed = $desc.TrimEnd()

        if ($trimmed.EndsWith('.')) {
            $newDesc = $trimmed.TrimEnd('.')
            $action  = "Removed '.'"
        } else {
            $newDesc = $trimmed + '.'
            $action  = "Added  '.'"
        }

        if ($WhatIf) {
            Write-Host "  $icoPeek [WHATIF] $action : [$($rule.Id)] $($rule.Name)" -ForegroundColor Yellow
            Write-Host "     Before : $trimmed"
            Write-Host "     After  : $newDesc"
            $updated++
            continue
        }

        Update-1ERule -Id $rule.Id -Description $newDesc | Out-Null
        Write-Host "  $icoOk $action : [$($rule.Id)] $($rule.Name)" -ForegroundColor Green
        $updated++

    } catch {
        Write-Warning "  $icoFail Failed : [$($r.Id)] $dash $_"
        $failed++
    }
}

# ---- Summary ----
Write-Host "`n========== Summary ==========" -ForegroundColor Cyan
Write-Host "  Policy        : $($selectedPolicy.Name) (ID: $selectedPolicyId)"
Write-Host "  Total Rules   : $total"
Write-Host "  Updated       : $updated" -ForegroundColor Green
Write-Host "  Skipped       : $skipped" -ForegroundColor DarkYellow
Write-Host "  Failed        : $failed"  -ForegroundColor $(if ($failed -gt 0) { 'Red' } else { 'Green' })
Write-Host "==============================" -ForegroundColor Cyan

if ($WhatIf) {
    Write-Host "`n[WHATIF] Set `$WhatIf = `$false to apply real changes.`n" -ForegroundColor Yellow
}

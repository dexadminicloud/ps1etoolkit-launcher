<#
.SYNOPSIS
Approves all pending Guaranteed State (Endpoint Automation) rule revisions.
#>

# ============================================================
# Approve Pending Endpoint Automation Rule Revisions
# Assumption: Already authenticated via Set-1EServer
# ============================================================

$PlatformUrl = Get-1EServer
$token = (Get-1EAuthToken).Token

if ([string]::IsNullOrEmpty($token)) {
    throw "No active auth token found. Please authenticate first using Set-1EServer."
}

$headers = @{
    "X-Tachyon-Authenticate" = $token
    "X-Tachyon-Consumer"     = "GuaranteedState"
    "Content-Type"           = "application/json"
}

# -------------------------------------------------------
# STEP 1: Retrieve pending rule revisions
# -------------------------------------------------------
Write-Host "`n[INFO] Retrieving pending rule revisions..." -ForegroundColor Cyan

try {
    $allChanges = Invoke-RestMethod `
        -Uri "https://$PlatformUrl/Consumer/Rules/Approval/Changes" `
        -Headers $headers `
        -Method Get `
        -ErrorAction Stop
} catch {
    throw "[ERROR] Failed to retrieve pending changes: $($_.ErrorDetails.Message)"
}

# Filter only revisions in Pending state (Status = 0)
$pendingChanges = $allChanges | Where-Object { $_.Revisions[0].Status -eq 0 }

if ($null -eq $pendingChanges -or @($pendingChanges).Count -eq 0) {
    Write-Host "[INFO] No pending rule revisions to approve." -ForegroundColor Green
    return
}

Write-Host "[INFO] $(@($pendingChanges).Count) pending revision(s) found:`n" -ForegroundColor Yellow

$pendingChanges | ForEach-Object {
    [PSCustomObject]@{
        RuleId         = $_.Rule.Id
        RuleRevisionId = $_.Revisions[0].Id
        Name           = $_.Rule.Name
        Revision       = $_.Revisions[0].Revision
        ModifiedBy     = $_.Revisions[0].ModifiedBy
    }
} | Format-Table -AutoSize

# -------------------------------------------------------
# STEP 2: Approve each pending revision
# -------------------------------------------------------
foreach ($item in $pendingChanges) {

    $ruleId         = $item.Rule.Id
    $ruleRevisionId = $item.Revisions[0].Id
    $ruleName       = $item.Rule.Name
    $revision       = $item.Revisions[0].Revision

    Write-Host "[INFO] Approving: '$ruleName' (RuleId: $ruleId | RevisionId: $ruleRevisionId | Revision: $revision)..." -ForegroundColor Cyan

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

        Write-Host "[SUCCESS] '$ruleName' revision $revision approved." -ForegroundColor Green
    } catch {
        Write-Warning "[WARN] Failed to approve '$ruleName': $($_.ErrorDetails.Message)"
    }
}

Write-Host "`n[DONE] All pending revisions processed." -ForegroundColor Green

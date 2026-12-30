<#
.SYNOPSIS
Sample: lists the ps1etoolkit cmdlets in this session, optionally filtered (read-only).
#>

$module = Get-Module ps1etoolkit
if (-not $module) {
    Write-Warning 'ps1etoolkit is not loaded.'
    return
}

Write-Host ("ps1etoolkit {0} - {1} exported commands" -f $module.Version, $module.ExportedCommands.Count)
$filter = Read-Host 'Filter (e.g. *Instruction*, Enter for all)'
if ([string]::IsNullOrWhiteSpace($filter)) { $filter = '*' }

Get-Command -Module ps1etoolkit -Name $filter |
    Sort-Object Name |
    Format-Wide Name -Column 3 |
    Out-Host

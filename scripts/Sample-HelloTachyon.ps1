<#
.SYNOPSIS
Sample: shows which Tachyon server this session is connected to (read-only).
#>

# Scripts run in the launcher's session after login, so ps1etoolkit cmdlets (prefix 1E) are already available.
# Don't call 'exit' in a launcher script. It closes the user's PowerShell window. Use 'return' instead.

Write-Host ''
Write-Host 'Hello from the ps1etoolkit launcher!' -ForegroundColor Green
Write-Host ("PowerShell version : {0} ({1})" -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition)
Write-Host ("Running as         : {0}" -f [Security.Principal.WindowsIdentity]::GetCurrent().Name)

if (Get-Command Get-1EServer -ErrorAction SilentlyContinue) {
    Write-Host ("Tachyon server     : {0}" -f (Get-1EServer))
} else {
    Write-Warning 'ps1etoolkit is not loaded (Get-1EServer not found).'
}

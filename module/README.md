# module/

The 1E Tachyon PowerShell Toolkit, loaded by `bootstrap.ps1`:

- `ps1etoolkit.psd1` (manifest, ModuleVersion 1.2.34, cmdlet prefix `1E`)
- `ps1etoolkit.psm1`

These were copied unchanged from `C:\PTemp\Final Xmls\Moduler SP4\Projects\1E PS toolkit IRM`.

To update to a new toolkit version:

1. Replace both files. Keep the names exactly as they are: raw.githubusercontent.com paths are case-sensitive.
2. Run `tools\Update-Manifest.ps1`. It refreshes the hashes and the module version, and the launcher caches the module per version.
3. Commit, then tag a new release. Remember to set `$Ref` in `bootstrap.ps1` to the new tag first.

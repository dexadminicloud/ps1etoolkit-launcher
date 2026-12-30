# ps1etoolkit launcher

Run one command in PowerShell to:

1. Download the **1E Tachyon PowerShell Toolkit** (`ps1etoolkit`) from this repo and check its SHA256 hashes.
2. Import the module from disk (`%LOCALAPPDATA%\ps1etoolkit\<version>\`).
3. Enter your Tachyon tenant URL and log in (`Set-1EServer`).
4. Get a welcome panel with your session details, then a `Ps1EToolkit> ` prompt, connected and ready for `*-1E*` cmdlets.
   Extra scripts are available any time from a menu (`Show-1EScripts`). Each script is hash-checked and runs in the same, already-connected session.

Works in Windows PowerShell 5.1 and PowerShell 7.

## Run it (users)

Open PowerShell (it does not need to be elevated) and paste:

```powershell
irm https://raw.githubusercontent.com/dexadminicloud/ps1etoolkit-launcher/v1.2.41/bootstrap.ps1 | iex
```

(or the short form `irm dexadminicloud.github.io/1epstoolkit | iex`)

After a successful login the screen is cleared and the logo and welcome panel appear:

```
 ╭─ 1E PowerShell Toolkit ─────────────────────────────── ● connected ─╮
 │                                                                     │
 │  Toolkit     1.2.34   ·  launcher v1.2.41                           │
 │  Tenant      https://tenant.example.com                             │
 │  Platform    9.0.0.312                                              │
 │  Signed in   jane.doe@contoso.com                                   │
 │  Token       expires 19:12  (in 59 min)                             │
 │  Shell       PowerShell 7.4.6 Core  ·  CONTOSO\jane                 │
 │                                                                     │
 ├─ Get started ───────────────────────────────────────────────────────┤
 │  Show-1EScripts                    script menu                      │
 │  Get-Command -Module ps1etoolkit   all toolkit cmdlets              │
 │  Get-Help <cmdlet> -Examples       help & examples                  │
 │  Connect-1ETenant                  switch tenant / sign in again    │
 │  Show-1EWelcome                    show this panel again            │
 ╰─────────────────────────────────────────────────────────────────────╯

Ps1EToolkit> 
```

Any detail that can't be read is left out. On a legacy NTLM server, *Signed in* shows your Windows account and there is no *Token* line.
If the login fails, the error stays on screen and you're asked again. Press `Q` to skip the login: the screen isn't cleared and the panel shows *not connected*.
Either way, the prompt then changes to `Ps1EToolkit> ` (no path). Run `Restore-1EPrompt` to get your original prompt back.

Commands that stay available in that window:

| Command | What it does |
|---|---|
| `Show-1EScripts` | Numbered menu of the scripts in `manifest.json`. Enter a number to run one, `Q` to quit. Pressing Enter on its own just asks again. Descriptions use the full window width and wrap instead of being cut off. |
| `Connect-1ETenant [-Tenant <host>]` | Log in again or switch to another tenant. Shows the welcome panel on success. |
| `Show-1EWelcome` | Show the welcome panel again. |
| `Restore-1EPrompt` | Put back the prompt you had before the launcher ran. |

Re-running the one-liner in the same window is fine: there is still only one copy of the module loaded (see *Re-running in the same window* below).

The panel uses Unicode box drawing in Windows Terminal, VS Code and UTF-8 consoles, and plain ASCII (`+--|`, `[OK]`) elsewhere, such as the legacy Windows PowerShell 5.1 console. Set `$env:PS1E_ASCII = '1'` (or `$env:PS1E_UNICODE = '1'`) to force either style. The big logo is only shown when the window is at least 80 columns wide.

Colours follow the One Half Dark terminal scheme: teal (`#56B6C2`) logo and labels, green (`#98C379`) ticks and *connected*, soft yellow (`#E5C07B`) commands, light gray (`#DCDFE4`) values and titles, and dark gray (`#5A6374`) borders and descriptions. When the console supports VT sequences (Windows Terminal, PowerShell 7, and Windows 10+ consoles), they're sent as 24-bit ANSI colours, so the classic console and other themes look the same as Windows Terminal with One Half Dark. Otherwise the launcher uses the matching console colours. Set `$env:PS1E_ANSI = '0'` (or `'1'`) to force either.

To skip the login prompt, set `$env:PS1E_TENANT = 'tenant.example.com'` first. You can also pass a full URL such as `https://tenant.example.com/`. The launcher reduces it to the host name that `Set-1EServer` expects.

**Recent tenants.** After each successful login the launcher saves the tenant host in `%LOCALAPPDATA%\ps1etoolkit\recent-tenants.json` (lower-case, newest first, no duplicates, at most 10). Failed logins are not saved. A missing or damaged file just means an empty list. When saved tenants exist the prompt reads:

```text
  Tachyon tenant  (Enter = tenant.example.com, ↑↓ recent, Q to skip) > 
```

Press **Enter** on an empty line to use the last tenant, or **Up/Down** to step through the saved tenants. The history holds only tenants, not other answers such as menu numbers or y/n. The prompt also supports Left/Right, Home/End, Backspace/Delete and Esc (clear). In hosts without a real console (ISE, redirected input) it falls back to `Read-Host`; Enter-for-last still works there. Set `$env:PS1E_READKEY = '0'` to force that fallback.

**Re-running in the same window.** If you run the one-liner again while you are still signed in (a tenant is set and the token has more than a minute left), the launcher keeps the loaded module and asks:

```text
 ? Continue as jane.doe@contoso.com on tenant.example.com  (expires 19:12) [Y/n] > 
```

Press **Enter** or **Y** to keep that session: there is no new sign-in, the screen clears and the welcome panel appears. Press **n** to get the normal tenant prompt. An expired or missing token counts as no session. That includes Windows/NTLM logins, which hold no token. If `PS1E_TENANT` names the same tenant as the session, the session is reused without asking. If it names a different tenant, the launcher signs in to that one. ps1etoolkit keeps the server and token in module memory only, with no on-disk cache, so a **new** PowerShell window always asks for the tenant.

## Publishing (maintainer)

> **This repo is public.**
> - Redistribution of the 1E PowerShell Toolkit (`ps1etoolkit.psd1/.psm1`) was confirmed by the owner. Re-check this if you replace the module.
> - **Never commit tenant URLs, credentials, API tokens, certificates or customer data.** This includes scripts. Have scripts prompt for these values or read them from environment variables.

Repo: `dexadminicloud/ps1etoolkit-launcher`. Release tag: `v1.2.41`. Both are the defaults in `bootstrap.ps1` (`$Owner`, `$Repo`, `$Ref`) and `publish.ps1` (`-Tag`).

The short URL `dexadminicloud.github.io/1epstoolkit` is a GitHub Pages stub in the separate `dexadminicloud.github.io` repo. It pins the tag in its own `irm` line, so **every release must also bump that stub** (currently it must be moved to `v1.2.41`).

### First publish / re-publish with `publish.ps1`

On a machine with `git` and `gh` where you are logged in to github.com (`gh auth login`), run this from the repo folder:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\publish.ps1
```

The script:
1. Checks `gh auth status`, that `$Ref` matches the tag, and that `manifest.json` is up to date.
2. Initialises git (branch `main`, `core.autocrlf=false`) and commits any changes.
3. Creates the public repo with `gh repo create`. If the repo already exists, it adds or uses the `origin` remote. Then it pushes `main`.
4. Creates and pushes tag `v1.2.41`. If the tag already exists on a different commit, the script stops; re-run it with `-ForceTag` to move the tag.
5. Runs a live smoke check. It downloads `bootstrap.ps1` and `manifest.json` from raw.githubusercontent.com, then verifies the SHA256 of every module file and script against the manifest. It doesn't log in to Tachyon.
6. Prints the one-liner.

It's safe to re-run. Options: `-Owner`, `-Repo`, `-Tag`, `-ForceTag`, `-SkipSmokeTest`.

`.gitattributes` (`* -text`) keeps files byte-identical in git. **Don't remove it.** Without it, line-ending conversion changes the bytes that raw.githubusercontent.com serves, and every hash check fails.

Pin a tag rather than `main`. This keeps every user on exactly the reviewed files. raw.githubusercontent.com also caches branch content for a few minutes, so a branch link can briefly serve a mix of old and new files, which fails the hash check.

## Add a script

1. Put `My-Script.ps1` in `scripts\`. Start it with comment-based help. The `.SYNOPSIS` becomes the menu description:
   ```powershell
   <#
   .SYNOPSIS
   Restarts the 1E Client service on a device.
   #>
   ```
2. Run `.\tools\Update-Manifest.ps1`. It adds the script, refreshes every hash and keeps the existing menu order. You can edit `name` and `description` in `manifest.json`, and the helper keeps your changes.
3. Set `$Ref` in `bootstrap.ps1` and `-Tag` in `publish.ps1` to a new tag (e.g. `v1.2.41`), then run `.\publish.ps1`. Bump the tag in the Pages stub (`dexadminicloud.github.io` repo, `1epstoolkit`) and give users the one-liner.

Script rules:
- Scripts run from `Show-1EScripts` in the user's session after login, so `ps1etoolkit` cmdlets (prefix `1E`) are available.
- To match the launcher look, copy the *Launcher look* block from the top of `scripts\Approve-PendingRuleRevisions.ps1`. It provides `Out-UI` (soft teal/green 24-bit colours with a console-colour fallback), `✓`/`✗` glyphs with an ASCII fallback, a single in-place progress line (`Show-UIProgress` / `Clear-UIProgress`), `Write-UIError` (item + short reason) and `Write-UISummary` (counts box). The included scripts print one progress line, details only for errors, and a summary at the end.
- Only add a WhatIf/confirm step to scripts that do something destructive.
- Use `return`, **not `exit`**. `exit` closes the user's PowerShell window.
- Use ASCII, or save as **UTF-8 with BOM**. Windows PowerShell 5.1 mis-reads non-ASCII files that have no BOM, and the helper warns about them. To print emoji or other symbols from an ASCII file, build them at runtime, e.g. `[char]::ConvertFromUtf32(0x2705)`.
- After any change, run the helper. If you don't, the launcher refuses the file with *SHA256 mismatch*.

To verify the manifest without changing it (e.g. in CI): `.\tools\Update-Manifest.ps1 -Check`. It exits with code 1 if the manifest is stale.

## Repo layout

| Path | Purpose |
|---|---|
| `bootstrap.ps1` | Entry point used by the one-liner. Keep it ASCII with no BOM. |
| `manifest.json` | Module version, plus path and SHA256 for module files and scripts. Generated by the helper. |
| `module\` | `ps1etoolkit.psd1` + `ps1etoolkit.psm1` (1E toolkit v1.2.34, see `module\README.md`) |
| `scripts\` | Scripts shown in the menu: `Show-PendingRuleRevisions` (read-only list of pending Guaranteed State rule revisions), `Approve-PendingRuleRevisions`, `Toggle-PolicyRuleDescriptionDot` (lists policies with their rule counts) and `Publish-ProductPack` (publishes a product pack zip with `Publish-1EProductPack`: read-only New/Update preview, optional `-Force`, then a Y/N confirmation, default No; new Fix rules are created disabled. After a clean publish it offers, per policy in the pack, to enable that policy's disabled Fix rules and to assign the policy to management groups (typed comma-separated Ids; already-assigned groups are skipped), both [y/N], default No. A failed rule shows the real cause, and the missing-folder "Cannot find path" noise is hidden) |
| `tools\Update-Manifest.ps1` | Regenerates `manifest.json` |
| `publish.ps1` | Commits, creates and pushes the repo and tag, then smoke-tests the live raw URLs |
| `.gitattributes` | `* -text`: no line-ending conversion, so hashes stay valid |
| `tests\Test-Bootstrap.ps1` | Offline end-to-end test (stub module plus the real module) with a local HTTP server, including tamper tests |

**Module workaround (v1.2.41).** In Windows PowerShell 5.1 the module's private `SetFragParamValsForRule` turns a fragment's `ParameterJson` of `[]` into `$null`, so `Publish-1EProductPack` reports a misleading "The specified fix fragment X does not exist" for rules whose fragments take no parameters. After importing the module, the launcher redefines that function inside the module scope so `ParameterJson` is always a valid JSON array (0, 1 or many parameters). The module file and its hash are unchanged; `Publish-ProductPack` applies the same patch if it is run without the launcher.

## How it works / security notes

- The launcher forces TLS 1.2. It downloads files from `https://raw.githubusercontent.com/<owner>/<repo>/<ref>/<path>` and checks each one against `manifest.json` before using it. A file that fails the check is deleted and never imported or run.
- The module is cached per version in `%LOCALAPPDATA%\ps1etoolkit\<version>\` and re-downloaded only if its hash changes. Scripts are downloaded fresh every time they are chosen.
- It must import the module from disk, because `ps1etoolkit.psm1` reads its own `.psd1` through `$PSScriptRoot`.
- If the machine's execution policy is `Restricted`/`AllSigned`, the launcher sets `Bypass` for **this process only** so the downloaded module and scripts can run. It doesn't change any persistent setting.
- The hashes protect against corrupted or partial downloads and mismatched files. They don't protect against someone who can push to the repo, so protect the repo itself: use branch protection, restrict who can create tags, and require reviews.

## Troubleshooting

| Message | Fix |
|---|---|
| `HTTP 404` | `$Owner/$Repo/$Ref` is wrong, the tag isn't pushed, or the file isn't committed. |
| `SHA256 mismatch` | Run `tools\Update-Manifest.ps1`, then commit and push. Check that `.gitattributes` is present. If you use a branch ref, wait for the raw cache to refresh, or use a tag. |
| `manifest.json lists no module files` | The module files are missing from `module\`. Restore them and re-run the helper. |
| `Login to '...' failed` | Check the tenant host name and that your Windows account has Tachyon access. You can retry, or press `Q` to skip. |
| TLS / connection errors in 5.1 | Check the proxy or firewall allows `raw.githubusercontent.com`. |

## Testing locally (no GitHub)

```powershell
.\tests\Test-Bootstrap.ps1
```

This runs the full one-liner flow in a child Windows PowerShell 5.1 session, and in PowerShell 7 if installed. It uses a stub module, a local HTTP server and scripted answers. It checks the module import from disk, the login retry and URL normalisation, that the screen is cleared only after a successful login and the logo is shown above the welcome panel, the welcome panel fields, that no menu opens automatically, `Show-1EScripts` afterwards (that `Show-1EScriptMenu`/`1emenu` are gone, a quiet re-prompt on an empty Enter, full wrapped descriptions, all four scripts against stub cmdlets and a mocked REST API: the read-only pending list and its summary, per-policy rule counts, the product pack preview (New/Update), cancel, `-Force`, publish summary, trigger-template warning, a failed publish, a zip without the pack layout (fake pack zips, nothing is published), progress line, error details, summary counts, no module noise; an invalid choice; rejection of a tampered script), the `Q` skip panel, re-running the one-liner in the same window, session reuse on re-run (Enter keeps it without a new login, `n` falls through, an expired token is ignored, `PS1E_TENANT` with the same or a different host), the recent-tenants list (a damaged file, normalised and de-duplicated hosts, newest first, Enter for the last tenant, failed logins not saved, the cap of 10) and the tenant line editor's key handling, the `Ps1EToolkit> ` prompt and `Restore-1EPrompt`, the Unicode panel with 24-bit colours, rejection of a tampered module, the 404 handling and the module cache. It also imports the **real** module (login skipped) and opens the script menu. Child sessions run with redirected input, so the tenant prompt uses its `Read-Host` fallback; the arrow-key editing needs a manual check in a real console.

You can also point the launcher at a local checkout by hand with `$env:PS1E_BASE = 'C:\path\to\repo'` (or an `http://` URL) before running `bootstrap.ps1`.

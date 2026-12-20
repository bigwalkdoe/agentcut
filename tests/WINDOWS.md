# Windows manual verification

`pwsh` is not installed in the Linux development environment, so the PowerShell scripts here have **not** been syntax-checked or executed locally. Run this checklist on a Windows machine before publishing a release. Automated Windows CI is out of scope for agentcut v0.1.0.

## Setup script

1. Create a scratch directory, e.g. `%TEMP%\agentcut-check`, and put copies of `opencode.json`, `.mcp.json`, and `.cursor\mcp.json` containing unrelated keys in it.
2. Run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File cut-setup.ps1 -Path "%TEMP%\agentcut-check" -All
   ```

3. Confirm `opencode.json` has `mcp.servers.treecut` with `command = @("treecut", "mcp")` and `mcp.servers.logcut` with `command = @("logcut", "mcp")`, and that the unrelated keys are still present.
4. Confirm `.mcp.json` and `.cursor\mcp.json` each have `mcpServers.treecut` and `mcpServers.logcut` with `command` and `args = @("mcp")`, plus their unrelated keys.
5. Confirm `.opencode\commands\cut-debug.md`, `.claude\commands\cut-debug.md`, and `.cursor\commands\cut-debug.md` exist and each starts its body with `<!-- managed by agentcut -->` and mentions `logcut`, `treecut slice_symbol`, and `path:line`.
6. Snapshot the three config files (e.g. `Get-FileHash`), rerun the same command, and confirm the hashes are unchanged.
7. Put `personal notes` into `.claude\commands\cut-debug.md`, rerun without `-Force`, and confirm the file is unchanged; rerun with `-Force` and confirm the managed header appears.

## Installer script

1. Run `powershell -ExecutionPolicy Bypass -File install.ps1` from a checkout.
2. Confirm `%LOCALAPPDATA%\agentcut\bin` contains `treecut.exe`, `logcut.exe`, and `cut-setup.ps1`.
3. Confirm a tampered `.sha256` sidecar causes a non-zero exit and no binary is installed into a fresh bin directory.

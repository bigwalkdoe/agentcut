---
name: agentcut
description: Install both context slicers (treecut + logcut) and wire them into an agent host - merged MCP configuration plus a /cut-debug command that chains them from failing output to a minimal fix. Use when the user wants both slicers set up in a project, or asks for the /cut-debug workflow in OpenCode, Claude Code or Cursor.
---

# agentcut

One command to install both slicers, one command to wire them into your agent. Two entry points:

- `install.sh` / `install.ps1` (or Homebrew) - installs `treecut` and `logcut` binaries
- `cut-setup` - writes the merged MCP config and the `/cut-debug` slash command for a host

## When to use it

- The user wants treecut and logcut available to their agent in one step.
- The user asks for `/cut-debug` or a "debug this failure with my code map" workflow.
- You are setting up a fresh repo/agent environment and both slicers are needed.

Don't use it to install a single tool - use that tool's own installer instead.

## Quick start

```bash
brew install bigwalkdoe/tap/agentcut    # or: curl .../agentcut/v0.1.0/install.sh | sh
cut-setup --all                        # wire OpenCode, Claude Code and Cursor
cut-setup --path /path/to/repo --dry-run   # preview a single repo first
```

On Windows, the setup script is `cut-setup.ps1` and takes PowerShell switches: `cut-setup.ps1 -All` wires all hosts, and `cut-setup.ps1 -Path C:\path\to\repo -DryRun` previews a single repo first.

- Installs pinned releases (treecut v0.4.4, logcut v0.3.0) and verifies each download against its published SHA-256.
- `AGENTCUT_BIN_DIR` - install directory (default `$HOME/.local/bin` on Unix, `%LOCALAPPDATA%\agentcut\bin` on Windows).

## The optimal loop

1. **Preview** - `cut-setup --path <repo> --dry-run` to see exactly what would change.
2. **Apply** - `cut-setup --path <repo>` (or `--all` for every host).
3. **Use the workflow** - ask the agent `/cut-debug <symptom>`: logcut slices the failing output, treecut slices the surviving symbols, the agent proposes the smallest fix with a test.
4. **Re-run when the stack changes** - rerunning is safe: unrelated keys are untouched.

## Rules of thumb

- Existing MCP entries with a *different* command are kept with a warning - never assume your entry won.
- Existing command files are only replaced when agentcut manages them; `--force` overwrites otherwise. Use it only with the user's consent.
- agentcut v0.1.0 may be unpublished: if the install URL 404s or the formula checksum is a placeholder, run the scripts from a checkout and use the treecut/logcut installers.

## Command map

| Goal | Command |
|---|---|
| Install both slicers | `install.sh` (Unix) / `install.ps1` (Windows) / `brew install bigwalkdoe/tap/agentcut` |
| Wire all hosts | `cut-setup --all` |
| Wire one host | `cut-setup --opencode` / `--claude` / `--cursor` |
| Target one repo | `cut-setup --path /path/to/repo [--dry-run] [--force]` |
| Run the chained workflow | `/cut-debug <symptom>` inside the agent |

## Troubleshooting

- **Install URL fails** - the v0.1.0 release may not be published; run from a checkout instead.
- **MCP entry did not change** - an existing entry with a different command was kept; inspect the config and edit deliberately.
- **Command file not replaced** - pass `--force` only after the user agrees.
- **Binaries not found by the agent** - check `AGENTCUT_BIN_DIR` is on the agent's `PATH`.

## For other agents

- **OpenCode v2**: `opencode.json` (`mcp.servers`) + `.opencode/commands/cut-debug.md`.
- **Claude Code**: `.mcp.json` + `.claude/commands/cut-debug.md`.
- **Cursor**: `.cursor/mcp.json` + `.cursor/commands/cut-debug.md`.

<div align="center">

# `agentcut`

**One command to install both slicers. One command to wire them into your agent.**

[![License: Proprietary](https://img.shields.io/badge/License-Proprietary-blue.svg)](#license)
[![Shell](https://img.shields.io/badge/made_with-Shell-4EAA25.svg)](install.sh)

[Why](#why) • [Install](#install) • [Setup](#setup) • [Usage](#usage) • [Status](#status) • [License](#license)

</div>

---

## Why agentcut?

`treecut` slices AST and call-graph context. `logcut` slices runtime crashes, logs, and compiler errors. `agentcut` installs both binaries and writes a merged MCP configuration plus a `/cut-debug` slash command that chains them:

```text
failing command → logcut report (redacted errors + path:line)
                → treecut slice_symbol (definitions + callers)
                → smallest fix with a test
```

## Install

Homebrew on macOS/Linux:

```bash
brew install bigwalkdoe/tap/agentcut
```

Shell installer:

```bash
curl --proto '=https' --tlsv1.2 -LsSf https://raw.githubusercontent.com/bigwalkdoe/agentcut/v0.1.0/install.sh | sh
```

Windows PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/bigwalkdoe/agentcut/v0.1.0/install.ps1 | iex"
```

All three install pinned releases (treecut **v0.4.4**, logcut **v0.3.0**) and verify each download against its published SHA-256 before installing. Set `AGENTCUT_BIN_DIR` to choose the install directory (default `$HOME/.local/bin` on Unix, `%LOCALAPPDATA%\agentcut\bin` on Windows).

## Setup

```bash
cut-setup --all                     # or --opencode / --claude / --cursor
cut-setup --path /path/to/repo --dry-run
```

On Windows, the setup script is `cut-setup.ps1` and takes PowerShell switches: `cut-setup.ps1 -All` wires all hosts, and `cut-setup.ps1 -Path C:\path\to\repo -DryRun` previews a single repo first.

`cut-setup` adds both MCP servers to each host's config without touching unrelated keys, and writes a `/cut-debug` command for that host:

| Host | MCP config | Slash command |
| --- | --- | --- |
| OpenCode v2 | `opencode.json` (`mcp.servers`) | `.opencode/commands/cut-debug.md` |
| Claude Code | `.mcp.json` | `.claude/commands/cut-debug.md` |
| Cursor | `.cursor/mcp.json` | `.cursor/commands/cut-debug.md` |

Existing entries with a different command are kept with a warning; existing command files are only replaced if agentcut manages them or you pass `--force`.

## Usage

Ask your agent:

```text
/cut-debug the worker panics on startup
```

The command tells the agent to slice the failing output with `logcut`, take the surviving app frames and `path:line` references, call `treecut slice_symbol` on those symbols, and propose the smallest fix with a test.

## Status

agentcut v0.1.0 is not published yet: the Homebrew formula carries a placeholder checksum and the install URLs use the v0.1.0 tag. Until the release is tagged and published, run the scripts from a checkout and use the per-tool installers in the treecut and logcut READMEs.

## License

Proprietary. Copyright (c) 2026 bigwalkdoe. All rights reserved.
No use, copy, modify, distribute, or sublicense rights are granted except
under a commercial license agreement. Commercial licenses:
https://arcvanti-devtools.fly.dev/catalog/

## Commercial License

Evaluate locally. If you use Treecut/Logcut in commercial or team workflows, get the [Arcvanti Devtools Bundle](https://arcvanti-devtools.fly.dev/catalog/) (covers all tools, including Treecut and Logcut).

### Activate a license

```bash
export DEVTOOLS_LICENSE_KEY="your-license-key"
export DEVTOOLS_ENFORCE=1
./install.sh
```

License validation is opt-in. When `DEVTOOLS_ENFORCE=1`, `install.sh` validates the key once at startup against the Arcvanti license server (`LICENSE_SERVER` overrides the default). When unset, no license check runs.


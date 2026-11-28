#!/usr/bin/env bash
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SETUP="$ROOT/cut-setup"

fail() { echo "FAIL: $*" >&2; exit 1; }

smoke_config_merge() {
  local tmp
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/.cursor"
    cp "$ROOT/tests/fixtures/opencode.json" "$tmp/opencode.json"
    cp "$ROOT/tests/fixtures/.mcp.json" "$tmp/.mcp.json"
    cp "$ROOT/tests/fixtures/cursor-mcp.json" "$tmp/.cursor/mcp.json"

    "$SETUP" --path "$tmp" --all >/dev/null

    python3 - "$tmp/opencode.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
assert cfg["mcp"]["servers"]["treecut"]["command"] == ["treecut", "mcp"], "treecut server missing"
assert cfg["mcp"]["servers"]["logcut"]["command"] == ["logcut", "mcp"], "logcut server missing"
assert cfg["theme"] == "dark", "unrelated theme key lost"
assert cfg["mcp"]["servers"]["other"]["command"] == ["other"], "unrelated server lost"
PY
    python3 - "$tmp/.mcp.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
assert cfg["mcpServers"]["treecut"] == {"command": "treecut", "args": ["mcp"]}, "claude treecut entry wrong"
assert cfg["mcpServers"]["logcut"] == {"command": "logcut", "args": ["mcp"]}, "claude logcut entry wrong"
assert cfg["project"] == "demo", "unrelated project key lost"
PY
    python3 - "$tmp/.cursor/mcp.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
assert cfg["mcpServers"]["treecut"] == {"command": "treecut", "args": ["mcp"]}, "cursor treecut entry wrong"
assert cfg["mcpServers"]["logcut"] == {"command": "logcut", "args": ["mcp"]}, "cursor logcut entry wrong"
assert cfg["cursorKey"] == "keep", "unrelated cursor key lost"
PY

    (cd "$tmp" && sha256sum opencode.json .mcp.json .cursor/mcp.json > before.sha)
    "$SETUP" --path "$tmp" --all >/dev/null
    (cd "$tmp" && sha256sum -c before.sha >/dev/null) || fail "second run changed config bytes"
  )
  echo "PASS: smoke_config_merge"
}

smoke_config_merge

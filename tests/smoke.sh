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

smoke_conflicting_entry() {
  local tmp status
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/.cursor"
    printf '%s\n' '{"mcp":{"servers":{"logcut":{"command":["wrong","mcp"]}}}}' > "$tmp/opencode.json"
    cp "$ROOT/tests/fixtures/.mcp.json" "$tmp/.mcp.json"
    cp "$ROOT/tests/fixtures/cursor-mcp.json" "$tmp/.cursor/mcp.json"

    "$SETUP" --path "$tmp" --all >/dev/null 2>"$tmp/stderr" || true
    python3 - "$tmp/opencode.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
assert cfg["mcp"]["servers"]["logcut"]["command"] == ["wrong", "mcp"], "conflicting entry was overwritten"
PY
    grep -q "keeping existing" "$tmp/stderr" || fail "no warning for conflicting entry"
  )
  echo "PASS: smoke_conflicting_entry"
}

smoke_invalid_json() {
  local tmp before status
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/.cursor"
    printf '%s\n' '{not json' > "$tmp/opencode.json"
    cp "$ROOT/tests/fixtures/.mcp.json" "$tmp/.mcp.json"
    cp "$ROOT/tests/fixtures/cursor-mcp.json" "$tmp/.cursor/mcp.json"
    before="$(cat "$tmp/opencode.json")"

    if "$SETUP" --path "$tmp" --all >/dev/null 2>"$tmp/stderr"; then status=0; else status=$?; fi
    ((status != 0)) || fail "invalid JSON was accepted"
    grep -qF "$tmp/opencode.json" "$tmp/stderr" || fail "error message omits config path"
    [[ "$(cat "$tmp/opencode.json")" == "$before" ]] || fail "invalid config file was modified"
  )
  echo "PASS: smoke_invalid_json"
}

smoke_dry_run() {
  local tmp
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/.cursor"
    cp "$ROOT/tests/fixtures/opencode.json" "$tmp/opencode.json"
    cp "$ROOT/tests/fixtures/.mcp.json" "$tmp/.mcp.json"
    cp "$ROOT/tests/fixtures/cursor-mcp.json" "$tmp/.cursor/mcp.json"
    (cd "$tmp" && sha256sum opencode.json .mcp.json .cursor/mcp.json > before.sha)

    "$SETUP" --path "$tmp" --all --dry-run >/dev/null 2>"$tmp/stderr"
    (cd "$tmp" && sha256sum -c before.sha >/dev/null) || fail "dry run changed config bytes"
    grep -q "would write" "$tmp/stderr" || fail "dry run printed no planned-write notice"
  )
  echo "PASS: smoke_dry_run"
}

smoke_chained_command() {
  local tmp file
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/.cursor"
    cp "$ROOT/tests/fixtures/opencode.json" "$tmp/opencode.json"
    cp "$ROOT/tests/fixtures/.mcp.json" "$tmp/.mcp.json"
    cp "$ROOT/tests/fixtures/cursor-mcp.json" "$tmp/.cursor/mcp.json"

    "$SETUP" --path "$tmp" --all >/dev/null
    for file in "$tmp/.opencode/commands/cut-debug.md" "$tmp/.claude/commands/cut-debug.md" "$tmp/.cursor/commands/cut-debug.md"; do
      [[ -f "$file" ]] || fail "missing command file: $file"
      grep -q "managed by agentcut" "$file" || fail "missing managed header: $file"
      grep -q "logcut" "$file" || fail "missing logcut step: $file"
      grep -q "treecut slice_symbol" "$file" || fail "missing treecut step: $file"
      grep -q "path:line" "$file" || fail "missing source reference: $file"
    done
  )
  echo "PASS: smoke_chained_command"
}

smoke_unmanaged_command() {
  local tmp file
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/.cursor" "$tmp/.claude/commands"
    cp "$ROOT/tests/fixtures/opencode.json" "$tmp/opencode.json"
    cp "$ROOT/tests/fixtures/.mcp.json" "$tmp/.mcp.json"
    cp "$ROOT/tests/fixtures/cursor-mcp.json" "$tmp/.cursor/mcp.json"
    file="$tmp/.claude/commands/cut-debug.md"
    printf '%s\n' ' personal notes' > "$file"

    "$SETUP" --path "$tmp" --all >/dev/null
    [[ "$(cat "$file")" == ' personal notes' ]] || fail "unmanaged command was overwritten"

    "$SETUP" --path "$tmp" --all --force >/dev/null
    grep -q "managed by agentcut" "$file" || fail "force did not replace unmanaged command"
  )
  echo "PASS: smoke_unmanaged_command"
}

smoke_fresh_directory() {
  local tmp file
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    "$SETUP" --path "$tmp" --all >/dev/null
    python3 - "$tmp/opencode.json" "$tmp/.mcp.json" "$tmp/.cursor/mcp.json" <<'PY'
import json, sys
opencode, claude, cursor = (json.load(open(p)) for p in sys.argv[1:4])
assert opencode["mcp"]["servers"]["treecut"]["command"] == ["treecut", "mcp"], "fresh opencode config missing treecut"
assert opencode["mcp"]["servers"]["logcut"]["command"] == ["logcut", "mcp"], "fresh opencode config missing logcut"
assert claude["mcpServers"]["treecut"]["args"] == ["mcp"], "fresh claude config missing treecut"
assert cursor["mcpServers"]["logcut"]["args"] == ["mcp"], "fresh cursor config missing logcut"
PY
    for file in "$tmp/.opencode/commands/cut-debug.md" "$tmp/.claude/commands/cut-debug.md" "$tmp/.cursor/commands/cut-debug.md"; do
      [[ -f "$file" ]] || fail "missing command file in fresh directory: $file"
    done
  )
  echo "PASS: smoke_fresh_directory"
}

smoke_config_merge
smoke_fresh_directory
smoke_conflicting_entry
smoke_invalid_json
smoke_dry_run
smoke_chained_command
smoke_unmanaged_command

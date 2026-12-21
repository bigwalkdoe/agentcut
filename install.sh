#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"

# Optional license enforcement for paid distribution builds.
if [[ "${DEVTOOLS_ENFORCE:-0}" == "1" ]]; then
  : "${DEVTOOLS_LICENSE_KEY:?DEVTOOLS_ENFORCE=1 but DEVTOOLS_LICENSE_KEY is not set}"
  LICENSE_SERVER="${LICENSE_SERVER:-https://arcvanti-devtools.fly.dev}"
  LICENSE_SERVER="${LICENSE_SERVER%/}"
  case "$LICENSE_SERVER" in
    https://*|http://localhost*|http://127.0.0.1*|http://[::1]*) ;;
    *) echo "agentcut: LICENSE_SERVER must use https" >&2; exit 1 ;;
  esac
  response=$(curl -fsS --max-time 10 -X POST "${LICENSE_SERVER}/license/validate"     -H 'Content-Type: application/json'     -d "{"key":"${DEVTOOLS_LICENSE_KEY}","product":"agentcut"}" 2>/dev/null) || {
    echo "agentcut: license server unreachable" >&2; exit 1; }
  if ! printf '%s' "$response" | grep -q '"valid"[[:space:]]*:[[:space:]]*true'; then
    echo "agentcut: invalid or expired license key" >&2
    exit 1
  fi
fi
TREECUT_VERSION="v0.4.4"
LOGCUT_VERSION="v0.3.0"
AGENTCUT_VERSION="v0.1.0"
CUT_SETUP_SHA256="b67154c919423709b55d7a68c09bbcb0149d62b3e71bc996c53a7633d7e85fee"

BIN_DIR="${AGENTCUT_BIN_DIR:-$HOME/.local/bin}"
SKIP_DOWNLOAD="${AGENTCUT_SKIP_DOWNLOAD:-0}"
FIXTURE_DIR="${AGENTCUT_FIXTURE_DIR:-}"

case "$(uname -s):$(uname -m)" in
  Linux:x86_64) SUFFIX="x86_64-unknown-linux-gnu" ;;
  Darwin:arm64) SUFFIX="aarch64-apple-darwin" ;;
  Darwin:x86_64) SUFFIX="x86_64-apple-darwin" ;;
  *) echo "agentcut: unsupported platform $(uname -s):$(uname -m)" >&2; exit 1 ;;
esac

require_sha256_tool() {
  if command -v sha256sum >/dev/null 2>&1; then
    SHA256_TOOL="sha256sum"
  elif command -v shasum >/dev/null 2>&1; then
    SHA256_TOOL="shasum -a 256"
  else
    echo "agentcut: sha256sum or shasum is required" >&2
    exit 1
  fi
}

fetch_asset() {
  local asset="$1" work="$2" repo="$3" version="$4"
  if [[ "$SKIP_DOWNLOAD" == "1" ]]; then
    [[ -n "$FIXTURE_DIR" ]] || { echo "agentcut: AGENTCUT_FIXTURE_DIR is required in skip-download mode" >&2; exit 1; }
    cp "$FIXTURE_DIR/$asset" "$work/$asset"
    cp "$FIXTURE_DIR/$asset.sha256" "$work/$asset.sha256"
  else
    local base="https://github.com/bigwalkdoe/$repo/releases/download/$version"
    curl -fsSL "$base/$asset" -o "$work/$asset"
    curl -fsSL "$base/$asset.sha256" -o "$work/$asset.sha256"
  fi
  (cd "$work" && $SHA256_TOOL -c "$asset.sha256" >/dev/null)
}

install_binary() {
  local repo="$1" version="$2" binary="$3" ext="$4"
  local asset="$binary-$SUFFIX.tar.$ext"
  local work stage
  work="$(mktemp -d)"
  stage="$(mktemp -d)"
  trap 'rm -rf "$work" "$stage"' RETURN

  fetch_asset "$asset" "$work" "$repo" "$version"
  tar -xf "$work/$asset" -C "$stage"
  [[ -f "$stage/$binary" ]] || { echo "agentcut: $asset did not contain $binary" >&2; exit 1; }
  install -d -m 755 "$BIN_DIR"
  install -m 755 "$stage/$binary" "$BIN_DIR/$binary"
  echo "agentcut: installed $BIN_DIR/$binary"
}

require_sha256_tool

install_binary treecut "$TREECUT_VERSION" treecut xz
install_binary logcut "$LOGCUT_VERSION" logcut gz

install -d -m 755 "$BIN_DIR"
if [[ -f "$ROOT/cut-setup" ]]; then
  install -m 755 "$ROOT/cut-setup" "$BIN_DIR/cut-setup"
else
  tmp_setup="$(mktemp)"
  trap 'rm -f "$tmp_setup"' RETURN
  curl -fsSL "https://raw.githubusercontent.com/bigwalkdoe/agentcut/$AGENTCUT_VERSION/cut-setup" -o "$tmp_setup"
  printf '%s  %s\n' "$CUT_SETUP_SHA256" "$tmp_setup" | $SHA256_TOOL -c - >/dev/null
  install -m 755 "$tmp_setup" "$BIN_DIR/cut-setup"
fi
echo "agentcut: installed $BIN_DIR/cut-setup"

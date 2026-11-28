#!/usr/bin/env bash
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
INSTALL="$ROOT/install.sh"

fail() { echo "FAIL: $*" >&2; exit 1; }

case "$(uname -s):$(uname -m)" in
  Linux:x86_64) SUFFIX="x86_64-unknown-linux-gnu" ;;
  Darwin:arm64) SUFFIX="aarch64-apple-darwin" ;;
  Darwin:x86_64) SUFFIX="x86_64-apple-darwin" ;;
  *) echo "SKIP: no fixture mapping for $(uname -s):$(uname -m)"; exit 0 ;;
esac

make_assets() {
  local assets="$1" stage
  stage="$(mktemp -d)"
  printf '%s\n' '#!/bin/sh' 'echo fixture-treecut' > "$stage/treecut"
  printf '%s\n' '#!/bin/sh' 'echo fixture-logcut' > "$stage/logcut"
  chmod +x "$stage/treecut" "$stage/logcut"
  tar -cJf "$assets/treecut-$SUFFIX.tar.xz" -C "$stage" treecut
  tar -czf "$assets/logcut-$SUFFIX.tar.gz" -C "$stage" logcut
  (cd "$assets" && sha256sum "treecut-$SUFFIX.tar.xz" > "treecut-$SUFFIX.tar.xz.sha256")
  (cd "$assets" && sha256sum "logcut-$SUFFIX.tar.gz" > "logcut-$SUFFIX.tar.gz.sha256")
  rm -rf "$stage"
}

smoke_checksum_mismatch() {
  local tmp assets bin bin2 status
  tmp="$(mktemp -d)"
  (
    trap 'rm -rf "$tmp"' EXIT
    assets="$tmp/assets"
    bin="$tmp/bin"
    mkdir -p "$assets" "$bin"
    make_assets "$assets"

    AGENTCUT_SKIP_DOWNLOAD=1 AGENTCUT_FIXTURE_DIR="$assets" AGENTCUT_BIN_DIR="$bin" bash "$INSTALL" >/dev/null
    [[ -x "$bin/treecut" ]] || fail "valid archive was not installed"
    [[ "$("$bin/treecut")" == "fixture-treecut" ]] || fail "wrong treecut binary installed"
    [[ -x "$bin/logcut" ]] || fail "logcut archive was not installed"
    [[ -x "$bin/cut-setup" ]] || fail "cut-setup was not installed"

    printf '%s\n' "0000000000000000000000000000000000000000000000000000000000000000  treecut-$SUFFIX.tar.xz" > "$assets/treecut-$SUFFIX.tar.xz.sha256"
    bin2="$tmp/bin2"
    mkdir -p "$bin2"
    if AGENTCUT_SKIP_DOWNLOAD=1 AGENTCUT_FIXTURE_DIR="$assets" AGENTCUT_BIN_DIR="$bin2" bash "$INSTALL" >/dev/null 2>"$tmp/stderr"; then status=0; else status=$?; fi
    ((status != 0)) || fail "tampered archive was accepted"
    [[ ! -e "$bin2/treecut" ]] || fail "tampered archive installed a binary"
  )
  echo "PASS: smoke_checksum_mismatch"
}

smoke_checksum_mismatch

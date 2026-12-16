#!/usr/bin/env bash
# Install Godot 4.8 editor (macOS arm64) + export templates (cached by workflow).
# Hardened 2026-12-16 after pilot run 49835049062 failed in 12s with curl
# exit 56 (CURLE_RECV_ERROR) during download: retries with resume, and any
# partial/corrupt cached archive is discarded and re-downloaded.
set -euo pipefail
GODOT_VERSION="4.8"
BASE="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
CACHE="${GODOT_CACHE:-$HOME/.cache/godot-${GODOT_VERSION}}"
mkdir -p "$CACHE"

fetch() { # fetch <url> <dest>
  curl -fsSL --retry 6 --retry-all-errors --retry-delay 5 \
       --connect-timeout 30 -C - -o "$2" "$1"
}

if [ ! -x "$CACHE/Godot.app/Contents/MacOS/Godot" ]; then
  if [ -f "$CACHE/godot.zip" ] && ! unzip -tq "$CACHE/godot.zip" >/dev/null 2>&1; then
    rm -f "$CACHE/godot.zip"   # partial from a failed run; -C - would resume garbage
  fi
  ARCH="$(uname -m)"; [ "$ARCH" = "arm64" ] || ARCH="x86_64"
  fetch "$BASE/Godot_v${GODOT_VERSION}-stable_macos.${ARCH}.zip" "$CACHE/godot.zip"
  unzip -q -o "$CACHE/godot.zip" -d "$CACHE"
  rm -f "$CACHE/godot.zip"
fi

TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/${GODOT_VERSION}.stable"
if [ ! -f "$TPL_DIR/ios.zip" ]; then
  if [ -f "$CACHE/templates.tpz" ] && ! unzip -tq "$CACHE/templates.tpz" >/dev/null 2>&1; then
    rm -f "$CACHE/templates.tpz"
  fi
  fetch "$BASE/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" "$CACHE/templates.tpz"
  mkdir -p "$TPL_DIR"
  # tpz is a zip of templates/; extract only what iOS needs (+ version stamp)
  unzip -q -o "$CACHE/templates.tpz" "templates/ios.zip" "templates/version.txt" -d "$CACHE/tpz"
  cp "$CACHE/tpz/templates/ios.zip" "$CACHE/tpz/templates/version.txt" "$TPL_DIR/"
  rm -rf "$CACHE/tpz" "$CACHE/templates.tpz"
fi

"$CACHE/Godot.app/Contents/MacOS/Godot" --version
echo "GODOT_BIN=$CACHE/Godot.app/Contents/MacOS/Godot" >> "${GITHUB_ENV:-/dev/null}"

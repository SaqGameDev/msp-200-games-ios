#!/usr/bin/env bash
# Install Godot 4.8 editor (macOS universal) + export templates (cached by workflow).
set -euo pipefail
GODOT_VERSION="4.8"
BASE="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
CACHE="${GODOT_CACHE:-$HOME/.cache/godot-${GODOT_VERSION}}"
mkdir -p "$CACHE"

if [ ! -x "$CACHE/Godot.app/Contents/MacOS/Godot" ]; then
  curl -fsSL -o "$CACHE/godot.zip" "$BASE/Godot_v${GODOT_VERSION}-stable_macos.universal.zip"
  unzip -q -o "$CACHE/godot.zip" -d "$CACHE"
  rm -f "$CACHE/godot.zip"
fi

TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/${GODOT_VERSION}.stable"
if [ ! -f "$TPL_DIR/ios.zip" ]; then
  curl -fsSL -o "$CACHE/templates.tpz" "$BASE/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
  mkdir -p "$TPL_DIR"
  # tpz is a zip of templates/; extract only what iOS needs (+ version stamp)
  unzip -q -o "$CACHE/templates.tpz" "templates/ios.zip" "templates/version.txt" -d "$CACHE/tpz"
  cp "$CACHE/tpz/templates/ios.zip" "$CACHE/tpz/templates/version.txt" "$TPL_DIR/"
  rm -rf "$CACHE/tpz" "$CACHE/templates.tpz"
fi

"$CACHE/Godot.app/Contents/MacOS/Godot" --version
echo "GODOT_BIN=$CACHE/Godot.app/Contents/MacOS/Godot" >> "${GITHUB_ENV:-/dev/null}"

#!/usr/bin/env bash
# Export one game's Xcode project with Godot. Usage: export_xcode.sh <slug>
# Requires APPLE_TEAM_ID env (from GitHub secret; never committed).
set -euo pipefail
SLUG="$1"
: "${APPLE_TEAM_ID:?APPLE_TEAM_ID secret is required}"
GODOT_BIN="${GODOT_BIN:-$HOME/.cache/godot-4.8/Godot.app/Contents/MacOS/Godot}"
OUT="build/ios/$SLUG"
mkdir -p "$OUT"

# Inject Team ID into a throwaway copy of the preset (repo keeps placeholder).
PRESET="games/$SLUG/export_presets.cfg"
cp "$PRESET" "$PRESET.bak"
trap 'mv "$PRESET.bak" "$PRESET"' EXIT
sed -i '' "s/__APPLE_TEAM_ID__/${APPLE_TEAM_ID}/" "$PRESET"

"$GODOT_BIN" --headless --path "games/$SLUG" --import || true
"$GODOT_BIN" --headless --path "games/$SLUG" --export-release "iOS" "$PWD/$OUT/$SLUG.ipa"

# export_project_only=true => Godot writes <slug>.xcodeproj + <slug>/ next to the path
PROJ=$(find "$OUT" -maxdepth 2 -name "*.xcodeproj" | head -1)
[ -n "$PROJ" ] || { echo "ERROR: no .xcodeproj exported for $SLUG"; ls -la "$OUT"; exit 1; }
echo "XCODE_PROJ=$PROJ" >> "${GITHUB_ENV:-/dev/null}"
echo "Exported: $PROJ"

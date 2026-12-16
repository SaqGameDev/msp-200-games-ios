#!/usr/bin/env bash
# Export one game's Xcode project with Godot.
# Usage: export_xcode.sh <slug> [Portrait|Landscape]
# Requires APPLE_TEAM_ID env (from GitHub secret; never committed).
set -euo pipefail
SLUG="$1"; ORIENTATION="${2:-Portrait}"
APPLE_TEAM_ID="${APPLE_TEAM_ID:-ABCDE12345}"  # dummy for unsigned builds; real secret overrides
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

# Godot 4.8 exports LandscapeLeft regardless of project orientation (verified
# in local pilot export 2026-12-16), so pin supported orientations in the
# exported Info.plist to the game's catalogue orientation.
PLIST=$(find "$OUT" -maxdepth 2 -name "*-Info.plist" | head -1)
ORIENTATION="$ORIENTATION" python3 - "$PLIST" <<'PY'
import os, plistlib, sys
path = sys.argv[1]
d = plistlib.load(open(path, "rb"))
if os.environ["ORIENTATION"] == "Landscape":
    vals = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
else:
    vals = ["UIInterfaceOrientationPortrait"]
d["UISupportedInterfaceOrientations"] = vals
d["UISupportedInterfaceOrientations~ipad"] = vals
plistlib.dump(d, open(path, "wb"))
print("Orientations pinned:", vals)
PY
echo "XCODE_PROJ=$PROJ" >> "${GITHUB_ENV:-/dev/null}"
echo "Exported: $PROJ"

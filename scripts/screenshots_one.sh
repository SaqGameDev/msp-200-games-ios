#!/usr/bin/env bash
# REAL App Store screenshots from the iOS Simulator — no AI, no mockups.
# Usage: screenshots_one.sh <slug> <bundle_id> <Portrait|Landscape>
# Env: SIM_DEVICE (default "iPhone 17 Pro Max", 6.9" 1320x2868).
#      For 6.5" fallback set SIM_DEVICE="iPhone 14 Plus" (1284x2778).
# Godot's official template simulator slice is x86_64-only, so we build
# ARCHS=x86_64 and run under Rosetta on Apple Silicon runners.
set -euo pipefail
SLUG="$1"; BUNDLE_ID="$2"; ORIENTATION="${3:-Portrait}"
SIM_DEVICE="${SIM_DEVICE:-iPhone 17 Pro Max}"
OUT="build/ios/$SLUG"
PROJ=$(find "$OUT" -maxdepth 2 -name "*.xcodeproj" | head -1)
SCHEME=$(basename "$PROJ" .xcodeproj)

# Build simulator app (unsigned)
xcodebuild -project "$PROJ" -scheme "$SCHEME" -configuration Debug \
  -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
  ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO \
  -derivedDataPath "$OUT/sim-derived" \
  CODE_SIGNING_ALLOWED=NO build
APP=$(find "$OUT/sim-derived/Build/Products" -maxdepth 2 -name "*.app" | head -1)
[ -n "$APP" ] || { echo "ERROR: simulator .app not found for $SLUG"; exit 1; }

# Boot simulator (create if the named device type exists but no instance does)
UDID=$(xcrun simctl list devices available | grep -F "$SIM_DEVICE (" | head -1 \
       | grep -oE '[0-9A-F-]{36}' || true)
if [ -z "$UDID" ]; then
  RUNTIME=$(xcrun simctl list runtimes | grep -E "^iOS" | tail -1 | grep -oE 'com\.apple[^ ]*')
  UDID=$(xcrun simctl create "shots-$SLUG" "$SIM_DEVICE" "$RUNTIME")
fi
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
# Clean status bar for store screenshots
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged \
  --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true

xcrun simctl install "$UDID" "$APP"
mkdir -p "artifacts/screenshots/$SLUG"
for SCREEN in menu play; do
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  # --screen= is handled by framework.gd: enters menu / demo gameplay and stays
  xcrun simctl launch "$UDID" "$BUNDLE_ID" --screen="$SCREEN"
  sleep 6
  xcrun simctl io "$UDID" screenshot --type=png \
    "artifacts/screenshots/$SLUG/${SCREEN}.png"
  echo "captured $SLUG $SCREEN:"
  sips -g pixelWidth -g pixelHeight "artifacts/screenshots/$SLUG/${SCREEN}.png"
done
xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
if [ "$ORIENTATION" = "Landscape" ]; then
  echo "NOTE: landscape game — verify capture is 2868x1320 (6.9in). If the"
  echo "simulator captured portrait canvas, rotate device and re-run this game."
fi

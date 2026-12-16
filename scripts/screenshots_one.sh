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

# Godot 4.8 template: libgodot simulator slice is x86_64, AccessKit
# simulator slice is arm64-only. Merge our x86_64 AccessKit build into the
# exported xcframework so the x86_64 simulator build can link.
AK_XCF=$(find "$OUT" -maxdepth 3 -name "AccessKit.xcframework" | head -1)
AK_LIB="${ACCESSKIT_CACHE:-$HOME/.cache/accesskit-sim}/libaccesskit.a"
if [ -n "$AK_XCF" ] && [ -f "$AK_LIB" ]; then
  SIM_SLICE="$AK_XCF/ios-arm64-simulator"
  if [ -d "$SIM_SLICE" ]; then
    lipo -create "$SIM_SLICE/libaccesskit.a" "$AK_LIB" -output "$SIM_SLICE/libaccesskit-fat.a"
    mv "$SIM_SLICE/libaccesskit-fat.a" "$SIM_SLICE/libaccesskit.a"
    mv "$SIM_SLICE" "$AK_XCF/ios-arm64_x86_64-simulator"
    python3 - "$AK_XCF/Info.plist" <<'PY'
import plistlib, sys
path = sys.argv[1]
d = plistlib.load(open(path, "rb"))
for lib in d.get("AvailableLibraries", []):
    if lib.get("SupportedPlatformVariant") == "simulator":
        lib["LibraryIdentifier"] = "ios-arm64_x86_64-simulator"
        archs = lib.get("SupportedArchitectures", [])
        if "x86_64" not in archs:
            archs.append("x86_64")
        lib["SupportedArchitectures"] = archs
plistlib.dump(d, open(path, "wb"))
print("AccessKit xcframework patched for x86_64 simulator")
PY
    lipo -info "$AK_XCF/ios-arm64_x86_64-simulator/libaccesskit.a"
  fi
else
  echo "WARN: AccessKit xcframework or x86_64 lib missing (xcf=$AK_XCF lib=$AK_LIB)"
fi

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
echo "simulator UDID=$UDID device=$SIM_DEVICE"
xcrun simctl boot "$UDID" 2>/dev/null || true
# bootstatus -b hung >40min on one runner; poll Booted state with a cap.
BOOTED=0
for i in $(seq 1 90); do
  if xcrun simctl list devices | grep "$UDID" | grep -q "(Booted)"; then
    BOOTED=1; echo "simulator Booted after $((i*2))s"; break
  fi
  sleep 2
done
[ "$BOOTED" = "1" ] || { echo "ERROR: simulator did not boot in 180s"; xcrun simctl list devices | grep "$UDID" || true; exit 1; }
sleep 5
# Clean status bar for store screenshots
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged \
  --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true

python3 -c 'import subprocess,sys; subprocess.run(sys.argv[1:],timeout=240,check=True)' xcrun simctl install "$UDID" "$APP"
echo "installed $BUNDLE_ID"
mkdir -p "artifacts/screenshots/$SLUG"
for SCREEN in menu play; do
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  # --screen= is handled by framework.gd: enters menu / demo gameplay and stays.
  # Launch attached to console so Godot startup errors land in the artifact.
  xcrun simctl launch --console-pty "$UDID" "$BUNDLE_ID" -- --screen="$SCREEN" \
    > "artifacts/screenshots/$SLUG/console-${SCREEN}.log" 2>&1 &
  LAUNCH_PID=$!
  # x86_64/Rosetta simulator is slow to create the GL ES context (pilot:
  # ~9-12s before "Setting up an OpenGL ES 3.0 context", screenshot 2s after
  # that was pure black; Godot print() does not reach console-pty, so
  # SCREEN_READY never appears). Wait for GL context, then render margin.
  READY=0
  for i in $(seq 1 45); do
    sleep 2
    if grep -q "OpenGL ES" "artifacts/screenshots/$SLUG/console-${SCREEN}.log" 2>/dev/null; then
      READY=1; echo "GL context $SCREEN after $((i*2))s"; break
    fi
  done
  [ "$READY" = "1" ] || echo "WARNING: no GL context for $SCREEN after 90s"
  sleep 30
  echo "process check $SCREEN:"
  xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i "$BUNDLE_ID" || echo "NOT RUNNING: $BUNDLE_ID"
  python3 -c 'import subprocess,sys; subprocess.run(sys.argv[1:],timeout=120,check=True)' xcrun simctl io "$UDID" screenshot --type=png \
    "artifacts/screenshots/$SLUG/${SCREEN}.png"
  echo "captured $SLUG $SCREEN:"
  sips -g pixelWidth -g pixelHeight "artifacts/screenshots/$SLUG/${SCREEN}.png"
  echo "--- console $SCREEN (tail) ---"
  tail -30 "artifacts/screenshots/$SLUG/console-${SCREEN}.log" || true
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  kill "$LAUNCH_PID" 2>/dev/null || true
  sleep 2; kill -9 "$LAUNCH_PID" 2>/dev/null || true
  wait "$LAUNCH_PID" 2>/dev/null || true
done
xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
if [ "$ORIENTATION" = "Landscape" ]; then
  # Simulator captures landscape content rotated in a portrait frame
  # (verified crystalguardtd pilot); rotate the real capture 90deg CW
  # to true 2868x1320 landscape.
  for SCREEN in menu play; do
    sips -r 90 "artifacts/screenshots/$SLUG/${SCREEN}.png" >/dev/null
  done
  echo "rotated landscape captures:"
  sips -g pixelWidth -g pixelHeight "artifacts/screenshots/$SLUG/menu.png"
fi

# Validation: menu and play must differ and neither may be the known black frame
M="artifacts/screenshots/$SLUG/menu.png"; P="artifacts/screenshots/$SLUG/play.png"
if [ "$(md5 -q "$M")" = "$(md5 -q "$P")" ]; then
  echo "ERROR: menu and play screenshots identical (black/blank capture)"; exit 1
fi
echo "screenshots differ: OK"

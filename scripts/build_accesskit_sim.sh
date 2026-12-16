#!/usr/bin/env bash
# Build AccessKit C static lib for x86_64 iOS Simulator.
#
# Why: Godot 4.8's official iOS template is inconsistent for the simulator —
# libgodot's simulator slice is x86_64-only, but AccessKit.xcframework's
# simulator slice is arm64-only, so neither arch links. We build the missing
# x86_64 AccessKit slice from source (same version Godot 4.8 ships, 0.23.1)
# and screenshots_one.sh merges it into the exported project's xcframework.
# Screenshot builds only; shipped IPAs use the official template untouched.
set -euo pipefail
CACHE="${ACCESSKIT_CACHE:-$HOME/.cache/accesskit-sim}"
OUT="$CACHE/libaccesskit.a"
mkdir -p "$CACHE"
if [ -f "$OUT" ]; then
  echo "AccessKit x86_64 simulator lib cached: $OUT"
  lipo -info "$OUT" || true
  exit 0
fi

# Rust toolchain + iOS simulator target
if ! command -v rustup >/dev/null 2>&1; then
  curl -fsSL --retry 6 --retry-all-errors https://sh.rustup.rs | sh -s -- -y --profile minimal
  export PATH="$HOME/.cargo/bin:$PATH"
fi
rustup target add x86_64-apple-ios

WORK="$CACHE/src"
rm -rf "$WORK"
git clone --depth 1 --branch 0.23.1 --recurse-submodules --shallow-submodules \
  https://github.com/godotengine/godot-accesskit-c-static.git "$WORK"

cmake -S "$WORK/accesskit-c" -B "$WORK/build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT=iphonesimulator \
  -DCMAKE_OSX_ARCHITECTURES=x86_64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 \
  -DRust_CARGO_TARGET=x86_64-apple-ios
cmake --build "$WORK/build" --config Release

LIB=$(find "$WORK/build" -name "libaccesskit.a" | head -1)
[ -n "$LIB" ] || { echo "ERROR: libaccesskit.a not produced"; find "$WORK/build" -name "*.a"; exit 1; }
cp "$LIB" "$OUT"
lipo -info "$OUT"
echo "Built: $OUT"

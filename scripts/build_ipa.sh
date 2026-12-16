#!/usr/bin/env bash
# Archive + export a signed App Store IPA for one game.
# Usage: build_ipa.sh <slug> <bundle_id>
# Secrets (env, from GitHub Actions secrets — never echoed):
#   APPLE_TEAM_ID, ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8_BASE64
# Optional manual-signing fallback:
#   DIST_CERT_P12_BASE64, DIST_CERT_PASSWORD
set -euo pipefail
SLUG="$1"; BUNDLE_ID="$2"
: "${APPLE_TEAM_ID:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_P8_BASE64:?}"
OUT="build/ios/$SLUG"
PROJ=$(find "$OUT" -maxdepth 2 -name "*.xcodeproj" | head -1)
SCHEME=$(basename "$PROJ" .xcodeproj)

# ASC API key for automatic signing / provisioning updates
KEY_PATH="$RUNNER_TEMP/AuthKey_${ASC_KEY_ID}.p8"
echo "$ASC_KEY_P8_BASE64" | base64 --decode > "$KEY_PATH"
chmod 600 "$KEY_PATH"

# Optional: import distribution certificate if provided
if [ -n "${DIST_CERT_P12_BASE64:-}" ]; then
  KC="$RUNNER_TEMP/build.keychain-db"; KC_PASS="$(uuidgen)"
  security create-keychain -p "$KC_PASS" "$KC"
  security set-keychain-settings -lut 21600 "$KC"
  security unlock-keychain -p "$KC_PASS" "$KC"
  echo "$DIST_CERT_P12_BASE64" | base64 --decode > "$RUNNER_TEMP/dist.p12"
  security import "$RUNNER_TEMP/dist.p12" -k "$KC" -P "${DIST_CERT_PASSWORD:-}" \
    -T /usr/bin/codesign -T /usr/bin/security
  security list-keychains -d user -s "$KC" login.keychain-db
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KC_PASS" "$KC" >/dev/null
  rm -f "$RUNNER_TEMP/dist.p12"
fi

xcodebuild -project "$PROJ" -scheme "$SCHEME" -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$OUT/$SLUG.xcarchive" \
  DEVELOPMENT_TEAM="$APPLE_TEAM_ID" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$ASC_KEY_ID" \
  -authenticationKeyIssuerID "$ASC_ISSUER_ID" \
  archive

cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>${APPLE_TEAM_ID}</string>
  <key>uploadSymbols</key><true/>
  <key>stripSwiftSymbols</key><true/>
</dict></plist>
PLIST

xcodebuild -exportArchive \
  -archivePath "$OUT/$SLUG.xcarchive" \
  -exportPath "$OUT/ipa" \
  -exportOptionsPlist "$OUT/ExportOptions.plist" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$ASC_KEY_ID" \
  -authenticationKeyIssuerID "$ASC_ISSUER_ID"

rm -f "$KEY_PATH"
IPA=$(find "$OUT/ipa" -name "*.ipa" | head -1)
[ -n "$IPA" ] || { echo "ERROR: no IPA produced for $SLUG"; exit 1; }
mkdir -p artifacts
cp "$IPA" "artifacts/${SLUG}.ipa"
echo "IPA ready: artifacts/${SLUG}.ipa ($(stat -f%z "artifacts/${SLUG}.ipa") bytes)"

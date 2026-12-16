#!/usr/bin/env bash
# Capture screenshots for a chunk of games sequentially on one runner.
# Env: GAMES="slug|bundle|orientation;slug|bundle|orientation;..."
set -uo pipefail
mkdir -p artifacts/screenshots
FAILURES=""
IFS=';' read -ra ENTRIES <<< "$GAMES"
for entry in "${ENTRIES[@]}"; do
  IFS='|' read -r SLUG BUNDLE_ID ORIENTATION <<< "$entry"
  echo "=== $SLUG ($ORIENTATION) ==="
  if bash scripts/export_xcode.sh "$SLUG" "$ORIENTATION" \
     && bash scripts/screenshots_one.sh "$SLUG" "$BUNDLE_ID" "$ORIENTATION"; then
    echo "OK $SLUG"
  else
    echo "FAILED $SLUG"
    FAILURES="$FAILURES $SLUG"
  fi
  rm -rf "build/ios/$SLUG"
done
if [ -n "$FAILURES" ]; then
  echo "chunk failures:$FAILURES"
  echo "$FAILURES" > artifacts/screenshots/FAILURES.txt
  exit 1
fi
echo "chunk complete: all games captured"

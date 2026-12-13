#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/TVBoxServer.app"
VERSION="1.0.0"
OUTPUT_DIR="$ROOT/dist/releases"
ZIP="$OUTPUT_DIR/TVBoxServer-macOS-arm64-$VERSION.zip"

if [[ -z "${TVBOX_DEVELOPER_IDENTITY:-}" ]]; then
  echo "Set TVBOX_DEVELOPER_IDENTITY to a Developer ID Application identity." >&2
  exit 2
fi
if [[ -z "${TVBOX_NOTARY_PROFILE:-}" ]]; then
  echo "Set TVBOX_NOTARY_PROFILE to a notarytool Keychain profile." >&2
  exit 2
fi

"$ROOT/Scripts/package-app.sh"
codesign --force --deep --options runtime --timestamp \
  --sign "$TVBOX_DEVELOPER_IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

mkdir -p "$OUTPUT_DIR"
SUBMISSION_ZIP="$OUTPUT_DIR/TVBoxServer-macOS-arm64-$VERSION-notary.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$SUBMISSION_ZIP"
xcrun notarytool submit "$SUBMISSION_ZIP" \
  --keychain-profile "$TVBOX_NOTARY_PROFILE" --wait
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=2 "$APP"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
rm -f "$SUBMISSION_ZIP"
shasum -a 256 "$ZIP" > "$OUTPUT_DIR/SHA256SUMS-macOS.txt"
echo "Created notarized release package: $ZIP"

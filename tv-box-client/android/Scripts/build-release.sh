#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="1.0.0"
SDK_ROOT="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
BUILD_TOOLS_VERSION="${ANDROID_BUILD_TOOLS_VERSION:-33.0.2}"
APK_SIGNER="$SDK_ROOT/build-tools/$BUILD_TOOLS_VERSION/apksigner"
SOURCE_APK="$ROOT/app/build/outputs/apk/java/release/TVBox_release-java.apk"
OUTPUT_DIR="$ROOT/../../tv-box-server/mac/dist/releases"
OUTPUT_APK="$OUTPUT_DIR/TVBox-Android-java-armv7-arm64-v$VERSION.apk"

for name in TVBOX_RELEASE_STORE_FILE TVBOX_RELEASE_STORE_PASSWORD TVBOX_RELEASE_KEY_ALIAS TVBOX_RELEASE_KEY_PASSWORD; do
  if [[ -z "${!name:-}" ]]; then
    echo "Required environment variable is missing: $name" >&2
    exit 2
  fi
done
if [[ -z "$SDK_ROOT" || ! -x "$APK_SIGNER" ]]; then
  echo "Set ANDROID_HOME/ANDROID_SDK_ROOT and ANDROID_BUILD_TOOLS_VERSION." >&2
  exit 2
fi

cd "$ROOT"
bash ./gradlew --no-daemon assembleJavaRelease
mkdir -p "$OUTPUT_DIR"
cp "$SOURCE_APK" "$OUTPUT_APK"
"$APK_SIGNER" verify --verbose --print-certs "$OUTPUT_APK"
shasum -a 256 "$OUTPUT_APK" > "$OUTPUT_DIR/SHA256SUMS-android.txt"
echo "Created signed Android release package: $OUTPUT_APK"

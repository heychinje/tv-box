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
CONFIG_FILE="${TVBOX_RELEASE_CONFIG:-$HOME/.config/tvbox/release.env}"

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Release config not found: $CONFIG_FILE" >&2
  exit 2
fi
set -a
# This is a user-owned shell config file protected by mode 600.
. "$CONFIG_FILE"
set +a

if [[ -z "${TVBOX_RELEASE_STORE_FILE:-}" ]]; then
  echo "Set TVBOX_RELEASE_STORE_FILE to the absolute path of the local keystore." >&2
  exit 2
fi
if [[ -z "${TVBOX_RELEASE_KEY_ALIAS:-}" ]]; then
  echo "Set TVBOX_RELEASE_KEY_ALIAS to the keystore alias." >&2
  exit 2
fi
for name in TVBOX_RELEASE_STORE_PASSWORD TVBOX_RELEASE_KEY_PASSWORD; do
  value="${!name:-}"
  if [[ -z "$value" || "$value" == REPLACE_* ]]; then
    echo "Set $name in $CONFIG_FILE before building." >&2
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

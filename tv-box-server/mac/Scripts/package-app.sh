#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
swift build -c release

APP="$ROOT/dist/TVBoxServer.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/TVBoxServer "$APP/Contents/MacOS/TVBoxServer"
cp -R .build/out/Products/Release/TVBoxServer_TVBoxServer.bundle "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>TVBoxServer</string>
<key>CFBundleIdentifier</key><string>local.tvboxserver.mac</string>
<key>CFBundleName</key><string>TVBoxServer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>在局域网中广播 TVBoxServer，让电视上的 TVBox 自动发现并加载配置。</string>
<key>NSBonjourServices</key><array><string>_tvboxserver._tcp</string></array>
</dict></plist>
PLIST
echo "Created $APP"

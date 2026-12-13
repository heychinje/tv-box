# TVBoxServer for macOS

Version: **1.0.0**.

This directory contains the native SwiftUI menu-bar app and its server resources. The app serves TVBox configuration files to Android TVs on the local network and advertises the service through Bonjour.

## Native app

Requirements: macOS 13+ and Xcode with Swift 5.9 or newer.

```sh
swift build
swift run
```

On first launch, the app copies `Sources/TVBoxServer/Resources/DefaultServe` into `~/Library/Application Support/TVBoxServer/serve`. Existing user data is preserved on later launches. The default HTTP port is 8000.

## Server files and legacy scripts

- `Sources/TVBoxServer/Resources/DefaultServe`: resources bundled into the app on first launch.
- `serve/`: editable configuration snapshot used by the standalone Python HTTP scripts.
- `start-server.sh`, `stop-server.sh`, `verify-server.sh`: legacy/manual static HTTP service and diagnostics.
- `optional/`: optional LaunchAgent template for the standalone script service.
- `tools/`, `screenshots/`, `apk/`: diagnostics, historical TV verification screenshots, and a local APK artifact. Binary artifacts are not committed.

For the native app, edit the active user data at `~/Library/Application Support/TVBoxServer/serve`. The bundled defaults are copied only when that directory does not already exist.

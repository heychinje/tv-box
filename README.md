# TVBox

TVBoxServer (macOS) and TVBoxOS client (Android TV), organized as one repository.

## Current versions

- macOS server: **1.0.0** (`server-v1.0.0`)
- Android TV client: **1.0.0** (`client-v1.0.0`)

## Project layout

- [`tv-box-server/mac`](tv-box-server/mac/README.md): native macOS app, bundled default resources, legacy HTTP scripts, and server data.
- [`tv-box-client/android`](tv-box-client/android/README.md): Android TVBoxOS source and local discovery/configuration changes.
- [`doc`](doc/README.md): build, deployment, live-source notes, and the archived original source ZIP.
- [`正式发布签名配置.md`](doc/正式发布签名配置.md): local signing and notarization setup for release builds.

## Build

macOS app:

```sh
cd tv-box-server/mac
swift build
swift run
```

Android TV client (requires the Android SDK and JDK configured locally):

```sh
cd tv-box-client/android
./gradlew assembleJavaDebug
```

The Android output is written under `app/build/outputs/apk/java/debug/`. Local SDK paths, signing keys, build outputs, and packaged application binaries are intentionally excluded from Git. The upstream Android license and notices remain in the Android project; no blanket license is added to this combined repository.

## Server data

The Mac server serves files from its configured resource directory. The initial TVBox configuration and related resources are snapshots; external site and stream availability can change. Review and validate any source before publishing it to a TV.

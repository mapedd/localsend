# Drag received files into other apps

On macOS, click and drag a completed file row from the receive progress screen or receive history into Finder, Mail, a chat app, or another app that accepts files. Quick Save also shows a draggable file preview in its completion popup.

On iOS, touch and hold a completed file row until it lifts, then drag it into another app. On iPad, place the destination beside LocalSend; on iPhone, keep holding the file while switching apps with another finger.

- Files are offered as copies. The original stays in LocalSend's receiving folder.
- Clicking or tapping a row still opens the file.
- Starting a drag cancels the progress screen's Auto Finish countdown or the Quick Save popup's close countdown.
- Only completed local files are draggable. Text messages, missing files, failed/incomplete transfers, and gallery-only entries are excluded.
- On iOS, choose **Save to folder** for photos/videos you want to drag. LocalSend deletes the temporary source after saving directly to Photos, so gallery-only entries have no file to export.
- Native drag gestures and which file types a destination accepts depend on the receiving app. This feature does not implement a continuous drag gesture between separate devices.

## Implementation

`ReceivedFileDrag` uses `super_drag_and_drop` for native Apple drag sessions. macOS publishes the saved file URL. iOS resolves the file extension through Apple's type registry and provides a typed file representation on demand, streaming the source instead of loading the entire file into memory. Both platforms offer only the copy operation.

The native package's stable 0.9.1 release supports the repository's Flutter 3.41.9 SDK. Its older `device_info_plus` constraint is overridden to the app's existing 12.4.0 version; its only platform-specific device-info use is the unchanged Android `version.sdkInt` API. The prerelease native package requires Flutter 3.44 or later.

## Validation

From `app/`:

```sh
fvm flutter pub get
fvm flutter analyze --no-pub
fvm flutter test --no-pub
fvm flutter build macos --debug
```

For a local ad-hoc macOS build with Xcode 27 (which requires macOS 12 or later), after Flutter has generated the macOS configuration and installed pods:

```sh
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner \
  -configuration Debug -derivedDataPath build/macos \
  -destination 'platform=macOS,arch=arm64' \
  MACOSX_DEPLOYMENT_TARGET=12.0 CODE_SIGN_IDENTITY=- \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=
```

These command-line overrides are for local testing; the project deployment target and distribution signing configuration remain in the project files. If Rust was installed with Homebrew, include `/opt/homebrew/opt/rustup/bin` in the build shell's PATH.

Manual checks:

1. Receive a text file, image, and PDF; drag each from the progress screen and history into Finder/Files and a compatible app.
2. Verify a click/tap still opens the file, and the original remains after dropping elsewhere.
3. Enable Auto Finish or Quick Save and start dragging before the countdown ends; the source UI should stay open.
4. Cancel a drag and drop back onto LocalSend; it should not add the received file to the Send tab.
5. Delete a file in Finder/Files and attempt to drag its history entry; it should not initiate a native drag.
6. On iOS, test switching apps while holding a file and cancellation during a large file export.

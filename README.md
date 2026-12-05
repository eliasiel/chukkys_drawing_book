# Chukky's Drawing Book

A landscape drawing and coloring app built with Flutter. Children can fill themed illustrations or create their own pictures using brushes, shapes, letters, and stickers. Artwork is saved locally between sessions.

![Animated intro title screen](docs/images/intro.png)

## Features

- **Themed coloring:** nine categories of SVG illustrations with bucket filling and page navigation.
- **Free drawing:** colored paper, pencil, crayon, spray, glow, rainbow trails, and patterns.
- **Creative tools:** stickers, geometric shapes, letters, numbers, and undo.
- **Local persistence:** saved canvas images and thumbnails, with queued disk writes.
- **Audio and animation:** bundled music, sound effects, animated previews, and a session intro.

The current application has no account flow or cloud synchronization. Advertising is represented by a disabled service placeholder.

## Screenshots

Themed coloring with the paint bucket:

![Themed coloring with the paint bucket](docs/images/themed-coloring.jpg)

Free drawing with shapes and stickers:

![Free drawing canvas](docs/images/free-drawing.png)

The intro image is a frame from the opening animation; the drawing images are existing phone captures from the project.

## Architecture

The drawing controller owns tool selection and drawing history. Rendering and fill services handle canvas operations; revision checks discard stale asynchronous work when the user changes pages. The local store serializes disk operations to keep saved drawings and thumbnails consistent.

```mermaid
flowchart TD
    App[Flutter app and routing] --> Pages[Mode, theme, and image selection]
    Pages --> Screen[Drawing screen and canvas]
    Screen <--> Controller[DrawingController]
    Controller --> Fill[Raster and vector fill services]
    Screen --> Render[Canvas rendering]
    Screen --> Store[SavedDrawingsStore]
    Store --> Disk[App-private files and thumbnails]
    App --> Audio[AudioService through Provider]
    Screen --> Assets[Bundled illustrations and tool assets]
```

See [development notes](docs/development.md) for the repository layout and asset workflow.

## Run locally

Use Flutter 3.41.6 (the SDK used for validation), Android SDK API 36, and a compatible Java 17 or newer toolchain. The dependency lockfile requires Dart 3.11 or later. The Android project requires API 24 or later on the device. Dependency versions are recorded in `pubspec.lock`.

From the repository root:

```sh
flutter pub get
flutter run
```

Start an Android emulator or connect a device first. The application uses landscape orientation and immersive system UI.

## Validate

```sh
flutter analyze
flutter test
flutter build apk --debug
```

Tests cover drawing operations, fill behavior, persistence, navigation, and widget regressions. Device testing is still needed for audio/video playback, lifecycle behavior, and screen-size differences.

## Project status and limitations

The core drawing and coloring flows are implemented. This repository targets Android. Platform runners for iOS, web, Linux, macOS, and Windows are not included or validated. Saved drawings remain in app-private storage, with no user-facing backup or synchronization workflow.

Release signing uses local Android configuration and is separate from the debug build above. Signing keys, raw animation exports, store drafts, and full screenshot collections are excluded from version control.

Useful next steps include broader device coverage, accessibility review, and an explicit drawing export/backup flow.

## Licensing

No project-wide license has been granted. Code, artwork, and audio remain subject to their respective owners' rights. Third-party font notices are kept alongside their font files.

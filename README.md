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

Choose between themed coloring and free drawing:

![Drawing mode selection](docs/images/mode-selection.png)

Browse the coloring themes:

![Theme selection with space, beach, and monster illustrations](docs/images/theme-selection.png)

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

## Tests and validation

The project includes **387 automated unit and widget tests**, all passing in the latest validation run with Flutter 3.41.6 on December 5, 2026. Static analysis and the Android debug build also passed.

| Area | What the tests exercise | Test sources |
| --- | --- | --- |
| Drawing interactions | Controller state, navigation, asynchronous revision guards, pixel output, and drawing workflows | [Drawing tests](test/features/drawing/) |
| Fill algorithms | Raster flood fill, shape filling, vector regions, masks, and edge halos | [Flood fill](test/flood_fill_engine_test.dart), [shape fill](test/shape_fill_engine_test.dart), [bucket fill](test/bucket_fill_test.dart) |
| Local persistence | Saved drawing state, thumbnails, and disk-backed storage | [Storage tests](test/data/) |
| Free drawing | Paper choices, color selection, labels, and save keys | [Free-drawing tests](test/features/free_drawing/) |
| Assets and shared UI | Theme/page asset references, region masks, colors, strings, and app startup | [Core tests](test/core/), [startup test](test/widget_test.dart) |

Run the full suite from the repository root; no connected device is required:

```sh
flutter pub get
flutter test
```

Run a focused group or test file:

```sh
flutter test test/features/drawing/
flutter test test/data/saved_drawings_store_disk_test.dart
```

For static analysis and an Android build check:

```sh
flutter analyze
flutter build apk --debug
```

The test count describes executed tests, not a measured code-coverage percentage. Device testing is still needed for audio/video playback, lifecycle behavior, and screen-size differences.

## Project status and limitations

The core drawing and coloring flows are implemented. This repository targets Android. Platform runners for iOS, web, Linux, macOS, and Windows are not included or validated. Saved drawings remain in app-private storage, with no user-facing backup or synchronization workflow.

Release signing uses local Android configuration and is separate from the debug build above. Signing keys, raw animation exports, store drafts, and full screenshot collections are excluded from version control.

Useful next steps include broader device coverage, accessibility review, and an explicit drawing export/backup flow.

## Licensing

No project-wide license has been granted. Code, artwork, and audio remain subject to their respective owners' rights. Third-party font notices are kept alongside their font files.

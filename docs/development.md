# Development

## Layout

| Path | Purpose |
| --- | --- |
| `lib/app/` | App startup, intro, and routing |
| `lib/core/` | Theme, constants, asset paths, and shared utilities |
| `lib/features/` | Selection screens and drawing tools, rendering, and fill services |
| `lib/data/` | On-device drawing persistence |
| `lib/services/` | Audio and disabled advertising placeholder |
| `assets/` | Media and illustrations declared by `pubspec.yaml` |
| `test/` | Unit and widget regression tests |
| `tools/` | Python artwork preparation and vector-region utilities |
| `tool/` | Dart development utilities |
| `docs/images/` | Selected app screenshots |

## Assets

Runtime assets are declared explicitly in `pubspec.yaml`; centralized references live in `lib/core/constants/asset_paths.dart`. When adding a page, keep its SVG and any associated region data together. Filenames ending in `(1)` can be runtime inputs and are not automatically treated as duplicates.

Raw animation frame sequences and the HQ source-artwork directory stay local. Only the intro videos and theme animation directory are retained from the animation workspace. Do not replace runtime images with incomplete source exports.

Python tools have separate dependencies in `tools/requirements.txt`; optional segmentation dependencies are in `tools/requirements-sam.txt`. They are not required to run the Flutter application. Tools that generate demonstration images produce illustrations, not evidence of an app/device run.

## Configuration

- `pubspec.yaml`: package version, dependencies, assets, fonts, and launcher icon configuration.
- `android/app/build.gradle.kts`: Android identity, SDK settings, and release signing behavior.
- `android/key.properties.template`: example local signing configuration. Actual properties and keystores must remain private.

Regenerate launcher icons after changing their source image with `dart run flutter_launcher_icons`.

The repository's automated checks do not perform Play Console submission or validate store-policy declarations.

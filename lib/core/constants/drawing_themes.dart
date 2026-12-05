import 'package:flutter/material.dart';

import 'asset_paths.dart';

/// A coloring-book theme: a named collection of SVG images with display metadata.
class DrawingTheme {
  final String id;
  final String name;
  final String emoji;
  final Color  cardColor;
  final List<String> images;

  /// Full-screen background on [ImageSelectScreen] (PNG under `assets/UI/`).
  final String imageSelectBackground;

  /// SVG shown in the theme card circle. Falls back to [images.first] if null.
  final String? previewIcon;

  const DrawingTheme({
    required this.id,
    required this.name,
    required this.emoji,
    required this.cardColor,
    required this.images,
    required this.imageSelectBackground,
    this.previewIcon,
  });

  String get previewImage => previewIcon ?? images.first;
}

/// All available themes — one per asset sub-folder under assets/images/.
/// The [ThemeSelectScreen] and [ImageSelectScreen] pick them up automatically.
abstract final class DrawingThemes {
  static const animals = DrawingTheme(
    id:                    'Animals',
    name:                  'Animals',
    emoji:                 '🐘',
    cardColor:             Color(0xFFFF8A65),
    imageSelectBackground: 'assets/UI/theme_orange_bg.png',
    images:                AssetPaths.animalsImages,
    previewIcon:           AssetPaths.iconLion,
  );

  static const dinosaurs = DrawingTheme(
    id:                    'Dinosaurs',
    name:                  'Dinosaurs',
    emoji:                 '🦕',
    cardColor:             Color(0xFF66BB6A),
    imageSelectBackground: 'assets/UI/theme_green.png',
    images:                AssetPaths.dinosaursImages,
    previewIcon:           AssetPaths.iconDinosaur,
  );

  static const fantasy = DrawingTheme(
    id:                    'Fantasy',
    name:                  'Fantasy',
    emoji:                 '🦄',
    cardColor:             Color(0xFFEC407A),
    imageSelectBackground: 'assets/UI/theme_pink_bg.png',
    images:                AssetPaths.fantasyImages,
    previewIcon:           AssetPaths.iconUnicorn,
  );

  static const space = DrawingTheme(
    id:                    'Space',
    name:                  'Space',
    emoji:                 '🚀',
    cardColor:             Color(0xFF5C6BC0),
    imageSelectBackground: 'assets/UI/theme_blue_bg.png',
    images:                AssetPaths.spaceImages,
    previewIcon:           AssetPaths.iconAstronaut,
  );

  static const beach = DrawingTheme(
    id:                    'The Beach',
    name:                  'The Beach',
    emoji:                 '🏖️',
    cardColor:             Color(0xFF4DD0E1),
    imageSelectBackground: 'assets/UI/theme_cyan_bg.png',
    images:                AssetPaths.beachImages,
    previewIcon:           AssetPaths.iconCrab,
  );

  static const monsters = DrawingTheme(
    id:                    'Monsters',
    name:                  'Monsters',
    emoji:                 '👾',
    cardColor:             Color(0xFFAB47BC),
    imageSelectBackground: 'assets/UI/theme_purple_bg.png',
    images:                AssetPaths.monstersImages,
    previewIcon:           AssetPaths.iconMonster,
  );

  static const transportation = DrawingTheme(
    id:                    'Transportation',
    name:                  'Transportation',
    emoji:                 '🚗',
    cardColor:             Color(0xFF29B6F6),
    imageSelectBackground: 'assets/UI/theme_lightblue_bg.png',
    images:                AssetPaths.transportationImages,
    previewIcon:           AssetPaths.iconCar,
  );

  static const holidays = DrawingTheme(
    id:                    'Holidays',
    name:                  'Holidays',
    emoji:                 '🎃',
    cardColor:             Color(0xFFFF7043),
    imageSelectBackground: 'assets/UI/theme_orange_bg_2.png',
    images:                AssetPaths.holidaysImages,
    previewIcon:           AssetPaths.iconHalloweenPumpkin,
  );

  static const family = DrawingTheme(
    id:                    'Family',
    name:                  'Family',
    emoji:                 '👨‍👩‍👧',
    cardColor:             Color(0xFFFFCA28),
    imageSelectBackground: 'assets/UI/theme_yellow_bg.png',
    images:                AssetPaths.familyImages,
    previewIcon:           AssetPaths.iconFamily,
  );

  static const all = <DrawingTheme>[
    animals,
    dinosaurs,
    fantasy,
    space,
    beach,
    monsters,
    transportation,
    holidays,
    family,
  ];
}

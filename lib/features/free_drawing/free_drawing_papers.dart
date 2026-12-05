import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants/asset_paths.dart';
import '../../data/saved_drawings_store.dart';

/// One free-canvas paper color (picker + canvas + save slot).
class FreeDrawingPaper {
  const FreeDrawingPaper({
    required this.id,
    required this.label,
    required this.color,
  });

  final String id;
  final String label;
  final Color color;

  /// Opaque paper for the live canvas ([ColoredBox] / painter base).
  Color get canvasColor => color.withValues(alpha: 1.0);
}

/// Canonical paper list — use these instances everywhere so save keys stay stable.
abstract final class FreeDrawingPapers {
  static const white = FreeDrawingPaper(
    id: 'white',
    label: 'White',
    color: Color(0xFFFFFFFF),
  );
  static const black = FreeDrawingPaper(
    id: 'black',
    label: 'Black',
    color: Color.fromARGB(255, 0, 0, 0),
  );
  static const blue = FreeDrawingPaper(
    id: 'blue',
    label: 'Blue',
    color: Color(0xFFB3E5FC),
  );
  static const pink = FreeDrawingPaper(
    id: 'pink',
    label: 'Pink',
    color: Color(0xFFFCE4EC),
  );
  static const yellow = FreeDrawingPaper(
    id: 'yellow',
    label: 'Yellow',
    color: Color(0xFFFFF9C4),
  );
  static const green = FreeDrawingPaper(
    id: 'green',
    label: 'Green',
    color: Color(0xFFC8E6C9),
  );

  static const List<FreeDrawingPaper> all = [
    white,
    black,
    blue,
    pink,
    yellow,
    green,
  ];
}

/// Resolves load/save keys for free canvas (current id + older on-disk formats).
abstract final class FreeDrawingSaveKeys {
  static String primary(String paperId) =>
      AssetPaths.freeDrawingSaveKey(paperId);

  /// Older builds used ARGB hex; black/white id keys match legacy names exactly.
  static List<String> legacyKeys(FreeDrawingPaper paper) => [
        AssetPaths.freeDrawingSaveKeyArgb(paper.color),
      ];

  static List<String> keysForLoad(FreeDrawingPaper paper) => [
        primary(paper.id),
        ...legacyKeys(paper),
      ];

  static Uint8List? loadState(FreeDrawingPaper paper) {
    for (final key in keysForLoad(paper)) {
      final bytes = SavedDrawingsStore.getState(key);
      if (bytes != null) return bytes;
    }
    return null;
  }

  /// Clear every format so a legacy fallback cannot resurrect the drawing.
  static Future<void> deleteAll(FreeDrawingPaper paper) async {
    await Future.wait(
        keysForLoad(paper).toSet().map(SavedDrawingsStore.delete));
  }

  /// After writing the canonical key, drop superseded ARGB slot for this paper only.
  static void dropLegacySlots(FreeDrawingPaper paper) {
    final canonical = primary(paper.id);
    for (final key in legacyKeys(paper)) {
      if (key == canonical) continue;
      if (SavedDrawingsStore.has(key)) {
        SavedDrawingsStore.delete(key);
      }
    }
  }
}

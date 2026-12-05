import 'package:flutter/material.dart';

/// Undo token for a themed bucket fill on a precomputed SVG region.
///
/// Not painted — [DrawingPainter] skips this type. Colours live in
/// [DrawingController.regionColors] and are composited into [regionFillLayer].
class RegionFillAction {
  RegionFillAction({
    required this.regionId,
    required this.previousColor,
    required this.newColor,
    this.previousPatternIndex,
    this.patternIndex,
  });

  final int regionId;
  final Color? previousColor;
  final Color newColor;

  /// Pattern index before this fill (`null` = solid or cleared).
  final int? previousPatternIndex;

  /// When non-null the region was filled with a pattern tile at this index.
  final int? patternIndex;
}

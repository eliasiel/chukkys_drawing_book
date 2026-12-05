import 'dart:ui';

import '../domain/glyph_shape_painting.dart';
import '../domain/shape_interior_fill_action.dart';
import '../domain/shape_paths.dart';
import '../domain/stroke.dart';

/// Vector bucket fill for drag-placed [SimpleShape] outlines.
///
/// Raster flood fill fails on these because the same geometry is painted with
/// anti-aliased strokes into a bitmap: boundary pixels are blended, so a seed
/// tolerance that is loose enough to bridge AA gaps can leak, while a tight
/// tolerance leaves halos. Here we use the analytic [Path] the app already uses
/// to draw the outline.
abstract final class ShapeFillEngine {
  /// Returns the top-most placed outline whose interior contains [canvasPoint],
  /// or `null` if none.
  ///
  /// **Order:** last matching stroke in [actions] wins (most recently drawn on
  /// top). Each candidate is cheap-rejected with its [Stroke.shapeRect] before
  /// [Path.contains].
  ///
  /// Skips [ShapeInteriorFillAction] entries.
  static Stroke? hitTestTopMostPlacedOutline(
    List<dynamic> actions,
    Offset canvasPoint,
  ) {
    for (var i = actions.length - 1; i >= 0; i--) {
      final a = actions[i];
      if (a is ShapeInteriorFillAction) continue;
      if (a is! Stroke) continue;
      if (a.simpleShape == null || a.shapeRect == null) continue;
      final r = a.shapeRect!;
      if (!r.contains(canvasPoint)) continue;
      if (a.simpleShape == SimpleShape.glyph) {
        final g = a.shapeGlyph;
        if (g == null || g.isEmpty) continue;
        if (GlyphShapePainting.hitTest(canvasPoint, r, g)) return a;
        continue;
      }
      final path = ShapePaths.pathInRect(a.simpleShape!, r);
      if (path.contains(canvasPoint)) return a;
    }
    return null;
  }
}

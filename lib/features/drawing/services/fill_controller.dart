import 'package:flutter/material.dart';

import '../domain/tool.dart';
import '../drawing_controller.dart';
import 'shape_fill_engine.dart';

/// Result of attempting a vector bucket fill on placed outline geometry.
enum VectorFillAttempt {
  /// Tap was not on a placed outline, or tool mode uses raster fill only.
  notApplicable,

  /// Same colour already — skip work and raster pass.
  unchanged,

  /// [Stroke.interiorFillColor] updated; undo token pushed.
  applied,
}

// ── Architecture (hybrid bucket) ───────────────────────────────────────────
//
// **Why pure flood fill struggles on vector shapes**
//
// The bucket seeds in a rasterized buffer. Strokes and SVG outlines use
// anti-aliasing, so “ink” is not a hard 0/1 mask: boundary pixels are blended
// with paper. A flood that treats similar colours as passable can leak through
// a 1px AA seam; a conservative match leaves visible gaps. That mismatch is
// fundamental: the fill algorithm sees pixels, while the authoring model is
// continuous geometry.
//
// **Hybrid approach**
//
// 1. **Vector path (primary)** — For drag-placed outline shapes we already have
//    a closed [Path] ([ShapePaths.pathInRect]). [Path.contains] classifies the
//    tap; we paint the interior by storing [Stroke.interiorFillColor] (tight,
//    no AA guessing). O(N) over ~100 actions with a bounding-rect pretest.
//
// 2. **Raster flood fill (fallback)** — Freehand ink, stickers, pattern fills,
//    rainbow fills, and themed SVG line art still use [FloodFillEngine] on
//    rendered RGBA buffers (scanline, iterative, isolate for large images).
//
// **Optional future: mask-ID pipeline**
//
// For maximum correctness on imported art without clean paths, an offscreen
// pass can rasterize closed regions to solid region IDs ([isAntiAlias]=false),
// flood on IDs, then map IDs back to display colours. Not required when vector
// paths exist; kept as a documented extension point.
//
// **Performance**
//
// Vector hit tests are synchronous and cheap. Raster work stays in
// [FloodFillService] with [Isolate.run] above a pixel threshold so the UI
// thread only does capture/decode I/O.

/// Chooses vector vs raster bucket behaviour for [DrawingCanvas].
abstract final class FillController {
  /// Solid [Tool.fill] only (not pattern brush, not rainbow spectrum): if the tap
  /// lands inside a placed outline, updates vector interior colour.
  static VectorFillAttempt tryApplyVectorPlacedShapeFill({
    required DrawingController controller,
    required Offset canvasPoint,
    required Color fillColor,
    required bool isPatternFill,
  }) {
    if (isPatternFill || controller.selectedTool != Tool.fill) {
      return VectorFillAttempt.notApplicable;
    }
    if (controller.isRainbow) return VectorFillAttempt.notApplicable;

    final hit = ShapeFillEngine.hitTestTopMostPlacedOutline(
      controller.actions,
      canvasPoint,
    );
    if (hit == null) return VectorFillAttempt.notApplicable;

    if (hit.interiorFillColor != null &&
        _rgbSqDistColor(hit.interiorFillColor!, fillColor) <= _vectorSameFillSq) {
      return VectorFillAttempt.unchanged;
    }

    controller.applyShapeInteriorFill(hit, fillColor);
    return VectorFillAttempt.applied;
  }

  static int _rgbSqDistColor(Color a, Color b) {
    final ar = (a.r * 255).round(), ag = (a.g * 255).round(), ab = (a.b * 255).round();
    final br = (b.r * 255).round(), bg = (b.g * 255).round(), bb = (b.b * 255).round();
    final dr = ar - br, dg = ag - bg, db = ab - bb;
    return dr * dr + dg * dg + db * db;
  }

  static const int _vectorSameFillSq = 24 * 24 * 3;
}

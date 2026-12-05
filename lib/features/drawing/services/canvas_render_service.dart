import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../presentation/widgets/drawing_painter.dart';

/// Renders the canvas content to an offscreen [ui.Image] without relying on
/// the widget's current zoom/transform state.
///
/// Used for:
///   • Saving a thumbnail on exit   ([withSvg] = true)
///   • Creating a flood-fill target ([withSvg] = false)
///   • Creating a BFS boundary source ([withSvg] = true)
///
/// Paper under the line art is **white** so saved thumbnails only show the line
/// art and user ink (no cream/wood).
abstract final class CanvasRenderService {
  static Future<ui.Image?> renderOffscreen({
    required GlobalKey canvasKey,
    required List<dynamic> actions,
    required ui.Image? svgRaster,
    ui.Image? svgInkOverlay,
    required bool withSvg,
    /// When [withSvg] is true and there is no line-art image, a flat fill for
    /// the free-canvas BFS / thumbnail base.
    Color? freeBaseColor,
    /// When [withSvg] is false, [freeBaseColor] is set, and this is true: draw an
    /// opaque paper rect before user strokes/fills so free-mode flood-fill targets
    /// match the on-screen [ColoredBox] (shape interiors aren’t transparent in the
    /// bitmap). Save/thumbnail paths leave this false.
    bool fillTargetOpaquePaper = false,
    /// Shapes and strokes as [DrawingPainter.floodFillBarrier] (dark outlines) for BFS.
    bool floodFillBarrier = false,
    /// Rasterize at this scale (use [MediaQuery.devicePixelRatio] for flood-fill so
    /// line-art barriers are several pixels wide; `1.0` keeps legacy 1:1 thumbnails).
    double pixelRatio = 1.0,
  }) async {
    final boundary =
        canvasKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final size = boundary.size;
    final rect = Offset.zero & size;
    final px = pixelRatio <= 0 || pixelRatio.isNaN ? 1.0 : pixelRatio;

    final recorder = ui.PictureRecorder();
    final canvas   = Canvas(recorder);

    canvas.save();
    canvas.scale(px);

    // User-only layers (fills, strokes, saved state) must stay transparent outside
    // painted pixels so the menu paper colour is not part of the drawable bitmap.
    if (withSvg) {
      canvas.drawRect(
        rect,
        Paint()..color = freeBaseColor ?? const Color(0xFFFFFFFF),
      );
    } else if (fillTargetOpaquePaper && freeBaseColor != null) {
      canvas.drawRect(rect, Paint()..color = freeBaseColor);
    } else {
      canvas.drawRect(rect, Paint()..color = Colors.transparent);
    }
    DrawingPainter(
      actions:            List.from(actions),
      svgOverlay:         null,
      floodFillBarrier:   floodFillBarrier,
    ).paint(canvas, size);

    if (withSvg && (svgInkOverlay != null || svgRaster != null)) {
      final overlay = svgInkOverlay ?? svgRaster!;
      final inkOnly = svgInkOverlay != null;
      canvas.saveLayer(rect, Paint()..blendMode = BlendMode.darken);
      if (!inkOnly) {
        canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
      }
      paintImage(
        canvas: canvas,
        rect: rect,
        image: overlay,
        fit: BoxFit.contain,
      );
      canvas.restore();
    }

    canvas.restore();

    return recorder.endRecording().toImage(
      (size.width * px).round(),
      (size.height * px).round(),
    );
  }
}

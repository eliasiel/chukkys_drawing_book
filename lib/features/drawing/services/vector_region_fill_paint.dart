import 'dart:ui';

import 'package:flutter/material.dart' show Canvas, Color, Matrix4, Paint, PaintingStyle, Path, StrokeCap, StrokeJoin;

/// Paints vector bucket-fill regions with uniform outward growth in mask pixels.
///
/// Uses fill + round stroke (not centroid scale) so edges reach under SVG ink.
abstract final class VectorRegionFillPaint {
  /// Centroid scale — legacy; uneven on curves and thin regions.
  static Path expandPathCentroid(Path path, double expandPx) {
    if (expandPx <= 0) return path;
    final bounds = path.getBounds();
    if (bounds.width < 1 || bounds.height < 1) return path;
    final cx = bounds.center.dx;
    final cy = bounds.center.dy;
    final halfW = bounds.width / 2;
    final halfH = bounds.height / 2;
    final sx = (halfW + expandPx) / halfW;
    final sy = (halfH + expandPx) / halfH;
    final m = Matrix4.identity()
      ..translateByDouble(cx, cy, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-cx, -cy, 0, 1);
    return path.transform(m.storage);
  }

  /// Fill plus round stroke and light 8-way nudge — uniform outward growth in mask px.
  static void paintExpandedPath(
    Canvas canvas,
    Path path,
    Color color, {
    required double expandPx,
    bool antiAlias = true,
  }) {
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = antiAlias;
    canvas.drawPath(path, fill);
    if (expandPx <= 0) return;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = expandPx * 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = antiAlias;
    canvas.drawPath(path, stroke);

    const k = 0.70710678118;
    final nudge = expandPx * 0.4;
    for (final o in [
      Offset(nudge, 0),
      Offset(-nudge, 0),
      Offset(0, nudge),
      Offset(0, -nudge),
      Offset(nudge * k, nudge * k),
      Offset(-nudge * k, nudge * k),
      Offset(nudge * k, -nudge * k),
      Offset(-nudge * k, -nudge * k),
    ]) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.drawPath(path, fill);
      canvas.restore();
    }
  }
}

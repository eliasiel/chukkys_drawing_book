import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/constants/rainbow_trail.dart';
import '../../../../core/constants/ui_config.dart';
import '../../domain/fill_action.dart';
import '../../domain/glyph_shape_painting.dart';
import '../../domain/shape_interior_fill_action.dart';
import '../../domain/shape_paths.dart';
import '../../domain/stroke.dart' show SimpleShape, Stroke;
/// [CustomPainter] that renders all drawing actions in order, then composites
/// the SVG outline on top using [BlendMode.darken] so it is always visible.
/// [ShapeInteriorFillAction] entries are skipped (undo metadata only).
class DrawingPainter extends CustomPainter {
  final List<dynamic> actions; // List<Stroke | FillAction>
  final ui.Image? svgOverlay;

  /// When true, [svgOverlay] is black ink on transparent (no white paper / darken pass).
  final bool svgOverlayInkOnly;

  /// Bucket fill: clip grows from [verticalRevealOrigin].dy up and down until full.
  final FillAction? verticalRevealFill;
  final double verticalRevealProgress;
  final Offset verticalRevealOrigin;

  final bool floodFillBarrier;

  const DrawingPainter({
    required this.actions,
    this.svgOverlay,
    this.svgOverlayInkOnly = false,
    this.verticalRevealFill,
    this.verticalRevealProgress = 1.0,
    this.verticalRevealOrigin = Offset.zero,
    this.floodFillBarrier = false,
  });

  void _paintFillAction(Canvas canvas, Rect rect, FillAction action) {
    // [FillAction.isGlow] was used for a neon bloom; blur made colour leak outside
    // flood-filled regions. Always paint the crisp snapshot only.
    paintImage(canvas: canvas, rect: rect, image: action.snapshot, fit: BoxFit.contain);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!(size.width.isFinite && size.height.isFinite) ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.clipRect(rect);

    for (final action in actions) {
      if (action is ShapeInteriorFillAction) {
        continue;
      }
      if (action is FillAction) {
        final reveal = verticalRevealFill != null &&
            identical(action, verticalRevealFill) &&
            verticalRevealProgress < 0.999;
        if (reveal) {
          final tapY =
              verticalRevealOrigin.dy.clamp(0.0, size.height).toDouble();
          final expandMax = math.max(tapY, size.height - tapY);
          final expand = expandMax * verticalRevealProgress;
          canvas.save();
          canvas.clipRect(
            ui.Rect.fromLTWH(0, tapY - expand, size.width, 2 * expand)
                .intersect(rect),
          );
          _paintFillAction(canvas, rect, action);
          canvas.restore();
        } else {
          _paintFillAction(canvas, rect, action);
        }
      } else if (action is Stroke) {
        if (action.isStampStroke && action.stampImage != null) {
          _paintStampStroke(canvas, size, action);
        } else if (action.simpleShape != null) {
          _paintSimpleShape(canvas, action);
        } else if (action.isSprayTrail) {
          _paintSprayStroke(canvas, action);
        } else if (action.isRainbowTrail) {
          _drawRainbowTrailStroke(canvas, action);
        } else {
          _paintStroke(canvas, size, action);
        }
      }
    }

    // SVG outline on top of strokes/fills.
    // Live canvas ([svgOverlayInkOnly]): darken only — no white saveLayer, so user
    // ink stays visible under paper-white SVG pixels (srcOver / white+darken hid it).
    // Thumbnails ([svgOverlayInkOnly] false): white base + darken for crisp export.
    if (svgOverlay != null) {
      if (svgOverlayInkOnly) {
        canvas.saveLayer(rect, Paint()..blendMode = BlendMode.darken);
        paintImage(
          canvas: canvas,
          rect: rect,
          image: svgOverlay!,
          fit: BoxFit.contain,
        );
        canvas.restore();
      } else {
        canvas.saveLayer(rect, Paint()..blendMode = BlendMode.darken);
        canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
        paintImage(
          canvas: canvas,
          rect: rect,
          image: svgOverlay!,
          fit: BoxFit.contain,
        );
        canvas.restore();
      }
    }
  }

  void _paintStroke(Canvas canvas, Size size, Stroke stroke) {
    _drawStroke(canvas, stroke);
  }

  /// Scattered circles along the gesture polyline ([Tool.spray]).
  void _paintSprayStroke(Canvas canvas, Stroke stroke) {
    final pts = stroke.points;
    if (pts.isEmpty) return;

    var seed = stroke.color.hashCode ^ stroke.points.length ^ 0x3d6f6e;
    final p0 = pts.first;
    seed ^= p0.dx.round() ^ (p0.dy.round() << 15);
    final rnd = math.Random(seed & 0x7fffffff);

    final w = stroke.width.clamp(2.0, 96.0);
    final baseR = w * 0.32;

    void splat(Offset c, double r, double opacityMul) {
      if (floodFillBarrier) {
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = const Color(0xFF000000)
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        return;
      }
      final base = stroke.color;
      final o = (base.a * opacityMul).clamp(0.05, 1.0);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = base.withValues(alpha: o)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }

    if (pts.length == 1) {
      final n = 6 + rnd.nextInt(8);
      for (var k = 0; k < n; k++) {
        final ox = (rnd.nextDouble() - 0.5) * w * 1.1;
        final oy = (rnd.nextDouble() - 0.5) * w * 1.1;
        final r = baseR * (0.25 + rnd.nextDouble() * 0.85);
        splat(Offset(p0.dx + ox, p0.dy + oy), r, 0.35 + rnd.nextDouble() * 0.55);
      }
      return;
    }

    const stepPx = 3.5;
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1];
      final b = pts[i];
      final seg = b - a;
      final len = seg.distance;
      if (len < 1e-6) continue;
      final dirX = seg.dx / len;
      final dirY = seg.dy / len;
      final normX = -dirY;
      final normY = dirX;
      final steps = math.max(1, (len / stepPx).ceil());
      for (var s = 0; s < steps; s++) {
        final u = (s + 0.5) / steps;
        final cx = a.dx + seg.dx * u;
        final cy = a.dy + seg.dy * u;
        final splats = 2 + rnd.nextInt(4);
        for (var t = 0; t < splats; t++) {
          final jx = (rnd.nextDouble() - 0.5) * w * 1.15 +
              normX * (rnd.nextDouble() - 0.5) * w * 0.45;
          final jy = (rnd.nextDouble() - 0.5) * w * 1.15 +
              normY * (rnd.nextDouble() - 0.5) * w * 0.45;
          final r = baseR * (0.22 + rnd.nextDouble() * 0.75);
          splat(Offset(cx + jx, cy + jy), r, 0.32 + rnd.nextDouble() * 0.58);
        }
      }
    }
  }

  /// Hue sweep along arc length; anti-aliased round stroke with dense hue stops.
  void _drawRainbowTrailStroke(Canvas canvas, Stroke stroke) {
    if (stroke.isEraser) {
      _drawStroke(canvas, stroke);
      return;
    }
    if (floodFillBarrier) {
      final points = stroke.points;
      if (points.isEmpty) return;
      final w = stroke.width;
      const ink = Color(0xFF000000);
      final paint = Paint()
        ..color = ink
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;
      if (points.length == 1) {
        canvas.drawCircle(points.first, w / 2, Paint()..color = ink);
        return;
      }
      for (var i = 0; i < points.length - 1; i++) {
        canvas.drawLine(points[i], points[i + 1], paint);
      }
      return;
    }

    final points = stroke.points;
    if (points.isEmpty) return;
    final baseW = stroke.width;
    if (points.length == 1) {
      _drawRainbowTrailDot(canvas, points.first, baseW, 0.0);
      return;
    }

    final stopCount =
        RainbowTrailConfig.gradientStopsPerSegment.clamp(4, 64);
    var distRun = 0.0;

    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final segLen = (p1 - p0).distance;
      if (segLen < 1e-6) continue;

      final segW = _rainbowSegmentStrokeWidth(baseW, segLen);
      final colors = List<Color>.generate(stopCount, (k) {
        final u = stopCount <= 1 ? 0.0 : k / (stopCount - 1);
        return RainbowTrailPaint.colorAtDistanceRange(
          distRun,
          distRun + segLen,
          u,
        );
      });
      final stops = List<double>.generate(
        stopCount,
        (k) => stopCount <= 1 ? 0.0 : k / (stopCount - 1),
      );

      if (RainbowTrailConfig.softEdgeGlowEnabled) {
        final g = RainbowTrailConfig.softGlowOpacity;
        final glowColors = [
          for (final c in colors)
            c.withValues(alpha: (c.a * g).clamp(0.0, 1.0)),
        ];
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = segW * RainbowTrailConfig.softGlowWidthMul
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true
          ..shader = ui.Gradient.linear(p0, p1, glowColors, stops);
        canvas.drawLine(p0, p1, glowPaint);
      }

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = segW
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true
        ..shader = ui.Gradient.linear(p0, p1, colors, stops);
      canvas.drawLine(p0, p1, paint);

      distRun += segLen;
    }
  }

  double _rainbowSegmentStrokeWidth(double baseWidth, double segmentLengthPx) {
    final s = RainbowTrailConfig.velocityWidthStrength;
    if (s <= 0) return baseWidth;
    final ref = RainbowTrailConfig.velocityReferenceSegmentPx;
    final t = (segmentLengthPx / (segmentLengthPx + ref)).clamp(0.0, 1.0);
    final minM = RainbowTrailConfig.velocityWidthMinMul;
    final maxM = RainbowTrailConfig.velocityWidthMaxMul;
    final blended = maxM + (minM - maxM) * t;
    final mul = 1.0 + (blended - 1.0) * s;
    return baseWidth * mul;
  }

  void _drawRainbowTrailDot(
    Canvas canvas,
    Offset center,
    double baseWidth,
    double distAlongPath,
  ) {
    final r = baseWidth / 2;
    final col = RainbowTrailPaint.colorAtPathDistance(distAlongPath);
    if (RainbowTrailConfig.softEdgeGlowEnabled) {
      canvas.drawCircle(
        center,
        r * RainbowTrailConfig.softGlowWidthMul * 0.5,
        Paint()
          ..color = col.withValues(
            alpha: (col.a * RainbowTrailConfig.softGlowOpacity).clamp(0.0, 1.0),
          )
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            col,
            col.withValues(alpha: (col.a * 0.72).clamp(0.0, 1.0)),
          ],
          stops: const [0.58, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: r))
        ..isAntiAlias = true,
    );
  }

  void _paintSimpleShape(Canvas canvas, Stroke stroke) {
    final kind = stroke.simpleShape;
    if (kind == null) return;

    // Drag-placed outline (hollow) — vector interior, then stroke on top.
    if (stroke.shapeRect != null) {
      final sr = stroke.shapeRect!;
      if (kind == SimpleShape.glyph) {
        final g = stroke.shapeGlyph;
        if (g == null || g.isEmpty) return;
        if (floodFillBarrier) {
          GlyphShapePainting.paintSolid(canvas, sr, g, const Color(0xFF000000));
          return;
        }
        GlyphShapePainting.paintFill(canvas, sr, g, stroke.color);
        if (stroke.interiorFillColor != null &&
            stroke.interiorFillColor!.a > 0.02) {
          GlyphShapePainting.paintFill(canvas, sr, g, stroke.interiorFillColor!);
        }
        return;
      }
      if (!floodFillBarrier &&
          stroke.interiorFillColor != null &&
          stroke.interiorFillColor!.a > 0.02) {
        canvas.drawPath(
          ShapePaths.pathInRect(kind, sr),
          Paint()
            ..color = stroke.interiorFillColor!
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      }
      _paintShapeOutline(
        canvas,
        stroke,
        kind,
        sr,
        floodFillBarrier: floodFillBarrier,
      );
      return;
    }

    // Legacy: single-tap filled disk / rounded square
    if (stroke.points.isEmpty) return;
    final center = stroke.points.first;
    final r = stroke.width / 2;
    if (floodFillBarrier) {
      const ink = Color(0xFF000000);
      final fill = Paint()
        ..color = ink
        ..style = PaintingStyle.fill;
      final pr = Rect.fromCenter(center: center, width: r * 2, height: r * 2);
      switch (kind) {
        case SimpleShape.circle:
          canvas.drawCircle(center, r, fill);
          break;
        case SimpleShape.square:
          canvas.drawRRect(
            RRect.fromRectAndRadius(pr, Radius.circular(r * 0.2)),
            fill,
          );
          break;
        case SimpleShape.triangle:
        case SimpleShape.diamond:
        case SimpleShape.hexagon:
        case SimpleShape.star:
        case SimpleShape.heart:
        case SimpleShape.pentagon:
        case SimpleShape.oval:
        case SimpleShape.arrow:
        case SimpleShape.plus:
        case SimpleShape.moon:
        case SimpleShape.cloud:
        case SimpleShape.sun:
        case SimpleShape.house:
        case SimpleShape.tree:
        case SimpleShape.flower:
        case SimpleShape.car:
        case SimpleShape.boat:
        case SimpleShape.airplane:
        case SimpleShape.mountain:
        case SimpleShape.river:
        case SimpleShape.leaf:
        case SimpleShape.rock:
          canvas.drawPath(ShapePaths.pathInRect(kind, pr), fill);
          break;
        case SimpleShape.glyph:
          break;
      }
      return;
    }
    final fill = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.fill;
    final pr = Rect.fromCenter(center: center, width: r * 2, height: r * 2);
    switch (kind) {
      case SimpleShape.circle:
        canvas.drawCircle(center, r, fill);
        break;
      case SimpleShape.square:
        final rrect = RRect.fromRectAndRadius(
          pr,
          Radius.circular(r * 0.2),
        );
        canvas.drawRRect(rrect, fill);
        break;
      case SimpleShape.triangle:
      case SimpleShape.diamond:
      case SimpleShape.hexagon:
      case SimpleShape.star:
      case SimpleShape.heart:
      case SimpleShape.pentagon:
      case SimpleShape.oval:
      case SimpleShape.arrow:
      case SimpleShape.plus:
      case SimpleShape.moon:
      case SimpleShape.cloud:
      case SimpleShape.sun:
      case SimpleShape.house:
      case SimpleShape.tree:
      case SimpleShape.flower:
      case SimpleShape.car:
      case SimpleShape.boat:
      case SimpleShape.airplane:
      case SimpleShape.mountain:
      case SimpleShape.river:
      case SimpleShape.leaf:
      case SimpleShape.rock:
        canvas.drawPath(ShapePaths.pathInRect(kind, pr), fill);
        break;
      case SimpleShape.glyph:
        break;
    }
  }

  void _paintShapeOutline(
    Canvas canvas,
    Stroke stroke,
    SimpleShape kind,
    Rect r,
    {required bool floodFillBarrier,
  }) {
    final w = (stroke.width).clamp(2.0, 20.0);
    final c = floodFillBarrier ? const Color(0xFF000000) : stroke.color;
    final paint = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(ShapePaths.pathInRect(kind, r), paint);
  }

  void _paintStampStroke(Canvas canvas, Size viewSize, Stroke stroke) {
    final img = stroke.stampImage;
    if (img == null || stroke.points.isEmpty) return;

    // Clamp bogus layout dimensions so sticker bounds stay sane (avoids “corner
    // zoom” when [viewSize] is wrongly enormous).
    final safe = Size(
      viewSize.width.clamp(1.0, 4096.0),
      viewSize.height.clamp(1.0, 4096.0),
    );

    for (final pt in stroke.points) {
      final sz = UIConfig.stickerPaintSize(safe, img);
      if (sz.width <= 0 || sz.height <= 0) continue;

      final dest = Rect.fromCenter(
        center: pt,
        width:  sz.width,
        height: sz.height,
      );
      paintImage(
        canvas: canvas,
        rect: dest,
        image: img,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
    }
  }

  void _drawStroke(Canvas canvas, Stroke stroke) {
    // Bitmap used only for flood-fill boundaries: all ink reads as dark barriers so
    // light-coloured strokes still block BFS + fringe expansion (no bleed past ink).
    if (floodFillBarrier && !stroke.isEraser) {
      _paintBarrierStrokeOutline(canvas, stroke);
      return;
    }

    // Eraser [Stroke]s store the actual target colour (white for themed, black/white
    // for free canvas) in [stroke.color].
    final color   = stroke.color;
    // Only the glow tool gets the blurred halo. Neon palette colours are drawn solid
    // so fills/strokes stay inside line art (random colour mode can roll neon hues).
    final useGlow = stroke.isGlow;

    if (stroke.points.length < 2) {
      _paintDot(canvas, stroke, color, useGlow);
      return;
    }

    final path = _buildPath(stroke.points);

    if (useGlow) {
      final sigma = stroke.isGlow ? stroke.width * 1.1 : stroke.width * 0.7;
      final extra = stroke.isGlow ? stroke.width * 0.8 : stroke.width * 0.5;
      canvas.drawPath(
        path,
        Paint()
          ..color       = color.withValues(alpha: stroke.isGlow ? 0.65 : 0.55)
          ..strokeWidth = stroke.width + extra
          ..strokeCap   = StrokeCap.round
          ..strokeJoin  = StrokeJoin.round
          ..style       = PaintingStyle.stroke
          ..maskFilter  = MaskFilter.blur(BlurStyle.normal, sigma),
      );
    }

    final paint = Paint()
      ..color       = color
      ..strokeWidth = stroke.width
      ..strokeCap   = StrokeCap.round
      ..strokeJoin  = StrokeJoin.round
      ..style       = PaintingStyle.stroke;
    _applyPatternShader(paint, stroke);
    canvas.drawPath(path, paint);
  }

  /// Solid black stroke geometry for [floodFillBarrier] offscreen renders only.
  void _paintBarrierStrokeOutline(Canvas canvas, Stroke stroke) {
    const ink = Color(0xFF000000);
    if (stroke.points.length < 2) {
      canvas.drawCircle(
        stroke.points.first,
        stroke.width / 2,
        Paint()..color = ink..style = PaintingStyle.fill,
      );
      return;
    }
    final path = _buildPath(stroke.points);
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );
  }

  void _paintDot(Canvas canvas, Stroke stroke, Color color, bool useGlow) {
    if (useGlow) {
      final sigma = stroke.isGlow ? stroke.width * 1.1 : stroke.width * 0.7;
      final extra = stroke.isGlow ? stroke.width * 0.4 : stroke.width * 0.25;
      canvas.drawCircle(
        stroke.points.first,
        stroke.width / 2 + extra,
        Paint()
          ..color      = color.withValues(alpha: stroke.isGlow ? 0.7 : 0.6)
          ..style      = PaintingStyle.fill
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma),
      );
    }
    final dotPaint = Paint()..color = color..style = PaintingStyle.fill;
    _applyPatternShader(dotPaint, stroke);
    canvas.drawCircle(stroke.points.first, stroke.width / 2, dotPaint);
  }

  /// Applies either an [ImageShader] (tiling pattern PNG) or the legacy
  /// rainbow [Gradient] shader to [paint], whichever is available.
  void _applyPatternShader(Paint paint, Stroke stroke) {
    if (stroke.patternImage != null) {
      final tileSize = math.min(
        UIConfig.patternStrokeTileMax,
        math.max(
          UIConfig.patternStrokeTileSize,
          stroke.width * UIConfig.patternStrokeTileMinWidthMul,
        ),
      );
      final img = stroke.patternImage!;
      final sx = tileSize / img.width;
      final sy = tileSize / img.height;
      // ignore: deprecated_member_use
      final matrix = (Matrix4.identity()..scale(sx, sy)).storage;
      paint.shader = ui.ImageShader(
        img,
        TileMode.repeated,
        TileMode.repeated,
        matrix,
      );
    } else if (stroke.pattern != null) {
      paint.shader = stroke.pattern!.createShader(
        const Rect.fromLTWH(0, 0, 30, 30),
      );
    }
  }

  Path _buildPath(List<Offset> points) {
    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (int i = 1; i < points.length; i++) {
      final p0 = points[i - 1], p1 = points[i];
      path.quadraticBezierTo(
        p0.dx, p0.dy,
        (p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2,
      );
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  @override
  bool shouldRepaint(covariant DrawingPainter old) => true;
}

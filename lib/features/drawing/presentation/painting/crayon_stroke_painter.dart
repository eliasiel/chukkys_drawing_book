import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../domain/crayon_preset.dart';
import '../../domain/stroke.dart';

/// Procedural crayon: jittered samples, speed-based width, grain, optional tiled multiply.
abstract final class CrayonStrokePainter {
  /// Scratch buffers — paint is synchronous; avoids per-frame list growth after warmup.
  static final List<Offset> _samplePos = <Offset>[];
  static final List<double> _sampleWidth = <double>[];
  static final List<double> _sampleAlpha = <double>[];

  static int _seedFor(Stroke stroke) {
    var s = stroke.color.hashCode ^ stroke.points.length ^ 0x9e3779b9;
    if (stroke.points.isNotEmpty) {
      final p = stroke.points.first;
      s ^= p.dx.round() ^ (p.dy.round() << 15);
    }
    s ^= stroke.crayonPreset?.index ?? 0;
    return s & 0x7fffffff;
  }

  static double _hash01(int seed, int salt) {
    var h = seed ^ (salt * 0x9e3779b9);
    h ^= h >> 16;
    h = h * 0x27d4eb2d;
    h ^= h >> 15;
    return (h & 0xffff) / 65535.0;
  }

  static double _widthFromSegmentLen(double segLen, double baseW, CrayonStyleParams p) {
    final t = segLen / (segLen + p.refSegmentPx);
    final mul = p.widthThickMul + (p.widthThinMul - p.widthThickMul) * t;
    return baseW * mul;
  }

  static Offset _rotate(Offset v, double rad) {
    final c = math.cos(rad);
    final s = math.sin(rad);
    return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
  }

  /// Paints a crayon polyline (≥2 points). Caller guarantees `!stroke.isEraser`.
  static void paintStroke(
    Canvas canvas,
    Stroke stroke, {
    ui.Image? noiseTile,
  }) {
    final pts = stroke.points;
    if (pts.length < 2) return;

    final seed = _seedFor(stroke);
    final rnd = math.Random(seed);
    final baseColor = stroke.color;
    final baseA = baseColor.a;
    if (baseA <= 0.01) return;

    final baseW = stroke.width.clamp(2.0, 96.0);
    final preset = stroke.crayonPreset ?? CrayonPreset.soft;
    final p = CrayonStyleParams.forPreset(preset);

    _samplePos.clear();
    _sampleWidth.clear();
    _sampleAlpha.clear();

    var distAlong = 0.0;
    var sampleIndex = 0;

    for (var seg = 0; seg < pts.length - 1; seg++) {
      if (_hash01(seed, seg * 7919 + 13) < p.segmentSkipChance) {
        distAlong += (pts[seg + 1] - pts[seg]).distance;
        continue;
      }

      final a = pts[seg];
      final b = pts[seg + 1];
      final delta = b - a;
      final segLen = delta.distance;
      if (segLen < 1e-5) continue;

      final dir = Offset(delta.dx / segLen, delta.dy / segLen);
      final segW = _widthFromSegmentLen(segLen, baseW, p);

      final step = math.max(1.2, p.sampleStepPx * (0.92 + 0.08 * _hash01(seed, seg + 400)));
      final nSteps = math.max(1, (segLen / step).ceil());

      for (var s = 0; s < nSteps; s++) {
        if (_hash01(seed, sampleIndex * 17 + 3) < p.gapSkipChance) {
          sampleIndex++;
          continue;
        }

        final u = (s + 0.45 + 0.1 * (rnd.nextDouble() - 0.5)) / nSteps;
        final tAlong = u.clamp(0.0, 1.0);
        final pos = Offset(
          a.dx + delta.dx * tAlong,
          a.dy + delta.dy * tAlong,
        );

        final angleNoise =
            p.angleJitterMaxRad * (_hash01(seed, sampleIndex + 9000) - 0.5) * 2.0;
        final dirJ = _rotate(dir, angleNoise);
        final perp = Offset(-dirJ.dy, dirJ.dx);
        final jitter = (p.jitterNormMul * segW) *
            (_hash01(seed, sampleIndex * 31 + 7) - 0.5) *
            2.0;
        final posJ = pos + perp * jitter;

        final wobble =
            0.88 + 0.24 * math.sin(distAlong * 0.045 + seed * 0.001 + sampleIndex * 0.31);
        final w = segW * wobble;

        final opacityWave =
            0.62 + 0.38 * math.sin(distAlong * 0.031 + sampleIndex * 0.47);
        final alpha =
            baseA *
            (p.bodyAlphaMin + (p.bodyAlphaMax - p.bodyAlphaMin) * opacityWave) *
            (0.82 + 0.18 * _hash01(seed, sampleIndex + 12000));

        _samplePos.add(posJ);
        _sampleWidth.add(w);
        _sampleAlpha.add(alpha.clamp(0.02, 1.0));

        distAlong += segLen / nSteps;
        sampleIndex++;
      }
    }

    if (_samplePos.isEmpty) return;

    double minX = _samplePos.first.dx;
    double minY = _samplePos.first.dy;
    double maxX = minX;
    double maxY = minY;
    var maxR = 0.0;
    for (var i = 0; i < _samplePos.length; i++) {
      final o = _samplePos[i];
      final r = _sampleWidth[i] * 0.55;
      minX = math.min(minX, o.dx - r);
      minY = math.min(minY, o.dy - r);
      maxX = math.max(maxX, o.dx + r);
      maxY = math.max(maxY, o.dy + r);
      maxR = math.max(maxR, r);
    }
    final pad = maxR + 6;
    final layerBounds = Rect.fromLTRB(minX - pad, minY - pad, maxX + pad, maxY + pad);

    canvas.saveLayer(layerBounds, Paint());

    final bodyPaint = Paint()..isAntiAlias = true;
    for (var i = 0; i < _samplePos.length; i++) {
      final c = _samplePos[i];
      final w = _sampleWidth[i];
      final al = _sampleAlpha[i];
      bodyPaint.color = baseColor.withValues(alpha: (al * 0.92).clamp(0.03, 1.0));
      canvas.drawCircle(c, w * 0.48, bodyPaint);
    }

    for (var pass = 0; pass < p.grainPasses; pass++) {
      for (var seg = 0; seg < pts.length - 1; seg++) {
        final a = pts[seg];
        final b = pts[seg + 1];
        final d = b - a;
        final len = d.distance;
        if (len < 1e-5) continue;
        final dir = Offset(d.dx / len, d.dy / len);
        final perp = Offset(-dir.dy, dir.dx);
        final gStep = p.grainStepPx * (1.0 + 0.15 * pass);
        final steps = math.max(1, (len / gStep).ceil());
        for (var s = 0; s < steps; s++) {
          final u = (s + 0.5) / steps;
          final cx = a.dx + d.dx * u;
          final cy = a.dy + d.dy * u;
          final segW = _widthFromSegmentLen(len, baseW, p);
          final grain =
              (rnd.nextDouble() - 0.5) * segW * 0.42 + perp.dx * (rnd.nextDouble() - 0.5) * segW * 0.11;
          final gy = perp.dy * grain + (rnd.nextDouble() - 0.5) * segW * 0.08;
          final gx = perp.dx * grain + (rnd.nextDouble() - 0.5) * segW * 0.08;
          final rad =
              segW *
              (p.grainRadiusMulMin +
                  rnd.nextDouble() * (p.grainRadiusMulMax - p.grainRadiusMulMin));
          final ga =
              baseA *
              (0.06 + rnd.nextDouble() * 0.11) *
              (1.0 - pass * 0.18);
          canvas.drawCircle(
            Offset(cx + gx, cy + gy),
            rad,
            Paint()
              ..color = baseColor.withValues(alpha: ga.clamp(0.02, 1.0))
              ..isAntiAlias = false,
          );
        }
      }
    }

    final texPaint = Paint()
      ..isAntiAlias = false
      ..blendMode = BlendMode.softLight;
    for (var i = 0; i < _samplePos.length; i++) {
      if (_hash01(seed, i * 41 + 991) > p.textureDotChance) continue;
      final c = _samplePos[i];
      final w = _sampleWidth[i];
      final grey = 110 + (45 * _hash01(seed, i + 5000)).round();
      texPaint.color = Color.fromARGB(
        (p.textureOverlayAlpha * 255 * baseA).round().clamp(8, 220),
        grey,
        grey - 8,
        grey - 18,
      );
      canvas.drawCircle(c, w * 0.22, texPaint);
    }

    if (noiseTile != null && p.multiplyPassAlpha > 0.02) {
      final mulPaint = Paint()
        ..isAntiAlias = true
        ..blendMode = BlendMode.multiply
        ..color = Color.fromRGBO(255, 255, 255, p.multiplyPassAlpha * baseA);

      for (var i = 0; i < _samplePos.length; i += 2) {
        final c = _samplePos[i];
        final w = _sampleWidth[i];
        final r = (w * 0.55).clamp(2.0, 14.0);
        final s = r / 32.0;
        final m = Matrix4.identity()
          ..setEntry(0, 0, s)
          ..setEntry(1, 1, s)
          ..setEntry(3, 0, c.dx)
          ..setEntry(3, 1, c.dy);
        mulPaint.shader = ui.ImageShader(
          noiseTile,
          TileMode.repeated,
          TileMode.repeated,
          m.storage,
        );
        canvas.drawCircle(c, r, mulPaint);
      }
    }

    canvas.restore();
  }

  /// Single tap / dot crayon cluster.
  static void paintDot(Canvas canvas, Stroke stroke) {
    final seed = _seedFor(stroke);
    final rnd = math.Random(seed ^ 0xdeadbeef);
    final c = stroke.color;
    final baseA = c.a;
    if (baseA <= 0.01) return;

    final w = stroke.width.clamp(2.0, 96.0);
    final center = stroke.points.first;
    final preset = stroke.crayonPreset ?? CrayonPreset.soft;
    final p = CrayonStyleParams.forPreset(preset);

    final n = 13 + rnd.nextInt(11);
    for (var i = 0; i < n; i++) {
      final ox = (rnd.nextDouble() - 0.5) * w * 1.05;
      final oy = (rnd.nextDouble() - 0.5) * w * 1.05;
      final r = w * (0.09 + rnd.nextDouble() * 0.18);
      final alpha = ((0.28 + rnd.nextDouble() * 0.38) * baseA).clamp(0.05, 1.0);
      canvas.drawCircle(
        Offset(center.dx + ox, center.dy + oy),
        r,
        Paint()
          ..color = c.withValues(alpha: alpha)
          ..isAntiAlias = true,
      );
    }
    canvas.drawCircle(
      center,
      w * 0.34,
      Paint()
        ..color = c.withValues(alpha: (0.48 * baseA * p.bodyAlphaMax).clamp(0.0, 1.0))
        ..isAntiAlias = true,
    );
  }
}

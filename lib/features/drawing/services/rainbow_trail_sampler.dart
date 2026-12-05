import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/rainbow_trail.dart';

/// Smooths raw pointer samples and inserts evenly spaced points along segments so
/// the rainbow brush stays continuous when the finger moves quickly.
final class RainbowTrailSampler {
  Offset? _ema;

  void reset() {
    _ema = null;
  }

  /// Returns canvas-space points to append to [points] when chasing [raw].
  List<Offset> extend(List<Offset> points, Offset raw) {
    final alpha = RainbowTrailConfig.inputSmoothingAlpha;
    _ema = _ema == null ? raw : Offset.lerp(_ema!, raw, alpha);
    final target = _ema!;
    final step = RainbowTrailConfig.interpolationStepPx;

    if (points.isEmpty) {
      return [target];
    }

    final last = points.last;
    final dx = target.dx - last.dx;
    final dy = target.dy - last.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 0.001) {
      return const [];
    }

    final ux = dx / dist;
    final uy = dy / dist;

    final out = <Offset>[];
    if (dist < step) {
      if (dist > 0.18) {
        out.add(target);
      }
      return out;
    }

    var acc = step;
    while (acc <= dist - 1e-6) {
      out.add(Offset(last.dx + ux * acc, last.dy + uy * acc));
      acc += step;
    }

    final tail = out.isEmpty ? last : out.last;
    if ((target - tail).distance > 0.2) {
      out.add(target);
    }
    return out;
  }
}

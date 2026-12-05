import 'package:flutter/material.dart';

/// Tunable rainbow-brush behaviour (live sampling + stroke rendering).
abstract final class RainbowTrailConfig {
  /// Hue repeats every this many pixels along the path (lower = faster sweep).
  static const double cycleLengthPx = 140.0;

  /// Maximum spacing between recorded polyline samples along a chord (logical px).
  /// Lower = denser stroke, smoother curves, more points (cost).
  static const double interpolationStepPx = 3.0;

  /// Exponential smoothing for raw input (0–1). Higher = less lag, lower = smoother.
  static const double inputSmoothingAlpha = 0.42;

  /// Multi-stop linear gradients per segment to reduce hue banding (4–64).
  static const int gradientStopsPerSegment = 18;

  /// Extra semi-transparent underlay stroke for softness between overlaps.
  static const bool softEdgeGlowEnabled = true;

  static const double softGlowWidthMul = 1.42;
  static const double softGlowOpacity = 0.28;

  /// Optional velocity proxy: segment length vs reference adjusts stroke width.
  /// Set to 0 to disable (perfectly constant thickness).
  static const double velocityWidthStrength = 0.34;

  /// Segment length (px) treated as “fast” for width taper.
  static const double velocityReferenceSegmentPx = 22.0;

  /// Minimum width multiplier when velocity taper applies (fast strokes).
  static const double velocityWidthMinMul = 0.88;

  /// Maximum width multiplier for very short segments (slow / jitter).
  static const double velocityWidthMaxMul = 1.04;
}

/// Rainbow stroke colours: fixed spectrum stops, repeated along **arc length** via
/// [RainbowTrailConfig.cycleLengthPx]. Transitions use HSV interpolation between consecutive stops.
abstract final class RainbowTrailPaint {
  /// Red → orange → yellow → green → light blue → purple (one full cycle per [cycleLengthPx]).
  static const List<Color> spectrumStops = <Color>[
    Color(0xFFF60000), // red
    Color(0xFFFF8C00), // orange
    Color(0xFFFFEE00), // yellow
    Color(0xFF4DE94C), // green
    Color(0xFF3783FF), // light blue
    Color(0xFF4815AA), // purple
  ];

  /// Maps accumulated path distance (px) → colour (cycles via [RainbowTrailConfig.cycleLengthPx]).
  static Color colorAtPathDistance(double distPx) {
    final cycles = distPx / RainbowTrailConfig.cycleLengthPx;
    var phase = cycles - cycles.floorToDouble();
    if (phase < 0) phase += 1.0;
    return _colorAtCyclePhase(phase);
  }

  /// Colour at fraction `t` along [`distStart`,`distEnd`] by arc length.
  static Color colorAtDistanceRange(double distStart, double distEnd, double t) {
    final u = t.clamp(0.0, 1.0);
    return colorAtPathDistance(distStart + (distEnd - distStart) * u);
  }

  /// `phase` in \[0,1): sweeps red→…→violet within one cycle.
  static Color _colorAtCyclePhase(double phase) {
    final stops = spectrumStops;
    final n = stops.length;
    if (n == 0) return const Color(0xFFFF0000);
    if (n == 1) return stops.first;
    final u = phase.clamp(0.0, 1.0 - 1e-10) * (n - 1);
    final i = u.floor().clamp(0, n - 2);
    final f = u - i;
    final a = HSVColor.fromColor(stops[i]);
    final b = HSVColor.fromColor(stops[i + 1]);
    return HSVColor.lerp(a, b, f)!.toColor();
  }
}

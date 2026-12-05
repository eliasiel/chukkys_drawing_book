import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

abstract final class ColorUtils {
  /// \((R_1-R_2)^2+(G_1-G_2)^2+(B_1-B_2)^2\) — no sqrt (flood-fill tolerance).
  static int rgbSquaredDistance(
    int r1,
    int g1,
    int b1,
    int r2,
    int g2,
    int b2,
  ) {
    final dr = r1 - r2, dg = g1 - g2, db = b1 - b2;
    return dr * dr + dg * dg + db * db;
  }

  /// Returns true when the color is light enough to need a dark icon/check on top.
  static bool isLight(Color c) =>
      ((c.r * 255) * 0.299 + (c.g * 255) * 0.587 + (c.b * 255) * 0.114) > 160;

  /// Interpolates a rainbow color for [t] in [0.0, 1.0].
  static Color rainbowAt(double t) {
    const stops = AppColors.rainbow;
    final scaled = (t * (stops.length - 1)).clamp(0.0, stops.length - 1.0);
    final i = scaled.floor().clamp(0, stops.length - 2);
    final frac = scaled - i;
    final a = stops[i], b = stops[i + 1];
    final ar = a.r * 255, ag = a.g * 255, ab = a.b * 255;
    final br = b.r * 255, bg = b.g * 255, bb = b.b * 255;
    return Color.fromARGB(
      255,
      (ar + (br - ar) * frac).round(),
      (ag + (bg - ag) * frac).round(),
      (ab + (bb - ab) * frac).round(),
    );
  }
}

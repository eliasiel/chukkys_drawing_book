import 'package:flutter/material.dart';

/// Label on white paper, white on black, else a darker tone of the paper hue.
Color labelColorForPaper(Color paper) {
  if (paper == const Color(0xFFFFFFFF)) {
    return const Color(0xFF37474F);
  }
  if (paper.computeLuminance() < 0.08) {
    return Colors.white;
  }
  final hsl = HSLColor.fromColor(paper);
  return hsl
      .withLightness((hsl.lightness * 0.42).clamp(0.14, 0.48))
      .withSaturation((hsl.saturation * 1.15).clamp(0.35, 1.0))
      .toColor();
}

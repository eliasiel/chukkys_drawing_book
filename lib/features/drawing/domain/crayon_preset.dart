/// Visual profile for [Tool.crayon] strokes (soft wax vs hard vs waxy buildup).
enum CrayonPreset {
  soft,
  hard,
  waxy,
}

/// Tunables derived from [CrayonPreset]; kept POD-style for the renderer.
final class CrayonStyleParams {
  const CrayonStyleParams({
    required this.refSegmentPx,
    required this.widthThickMul,
    required this.widthThinMul,
    required this.jitterNormMul,
    required this.angleJitterMaxRad,
    required this.sampleStepPx,
    required this.gapSkipChance,
    required this.segmentSkipChance,
    required this.grainStepPx,
    required this.grainRadiusMulMin,
    required this.grainRadiusMulMax,
    required this.grainPasses,
    required this.bodyAlphaMin,
    required this.bodyAlphaMax,
    required this.textureDotChance,
    required this.textureOverlayAlpha,
    required this.multiplyPassAlpha,
  });

  /// Segment length (px) at which speed proxy is ~halfway between thick/thin.
  final double refSegmentPx;

  /// Width multiplier when the stroke is slow (short segments).
  final double widthThickMul;

  /// Width multiplier when the stroke is fast (long segments).
  final double widthThinMul;

  /// Lateral jitter amplitude relative to stroke width.
  final double jitterNormMul;

  /// Small rotation of local tangent (radians).
  final double angleJitterMaxRad;

  /// Distance between samples along the path (smaller = denser, costlier).
  final double sampleStepPx;

  /// Skip a sample entirely (patchy gaps).
  final double gapSkipChance;

  /// Skip an entire segment occasionally (longer gaps).
  final double segmentSkipChance;

  /// Grain dab spacing along the path.
  final double grainStepPx;

  final double grainRadiusMulMin;
  final double grainRadiusMulMax;
  final int grainPasses;

  final double bodyAlphaMin;
  final double bodyAlphaMax;

  /// Fraction of samples that get an extra soft-light “paper” dab.
  final double textureDotChance;

  /// Alpha for simulated paper/wax soft-light dabs.
  final double textureOverlayAlpha;

  /// Alpha for tiled multiply shader pass when a noise tile is available.
  final double multiplyPassAlpha;

  static CrayonStyleParams forPreset(CrayonPreset p) {
    switch (p) {
      case CrayonPreset.soft:
        return const CrayonStyleParams(
          refSegmentPx: 14,
          widthThickMul: 1.22,
          widthThinMul: 0.62,
          jitterNormMul: 0.38,
          angleJitterMaxRad: 0.11,
          sampleStepPx: 2.2,
          gapSkipChance: 0.09,
          segmentSkipChance: 0.04,
          grainStepPx: 1.9,
          grainRadiusMulMin: 0.045,
          grainRadiusMulMax: 0.095,
          grainPasses: 2,
          bodyAlphaMin: 0.14,
          bodyAlphaMax: 0.42,
          textureDotChance: 0.55,
          textureOverlayAlpha: 0.22,
          multiplyPassAlpha: 0.38,
        );
      case CrayonPreset.hard:
        return const CrayonStyleParams(
          refSegmentPx: 10,
          widthThickMul: 1.08,
          widthThinMul: 0.78,
          jitterNormMul: 0.22,
          angleJitterMaxRad: 0.06,
          sampleStepPx: 2.6,
          gapSkipChance: 0.05,
          segmentSkipChance: 0.02,
          grainStepPx: 2.4,
          grainRadiusMulMin: 0.035,
          grainRadiusMulMax: 0.075,
          grainPasses: 2,
          bodyAlphaMin: 0.22,
          bodyAlphaMax: 0.52,
          textureDotChance: 0.35,
          textureOverlayAlpha: 0.14,
          multiplyPassAlpha: 0.28,
        );
      case CrayonPreset.waxy:
        return const CrayonStyleParams(
          refSegmentPx: 18,
          widthThickMul: 1.35,
          widthThinMul: 0.52,
          jitterNormMul: 0.48,
          angleJitterMaxRad: 0.14,
          sampleStepPx: 1.9,
          gapSkipChance: 0.14,
          segmentSkipChance: 0.07,
          grainStepPx: 1.6,
          grainRadiusMulMin: 0.055,
          grainRadiusMulMax: 0.12,
          grainPasses: 3,
          bodyAlphaMin: 0.1,
          bodyAlphaMax: 0.38,
          textureDotChance: 0.65,
          textureOverlayAlpha: 0.28,
          multiplyPassAlpha: 0.45,
        );
    }
  }
}

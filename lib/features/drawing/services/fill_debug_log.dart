import 'package:flutter/material.dart';

import 'region_mask_data.dart';

/// Bucket-fill diagnostics hook points (logging disabled).
abstract final class FillDebugLog {
  static void pointerDown({
    required String tool,
    required Offset localPos,
    required bool themed,
    String? imagePath,
  }) {}

  static void pointerUp({
    required String tool,
    required Offset? localPos,
    required double movePx,
    bool? willFill,
    bool? willDrawStroke,
  }) {}

  static void fillStart({
    required Offset screenPos,
    required Offset canvasPos,
    required bool themed,
    required bool isPatternFill,
    required bool hasRegionMask,
    String? imagePath,
  }) {}

  static void fillSkip(String reason) {}

  static void regionLookup({
    required Size canvasSize,
    required Offset canvasPoint,
    RegionMaskData? mask,
    required int regionId,
    required int rawRegionId,
    int? snapDistance,
  }) {}

  static void regionFillResult({
    required int regionId,
    required bool applied,
    required String reason,
    int? uploadMs,
  }) {}

  static void maskLoaded({
    required String assetPath,
    required int width,
    required int height,
    required int regionCount,
    bool success = true,
  }) {}

  static void vectorFill(String result) {}

  static void floodFillResult({required bool success, int? filledPixels}) {}
}

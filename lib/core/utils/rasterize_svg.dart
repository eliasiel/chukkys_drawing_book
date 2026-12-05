import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app_log.dart';

/// Rasterizes a sticker SVG to a bitmap for canvas stamping.
/// Uniform scale into [maxEdge]×[maxEdge]; [clipViewbox: false] avoids clipping
/// artwork that extends past the SVG viewBox (common in these assets).
/// Sticker assets are standardized at 512×512; default [maxEdge] matches.
Future<ui.Image?> rasterizeSvgAsset(
  String assetPath, {
  int maxEdge = 512,
  BuildContext? context,
}) async {
  try {
    final loader = SvgAssetLoader(assetPath);
    final PictureInfo info = await vg.loadPicture(
      loader,
      context,
      clipViewbox: false,
    );
    try {
      final sz = info.size;
      int w;
      int h;
      if (sz.width < 0.1 || sz.height < 0.1) {
        w = h = maxEdge;
      } else {
        final scale = math.min(maxEdge / sz.width, maxEdge / sz.height);
        w = (sz.width * scale).round().clamp(1, 8192);
        h = (sz.height * scale).round().clamp(1, 8192);
      }
      return await info.picture.toImage(w, h);
    } finally {
      info.picture.dispose();
    }
  } catch (e, st) {
    appLog('rasterizeSvgAsset failed ($assetPath)', error: e, stackTrace: st);
    return null;
  }
}

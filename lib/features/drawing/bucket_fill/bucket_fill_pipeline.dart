import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/flood_fill_engine.dart';
import '../services/flood_fill_service.dart';

/// SVG → raster → tolerant flood fill pipeline for themed coloring pages.
///
/// Keeps source art as SVG on disk; converts to a pixel grid in memory only
/// when the canvas is shown or the user taps the bucket tool.
abstract final class BucketFillPipeline {
  /// Rasterizes [svgData] to a [ui.Image] at [width]×[height] using `flutter_svg`.
  ///
  /// Use the widget's layout size × [pixelRatio] so one screen pixel maps to
  /// one buffer pixel (or sharper on high-DPI devices).
  static Future<ui.Image?> rasterizeSvg({
    required String svgData,
    required int width,
    required int height,
  }) async {
    if (width < 1 || height < 1) return null;
    try {
      final loader = SvgStringLoader(svgData);
      final info = await vg.loadPicture(loader, null);
      try {
        // [Picture.toImage] crops in the picture's own coordinate space; it does
        // NOT scale to width×height. Draw through a scaled canvas so the SVG's
        // viewBox fills the whole target buffer (sharp at any resolution).
        final srcW = info.size.width;
        final srcH = info.size.height;
        if (srcW <= 0 || srcH <= 0) {
          return await info.picture.toImage(width, height);
        }
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.scale(width / srcW, height / srcH);
        canvas.drawPicture(info.picture);
        final scaled = recorder.endRecording();
        try {
          return await scaled.toImage(width, height);
        } finally {
          scaled.dispose();
        }
      } finally {
        info.picture.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  /// Solid white bitmap used as the initial fill layer (paper).
  static Future<ui.Image> blankPaper(int width, int height) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    return recorder.endRecording().toImage(width, height);
  }

  /// Runs a queue-based flood fill with color tolerance on [ByteData] via
  /// [FloodFillEngine] (worker [Isolate] for large canvases).
  ///
  /// [connectivity] selects 4-way (default paint bucket) or 8-way traversal.
  static Future<BucketFillResult?> fillAt({
    required ui.Image barrierImage,
    required ui.Image fillLayer,
    required Offset tapPoint,
    required Color fillColor,
    FloodFillConnectivity connectivity = FloodFillConnectivity.four,
    bool useIsolate = true,
  }) async {
    FloodFillMetrics? metrics;
    final filled = await FloodFillService.fill(
      bfsSource: barrierImage,
      fillTarget: fillLayer,
      point: tapPoint,
      fillColor: fillColor,
      connectivity: connectivity,
      useIsolate: useIsolate,
      onFillCompleted: (m) => metrics = m,
    );
    if (filled == null) return null;
    return BucketFillResult(image: filled, metrics: metrics);
  }
}

/// Output of [BucketFillPipeline.fillAt].
class BucketFillResult {
  const BucketFillResult({required this.image, this.metrics});

  final ui.Image image;
  final FloodFillMetrics? metrics;
}

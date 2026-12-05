import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'flood_fill_engine.dart';

/// Orchestrates raster bucket fill: pulls [ui.Image] pixels on the UI isolate,
/// runs [FloodFillEngine] on a worker [Isolate] for large buffers, then
/// uploads the result with [ui.decodeImageFromPixels] on the UI thread.
///
/// **Copy / isolate tradeoff:** [Isolate.run] copies the job payload in both
/// directions. That cost is usually smaller than blocking the UI thread on a
/// multi‑megapixel [toByteData] + fill + decode pipeline; tiny canvases skip
/// the worker to avoid fixed isolate latency.
abstract final class FloodFillService {
  /// Pixels at or above this count use [Isolate.run]; smaller fills run inline.
  static const int _isolatePixelThreshold = 160 * 160;

  /// Optional hook after a successful fill (same data as [FloodFillIsolateJob.metrics]).
  static Future<ui.Image?> fill({
    required ui.Image bfsSource,
    required ui.Image fillTarget,
    required Offset point,
    required Color fillColor,
    bool rainbow = false,
    ui.Image? patternTile,
    FloodFillConnectivity connectivity = FloodFillConnectivity.four,
    bool useIsolate = true,
    void Function(FloodFillMetrics metrics)? onFillCompleted,
  }) async {
    final w = bfsSource.width;
    final h = bfsSource.height;

    final bfsData =
        await bfsSource.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bfsData == null) return null;

    final tgtData =
        await fillTarget.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (tgtData == null) return null;

    final bfsOffset = bfsData.offsetInBytes;
    final tgtOffset = tgtData.offsetInBytes;
    final len = w * h * 4;
    final bfsView = bfsData.buffer.asUint8List(bfsOffset, len);
    final tgtView = tgtData.buffer.asUint8List(tgtOffset, len);

    final x = point.dx.toInt().clamp(0, w - 1);
    final y = point.dy.toInt().clamp(0, h - 1);
    final startByte = (y * w + x) * 4;

    final tolerance = FloodFillTolerance.fromBarrierPixel(bfsView, startByte);

    Uint8List? patternBytes;
    var ptW = 0;
    var ptH = 0;
    if (patternTile != null) {
      final pd =
          await patternTile.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (pd == null) return null;
      patternBytes = Uint8List.fromList(
        pd.buffer.asUint8List(pd.offsetInBytes, pd.lengthInBytes),
      );
      ptW = patternTile.width;
      ptH = patternTile.height;
    }

    final mode = patternTile != null
        ? FloodFillRenderMode.pattern
        : (rainbow ? FloodFillRenderMode.rainbow : FloodFillRenderMode.solid);

    final job = FloodFillIsolateJob(
      width: w,
      height: h,
      bfsRgba: Uint8List.fromList(bfsView),
      tgtRgba: Uint8List.fromList(tgtView),
      seedX: x,
      seedY: y,
      tolerance: tolerance,
      connectivity: connectivity,
      mode: mode,
      fillR: (fillColor.r * 255).round(),
      fillG: (fillColor.g * 255).round(),
      fillB: (fillColor.b * 255).round(),
      fillA: (fillColor.a * 255).round(),
      patternRgba: patternBytes,
      patternWidth: ptW,
      patternHeight: ptH,
    );

    final pixels = w * h;
    final FloodFillIsolateJob out;
    if (useIsolate && pixels >= _isolatePixelThreshold) {
      out = await Isolate.run(() => FloodFillEngine.isolateRun(job));
    } else {
      FloodFillEngine.execute(job);
      out = job;
    }

    final metrics = out.metrics;
    if (metrics != null) {
      onFillCompleted?.call(metrics);
    }

    if (metrics == null || metrics.filledPixelCount == 0) {
      return null;
    }

    final comp = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      out.tgtRgba,
      w,
      h,
      ui.PixelFormat.rgba8888,
      comp.complete,
    );
    return comp.future;
  }

  /// Runs the same traversal as [fill] but writes only an alpha mask into
  /// [tgtRgba] (RGB 0, A 0 or 255) for overlays / previews.
  static Future<Uint8List?> buildFillPreviewMask({
    required ui.Image bfsSource,
    required ui.Image fillTarget,
    required Offset point,
    required Color fillColor,
    bool rainbow = false,
    ui.Image? patternTile,
    FloodFillConnectivity connectivity = FloodFillConnectivity.four,
    bool useIsolate = true,
  }) async {
    final w = bfsSource.width;
    final h = bfsSource.height;

    final bfsData =
        await bfsSource.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bfsData == null) return null;

    final tgtData =
        await fillTarget.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (tgtData == null) return null;

    final bfsView = bfsData.buffer
        .asUint8List(bfsData.offsetInBytes, w * h * 4);
    final tgtView = tgtData.buffer
        .asUint8List(tgtData.offsetInBytes, w * h * 4);

    final x = point.dx.toInt().clamp(0, w - 1);
    final y = point.dy.toInt().clamp(0, h - 1);
    final startByte = (y * w + x) * 4;
    final tolerance = FloodFillTolerance.fromBarrierPixel(bfsView, startByte);

    Uint8List? patternBytes;
    var ptW = 0;
    var ptH = 0;
    if (patternTile != null) {
      final pd =
          await patternTile.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (pd == null) return null;
      patternBytes = Uint8List.fromList(
        pd.buffer.asUint8List(pd.offsetInBytes, pd.lengthInBytes),
      );
      ptW = patternTile.width;
      ptH = patternTile.height;
    }

    final mode = patternTile != null
        ? FloodFillRenderMode.pattern
        : (rainbow ? FloodFillRenderMode.rainbow : FloodFillRenderMode.solid);

    final job = FloodFillIsolateJob(
      width: w,
      height: h,
      bfsRgba: Uint8List.fromList(bfsView),
      tgtRgba: Uint8List.fromList(tgtView),
      seedX: x,
      seedY: y,
      tolerance: tolerance,
      connectivity: connectivity,
      mode: mode,
      fillR: (fillColor.r * 255).round(),
      fillG: (fillColor.g * 255).round(),
      fillB: (fillColor.b * 255).round(),
      fillA: (fillColor.a * 255).round(),
      patternRgba: patternBytes,
      patternWidth: ptW,
      patternHeight: ptH,
      previewMaskOnly: true,
    );

    final pixels = w * h;
    final FloodFillIsolateJob out;
    if (useIsolate && pixels >= _isolatePixelThreshold) {
      out = await Isolate.run(() => FloodFillEngine.isolateRun(job));
    } else {
      FloodFillEngine.execute(job);
      out = job;
    }

    final m = out.metrics;
    if (m == null || m.filledPixelCount == 0) return null;
    return out.tgtRgba;
  }
}

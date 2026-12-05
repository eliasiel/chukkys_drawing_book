import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'region_mask_index_builder.dart';
import 'region_mask_index_loader.dart';
import 'region_pixel_run.dart';
import 'themed_page_load_log.dart';

/// Precomputed region mask loaded from `*_mask.png` assets.
///
/// Each fillable pixel encodes a region id in RGB:
/// `region_id = r | (g << 8) | (b << 16)`; `(0,0,0)` is ink/background.
class RegionMaskData {
  RegionMaskData._({
    required this.width,
    required this.height,
    required this.maskRgba,
    required this.pixelRunsByRegion,
  });

  final int width;
  final int height;
  final Uint8List maskRgba;

  /// Consecutive linear pixel runs grouped by region id.
  final Map<int, List<RegionPixelRun>> pixelRunsByRegion;

  static int decodeRegionId(int r, int g, int b) => r | (g << 8) | (b << 16);

  /// Test helper — builds an in-memory mask without asset I/O.
  @visibleForTesting
  static RegionMaskData forTest({
    required int width,
    required int height,
    required Uint8List maskRgba,
    Map<int, List<int>>? pixelIndicesByRegion,
    Map<int, List<RegionPixelRun>>? pixelRunsByRegion,
  }) =>
      RegionMaskData._(
        width: width,
        height: height,
        maskRgba: maskRgba,
        pixelRunsByRegion: pixelRunsByRegion ??
            RegionPixelRun.fromFlatIndices(pixelIndicesByRegion ?? {}),
      );

  /// Loads and indexes a mask PNG from the asset bundle.
  static Future<RegionMaskData?> loadFromAsset(String assetPath) async {
    try {
      final sw = Stopwatch()..start();

      final data = await rootBundle.load(assetPath);
      ThemedPageLoadLog.mark(
        'mask bundle load ${sw.elapsedMilliseconds}ms ($assetPath)',
      );

      sw
        ..reset()
        ..start();
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final w = img.width;
      final h = img.height;
      ThemedPageLoadLog.mark(
        'mask decode ${sw.elapsedMilliseconds}ms → $w×$h',
      );

      sw
        ..reset()
        ..start();
      final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      img.dispose();
      if (byteData == null) return null;
      final rgba = Uint8List.fromList(
        byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
      );
      ThemedPageLoadLog.mark(
        'mask toByteData ${sw.elapsedMilliseconds}ms '
        '(${(rgba.length / (1024 * 1024)).toStringAsFixed(1)} MB RGBA)',
      );

      final idxPath = assetPath.replaceAll(RegExp(r'_mask\.png$'), '_mask.idx');
      sw
        ..reset()
        ..start();
      final prebuilt = await RegionMaskIndexLoader.loadFromAsset(idxPath);
      final Map<int, List<RegionPixelRun>> runs;
      if (prebuilt != null) {
        runs = prebuilt;
        ThemedPageLoadLog.mark(
          'mask index load (prebuilt) ${sw.elapsedMilliseconds}ms '
          '(${runs.length} regions)',
        );
      } else {
        final flat = await compute(
          buildRegionMaskIndices,
          RegionMaskIndexArgs(width: w, height: h, rgba: rgba),
        );
        runs = RegionPixelRun.fromFlatIndices(flat);
        ThemedPageLoadLog.mark(
          'mask index build (fallback) ${sw.elapsedMilliseconds}ms '
          '(${runs.length} regions)',
        );
      }

      return RegionMaskData._(
        width: w,
        height: h,
        maskRgba: rgba,
        pixelRunsByRegion: runs,
      );
    } catch (_) {
      ThemedPageLoadLog.mark('mask load failed ($assetPath)');
      return null;
    }
  }

  /// Maps a canvas-space point to mask pixel coordinates ([BoxFit.contain]).
  static Offset canvasPointToMaskPixel({
    required Offset canvasPoint,
    required ui.Size canvasSize,
    required int maskWidth,
    required int maskHeight,
  }) {
    final scale = _containScale(canvasSize, maskWidth, maskHeight);
    final fittedW = maskWidth * scale;
    final fittedH = maskHeight * scale;
    final left = (canvasSize.width - fittedW) * 0.5;
    final top = (canvasSize.height - fittedH) * 0.5;

    final mx = ((canvasPoint.dx - left) / scale).clamp(0.0, maskWidth - 1.0);
    final my = ((canvasPoint.dy - top) / scale).clamp(0.0, maskHeight - 1.0);
    return Offset(mx, my);
  }

  static double _containScale(ui.Size canvasSize, int srcW, int srcH) {
    if (srcW <= 0 || srcH <= 0) return 1.0;
    return (canvasSize.width / srcW) < (canvasSize.height / srcH)
        ? canvasSize.width / srcW
        : canvasSize.height / srcH;
  }

  /// Region id at a canvas tap, or `0` when outside art / on ink.
  ///
  /// When the tap lands on ink ([regionId] 0), searches up to [snapRadius]
  /// mask pixels for the nearest fillable region (helps taps near outlines).
  int regionIdAtCanvasPoint(
    Offset canvasPoint,
    ui.Size canvasSize, {
    int snapRadius = 48,
  }) {
    final mp = canvasPointToMaskPixel(
      canvasPoint: canvasPoint,
      canvasSize: canvasSize,
      maskWidth: width,
      maskHeight: height,
    );
    final x = mp.dx.round().clamp(0, width - 1);
    final y = mp.dy.round().clamp(0, height - 1);
    final direct = _regionIdAtMaskPixel(x, y);
    if (direct != 0 || snapRadius <= 0) return direct;
    return _nearestRegionId(x, y, snapRadius) ?? 0;
  }

  /// Mask pixel + rgb at a canvas point (for debug).
  ({int x, int y, int r, int g, int b, int regionId}) sampleAtCanvasPoint(
    Offset canvasPoint,
    ui.Size canvasSize,
  ) {
    final mp = canvasPointToMaskPixel(
      canvasPoint: canvasPoint,
      canvasSize: canvasSize,
      maskWidth: width,
      maskHeight: height,
    );
    final x = mp.dx.round().clamp(0, width - 1);
    final y = mp.dy.round().clamp(0, height - 1);
    final o = (y * width + x) * 4;
    return (
      x: x,
      y: y,
      r: maskRgba[o],
      g: maskRgba[o + 1],
      b: maskRgba[o + 2],
      regionId: decodeRegionId(maskRgba[o], maskRgba[o + 1], maskRgba[o + 2]),
    );
  }

  /// Nearest fillable region within [maxRadiusMaskPx] of mask pixel (x, y).
  ({int regionId, int distance})? nearestFillableRegion(
    int x,
    int y,
    int maxRadiusMaskPx,
  ) {
    final id = _nearestRegionId(x, y, maxRadiusMaskPx);
    if (id == null) return null;
    // Distance to closest pixel of that region would be expensive; report ring hit.
    for (var r = 1; r <= maxRadiusMaskPx; r++) {
      if (_ringHasRegion(x, y, r, id)) {
        return (regionId: id, distance: r);
      }
    }
    return (regionId: id, distance: maxRadiusMaskPx);
  }

  int regionIdAtPixel(int x, int y) => _regionIdAtMaskPixel(x, y);

  int _regionIdAtMaskPixel(int x, int y) {
    final o = (y * width + x) * 4;
    return decodeRegionId(maskRgba[o], maskRgba[o + 1], maskRgba[o + 2]);
  }

  int? _nearestRegionId(int cx, int cy, int maxR) {
    for (var r = 1; r <= maxR; r++) {
      final found = _anyRegionOnRing(cx, cy, r);
      if (found != null) return found;
    }
    return null;
  }

  bool _ringHasRegion(int cx, int cy, int r, int wantId) {
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        if (dx.abs() != r && dy.abs() != r) continue;
        final x = cx + dx;
        final y = cy + dy;
        if (x < 0 || y < 0 || x >= width || y >= height) continue;
        if (_regionIdAtMaskPixel(x, y) == wantId) return true;
      }
    }
    return false;
  }

  int? _anyRegionOnRing(int cx, int cy, int r) {
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        if (dx.abs() != r && dy.abs() != r) continue;
        final x = cx + dx;
        final y = cy + dy;
        if (x < 0 || y < 0 || x >= width || y >= height) continue;
        final id = _regionIdAtMaskPixel(x, y);
        if (id != 0) return id;
      }
    }
    return null;
  }

  List<RegionPixelRun>? runsFor(int regionId) => pixelRunsByRegion[regionId];
}

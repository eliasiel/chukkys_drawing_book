import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/ui_config.dart';
import 'region_mask_data.dart';
import 'region_pixel_run.dart';

/// Paints fill colours into a display-sized RGBA buffer and uploads [ui.Image]s.
abstract final class RegionFillService {
  static Uint8List createEmptyFillBuffer(int width, int height) {
    return Uint8List(width * height * 4);
  }

  /// Downscales mask dimensions for the composited fill layer (mask can be 4096+).
  static ({int width, int height}) fillLayerSizeForMask(int maskW, int maskH) {
    final maxEdge = UIConfig.regionFillLayerMaxSize;
    if (maskW <= maxEdge && maskH <= maxEdge) {
      return (width: maskW, height: maskH);
    }
    final scale = maxEdge / (maskW > maskH ? maskW : maskH);
    return (
      width: (maskW * scale).round().clamp(1, maxEdge),
      height: (maskH * scale).round().clamp(1, maxEdge),
    );
  }

  /// Writes [color] (or [patternRgba] tiled) into every pixel of [regionId].
  static void paintRegion({
    required Uint8List fillRgba,
    required RegionMaskData mask,
    required int regionId,
    required Color color,
    required int fillWidth,
    required int fillHeight,
    Uint8List? patternRgba,
    int patternWidth = 0,
    int patternHeight = 0,
    bool rainbow = false,
    int edgeExpandPasses = 0,
  }) {
    final runs = mask.runsFor(regionId);
    if (runs == null || runs.isEmpty) return;

    _paintRuns(
      fillRgba: fillRgba,
      maskW: mask.width,
      maskH: mask.height,
      fillW: fillWidth,
      fillH: fillHeight,
      runs: runs,
      color: color,
      patternRgba: patternRgba,
      patternWidth: patternWidth,
      patternHeight: patternHeight,
      rainbow: rainbow,
    );

    if (edgeExpandPasses > 0) {
      expandFillIntoMaskInk(
        fillRgba: fillRgba,
        fillW: fillWidth,
        fillH: fillHeight,
        maskRgb: mask.maskRgba,
        maskW: mask.width,
        maskH: mask.height,
        regionId: regionId,
        regionMaskRuns: runs,
        passes: edgeExpandPasses,
      );
    }
  }

  /// Runs [paintRegion] off the UI thread (large HQ regions can be millions of px).
  static Future<void> paintRegionAsync({
    required Uint8List fillRgba,
    required RegionMaskData mask,
    required int regionId,
    required Color color,
    required int fillWidth,
    required int fillHeight,
    Uint8List? patternRgba,
    int patternWidth = 0,
    int patternHeight = 0,
    bool rainbow = false,
    int edgeExpandPasses = 0,
  }) async {
    final runs = mask.runsFor(regionId);
    if (runs == null || runs.isEmpty) return;

    final job = _RegionPaintJob(
      fillRgba: fillRgba,
      maskRgb: mask.maskRgba,
      maskW: mask.width,
      maskH: mask.height,
      fillW: fillWidth,
      fillH: fillHeight,
      runs: runs,
      regionId: regionId,
      r: (color.r * 255).round(),
      g: (color.g * 255).round(),
      b: (color.b * 255).round(),
      a: (color.a * 255).round(),
      patternRgba: patternRgba,
      patternWidth: patternWidth,
      patternHeight: patternHeight,
      rainbow: rainbow,
      edgeExpandPasses: edgeExpandPasses,
    );
    final result = await compute(_runRegionPaintJob, job);
    fillRgba.setRange(0, fillRgba.length, result.fillRgba);
  }

  static void _paintRuns({
    required Uint8List fillRgba,
    required int maskW,
    required int maskH,
    required int fillW,
    required int fillH,
    required List<RegionPixelRun> runs,
    required Color color,
    Uint8List? patternRgba,
    int patternWidth = 0,
    int patternHeight = 0,
    bool rainbow = false,
  }) {
    final usePattern =
        patternRgba != null && patternWidth > 0 && patternHeight > 0;
    final scaleX = fillW / maskW;
    final scaleY = fillH / maskH;

    for (final run in runs) {
      for (var i = 0; i < run.length; i++) {
        final idx = run.start + i;
        final x = idx % maskW;
        final y = idx ~/ maskW;
      final fx = (x * scaleX).floor().clamp(0, fillW - 1);
      final fy = (y * scaleY).floor().clamp(0, fillH - 1);
      final o = (fy * fillW + fx) * 4;

      if (rainbow) {
        final c = rainbowAt(x, y);
        fillRgba[o] = (c.r * 255).round();
        fillRgba[o + 1] = (c.g * 255).round();
        fillRgba[o + 2] = (c.b * 255).round();
        fillRgba[o + 3] = (c.a * 255).round();
      } else if (usePattern) {
        final po =
            ((y % patternHeight) * patternWidth + (x % patternWidth)) * 4;
        fillRgba[o] = patternRgba[po];
        fillRgba[o + 1] = patternRgba[po + 1];
        fillRgba[o + 2] = patternRgba[po + 2];
        fillRgba[o + 3] = patternRgba[po + 3];
      } else if (color.a <= 0) {
        fillRgba[o] = 0;
        fillRgba[o + 1] = 0;
        fillRgba[o + 2] = 0;
        fillRgba[o + 3] = 0;
      } else {
        fillRgba[o] = (color.r * 255).round();
        fillRgba[o + 1] = (color.g * 255).round();
        fillRgba[o + 2] = (color.b * 255).round();
        fillRgba[o + 3] = (color.a * 255).round();
      }
      }
    }
  }

  /// Extends a region fill into neighbouring mask-ink pixels (id 0).
  ///
  /// Only walks the region boundary (not every filled pixel) so large areas
  /// like sky/background stay responsive on HQ 4096 masks.
  static void expandFillIntoMaskInk({
    required Uint8List fillRgba,
    required int fillW,
    required int fillH,
    required Uint8List maskRgb,
    required int maskW,
    required int maskH,
    required int regionId,
    required List<RegionPixelRun> regionMaskRuns,
    int passes = 1,
  }) {
    if (passes <= 0 || regionMaskRuns.isEmpty) return;

    final scaleX = fillW / maskW;
    final scaleY = fillH / maskH;

    int regionIdAtPixel(int x, int y) {
      final o = (y * maskW + x) * 4;
      return RegionMaskData.decodeRegionId(
        maskRgb[o],
        maskRgb[o + 1],
        maskRgb[o + 2],
      );
    }

    int maskIdAtFill(int fx, int fy) {
      final mx = (fx / scaleX).round().clamp(0, maskW - 1);
      final my = (fy / scaleY).round().clamp(0, maskH - 1);
      return regionIdAtPixel(mx, my);
    }

    bool hasFill(int fidx) => fillRgba[fidx * 4 + 3] > 0;

    void copyRgba(int dst, int src) {
      final so = src * 4;
      final d = dst * 4;
      fillRgba[d] = fillRgba[so];
      fillRgba[d + 1] = fillRgba[so + 1];
      fillRgba[d + 2] = fillRgba[so + 2];
      fillRgba[d + 3] = fillRgba[so + 3];
    }

    int? filledNeighbor(int fidx) {
      final x = fidx % fillW;
      final y = fidx ~/ fillW;
      if (x > 0) {
        final n = fidx - 1;
        if (hasFill(n)) return n;
      }
      if (x < fillW - 1) {
        final n = fidx + 1;
        if (hasFill(n)) return n;
      }
      if (y > 0) {
        final n = fidx - fillW;
        if (hasFill(n)) return n;
      }
      if (y < fillH - 1) {
        final n = fidx + fillW;
        if (hasFill(n)) return n;
      }
      return null;
    }

    bool isMaskBoundary(int x, int y) {
      if (regionIdAtPixel(x, y) != regionId) return false;
      if (x == 0 || y == 0 || x == maskW - 1 || y == maskH - 1) return true;
      if (regionIdAtPixel(x - 1, y) != regionId) return true;
      if (regionIdAtPixel(x + 1, y) != regionId) return true;
      if (regionIdAtPixel(x, y - 1) != regionId) return true;
      if (regionIdAtPixel(x, y + 1) != regionId) return true;
      return false;
    }

    final frontier = <int>{};
    for (final run in regionMaskRuns) {
      for (var i = 0; i < run.length; i++) {
        final idx = run.start + i;
        final x = idx % maskW;
        final y = idx ~/ maskW;
        if (!isMaskBoundary(x, y)) continue;
        final fx = (x * scaleX).floor().clamp(0, fillW - 1);
        final fy = (y * scaleY).floor().clamp(0, fillH - 1);
        frontier.add(fy * fillW + fx);
      }
    }

    for (var pass = 0; pass < passes; pass++) {
      if (frontier.isEmpty) break;
      final scratch = <int>{};
      for (final fidx in frontier) {
        final x = fidx % fillW;
        final y = fidx ~/ fillW;
        if (x > 0) {
          _tryInkFill(scratch, fidx, fidx - 1, x - 1, y, fillW, maskIdAtFill, hasFill);
        }
        if (x < fillW - 1) {
          _tryInkFill(scratch, fidx, fidx + 1, x + 1, y, fillW, maskIdAtFill, hasFill);
        }
        if (y > 0) {
          _tryInkFill(scratch, fidx, fidx - fillW, x, y - 1, fillW, maskIdAtFill, hasFill);
        }
        if (y < fillH - 1) {
          _tryInkFill(scratch, fidx, fidx + fillW, x, y + 1, fillW, maskIdAtFill, hasFill);
        }
      }
      for (final fidx in scratch) {
        final src = filledNeighbor(fidx);
        if (src == null) continue;
        copyRgba(fidx, src);
      }
      frontier
        ..clear()
        ..addAll(scratch);
    }
  }

  static void _tryInkFill(
    Set<int> scratch,
    int fromIdx,
    int neighborIdx,
    int nx,
    int ny,
    int fillW,
    int Function(int fx, int fy) maskIdAtFill,
    bool Function(int fidx) hasFill,
  ) {
    if (hasFill(neighborIdx)) return;
    if (maskIdAtFill(nx, ny) != 0) return;
    scratch.add(neighborIdx);
  }

  /// Clears a region back to transparent paper.
  static void clearRegion({
    required Uint8List fillRgba,
    required RegionMaskData mask,
    required int regionId,
    required int fillWidth,
    required int fillHeight,
  }) {
    paintRegion(
      fillRgba: fillRgba,
      mask: mask,
      regionId: regionId,
      color: Colors.transparent,
      fillWidth: fillWidth,
      fillHeight: fillHeight,
    );
  }

  static Future<ui.Image?> rgbaToImage(Uint8List rgba, int width, int height) {
    final comp = Completer<ui.Image?>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      (img) => comp.complete(img),
    );
    return comp.future;
  }

  static Future<Uint8List?> patternBytesFromImage(ui.Image tile) async {
    final data = await tile.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return null;
    return Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static bool colorsMatch(Color? a, Color b, {int? patternIndexA, int? patternIndexB}) {
    if (patternIndexA != null || patternIndexB != null) {
      return patternIndexA == patternIndexB;
    }
    if (a == null) return false;
    const tol = 15;
    final ar = (a.r * 255).round(), ag = (a.g * 255).round(), ab = (a.b * 255).round();
    final br = (b.r * 255).round(), bg = (b.g * 255).round(), bb = (b.b * 255).round();
    return (ar - br).abs() <= tol &&
        (ag - bg).abs() <= tol &&
        (ab - bb).abs() <= tol;
  }

  /// Rainbow spectrum sample for a mask pixel (matches flood-fill hue feel).
  static Color rainbowAt(int x, int y) {
    final colors = AppColors.rainbow;
    final t = ((x + y) & 0x7FFFFFFF) / 48.0;
    final idx = t.floor() % colors.length;
    final frac = t - t.floor();
    return Color.lerp(colors[idx], colors[(idx + 1) % colors.length], frac)!;
  }
}

/// Isolate payload for [RegionFillService.paintRegionAsync].
class _RegionPaintJob {
  _RegionPaintJob({
    required this.fillRgba,
    required this.maskRgb,
    required this.maskW,
    required this.maskH,
    required this.fillW,
    required this.fillH,
    required this.runs,
    required this.regionId,
    required this.r,
    required this.g,
    required this.b,
    required this.a,
    this.patternRgba,
    this.patternWidth = 0,
    this.patternHeight = 0,
    this.rainbow = false,
    this.edgeExpandPasses = 0,
  });

  final Uint8List fillRgba;
  final Uint8List maskRgb;
  final int maskW;
  final int maskH;
  final int fillW;
  final int fillH;
  final List<RegionPixelRun> runs;
  final int regionId;
  final int r;
  final int g;
  final int b;
  final int a;
  final Uint8List? patternRgba;
  final int patternWidth;
  final int patternHeight;
  final bool rainbow;
  final int edgeExpandPasses;
}

_RegionPaintJob _runRegionPaintJob(_RegionPaintJob job) {
  RegionFillService._paintRuns(
    fillRgba: job.fillRgba,
    maskW: job.maskW,
    maskH: job.maskH,
    fillW: job.fillW,
    fillH: job.fillH,
    runs: job.runs,
    color: Color.fromARGB(job.a, job.r, job.g, job.b),
    patternRgba: job.patternRgba,
    patternWidth: job.patternWidth,
    patternHeight: job.patternHeight,
    rainbow: job.rainbow,
  );

  if (job.edgeExpandPasses > 0) {
    RegionFillService.expandFillIntoMaskInk(
      fillRgba: job.fillRgba,
      fillW: job.fillW,
      fillH: job.fillH,
      maskRgb: job.maskRgb,
      maskW: job.maskW,
      maskH: job.maskH,
      regionId: job.regionId,
      regionMaskRuns: job.runs,
      passes: job.edgeExpandPasses,
    );
  }

  return job;
}

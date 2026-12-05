import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/constants/ui_config.dart';
import '../../../core/utils/color_utils.dart';

/// Neighbour connectivity for the bucket tool.
enum FloodFillConnectivity {
  /// Orthogonal neighbours only (standard paint bucket).
  four,

  /// Includes diagonals; can leak through single-pixel “corners” of lines.
  eight,
}

/// Immutable tolerance derived once from the barrier/source seed pixel.
///
/// Uses **squared** RGB distance (no sqrt) and squared alpha deltas so fringe
/// pixels near anti-aliased strokes classify consistently (see [UIConfig] caps).
class FloodFillTolerance {
  const FloodFillTolerance({
    required this.seedR,
    required this.seedG,
    required this.seedB,
    required this.seedA,
    required this.rgbSqMax,
    required this.alphaSqMax,
    required this.seedIsWeakAlpha,
  });

  final int seedR;
  final int seedG;
  final int seedB;
  final int seedA;
  final int rgbSqMax;
  final int alphaSqMax;
  final bool seedIsWeakAlpha;

  /// Derives squared-distance caps from the seed RGBA on the barrier image.
  factory FloodFillTolerance.fromBarrierPixel(
    Uint8List bfs,
    int byteIndex, {
    int rgbSqPaper = UIConfig.floodFillRgbSqTolerancePaper,
    int rgbSqDark = UIConfig.floodFillRgbSqToleranceDarkSeed,
    int rgbSqOther = UIConfig.floodFillRgbSqToleranceOther,
    int alphaSqPaper = UIConfig.floodFillAlphaSqTolerancePaper,
    int alphaSqOther = UIConfig.floodFillAlphaSqToleranceOther,
    int weakSeedAlphaMax = UIConfig.floodFillAlphaWeakSeedMax,
  }) {
    final tR = bfs[byteIndex];
    final tG = bfs[byteIndex + 1];
    final tB = bfs[byteIndex + 2];
    final tA = bfs[byteIndex + 3];
    final seedLum = (tR + tG + tB) ~/ 3;
    final seedLooksLikePaper =
        tR > 248 && tG > 248 && tB > 248 && tA > 235;
    final rgbSqMax = seedLum < 56
        ? rgbSqDark
        : (seedLooksLikePaper ? rgbSqPaper : rgbSqOther);
    final alphaSqMax =
        seedLooksLikePaper ? alphaSqPaper : alphaSqOther;
    return FloodFillTolerance(
      seedR: tR,
      seedG: tG,
      seedB: tB,
      seedA: tA,
      rgbSqMax: rgbSqMax,
      alphaSqMax: alphaSqMax,
      seedIsWeakAlpha: tA <= weakSeedAlphaMax,
    );
  }

  bool matchesRgbaBytes(Uint8List bfs, int i) {
    final r = bfs[i], g = bfs[i + 1], b = bfs[i + 2], a = bfs[i + 3];
    final sqRgb =
        ColorUtils.rgbSquaredDistance(r, g, b, seedR, seedG, seedB);
    if (sqRgb > rgbSqMax) return false;
    if (seedIsWeakAlpha) {
      if (a <= UIConfig.floodFillAlphaWeakNeighbourMax) return true;
      final da = a - seedA;
      return da * da <= alphaSqMax;
    }
    final da = a - seedA;
    return da * da <= alphaSqMax;
  }

  /// Packed RGBA in native byte order (same layout as [Uint32List] view).
  bool matchesPackedRgba(int packed) {
    final pr = packed & 0xFF;
    final pg = (packed >> 8) & 0xFF;
    final pb = (packed >> 16) & 0xFF;
    final pa = (packed >> 24) & 0xFF;
    final sqRgb =
        ColorUtils.rgbSquaredDistance(pr, pg, pb, seedR, seedG, seedB);
    if (sqRgb > rgbSqMax) return false;
    if (seedIsWeakAlpha) {
      if (pa <= UIConfig.floodFillAlphaWeakNeighbourMax) return true;
      final da = pa - seedA;
      return da * da <= alphaSqMax;
    }
    final da = pa - seedA;
    return da * da <= alphaSqMax;
  }
}

/// Summary for undo/redo bookkeeping (computed during fill).
class FloodFillMetrics {
  const FloodFillMetrics({
    required this.filledPixelCount,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final int filledPixelCount;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;

  bool get hasBounds => filledPixelCount > 0;
}

/// Message for [Isolate.run] / tests: all pixel data is owned by the caller
/// until the worker returns; [tgt] is updated in place.
class FloodFillIsolateJob {
  FloodFillIsolateJob({
    required this.width,
    required this.height,
    required this.bfsRgba,
    required this.tgtRgba,
    required this.seedX,
    required this.seedY,
    required this.tolerance,
    required this.connectivity,
    this.mode = FloodFillRenderMode.solid,
    this.fillR = 0,
    this.fillG = 0,
    this.fillB = 0,
    this.fillA = 255,
    this.patternRgba,
    this.patternWidth = 0,
    this.patternHeight = 0,
    this.patternRepeatPx = UIConfig.patternFillRepeatPx,
    this.barrierLuminanceMax = UIConfig.floodFillBarrierLuminanceMax,
    this.gapCloseBrightnessMins = UIConfig.floodFillGapCloseBrightnessMins,
    this.edgeExpandPasses = UIConfig.floodFillEdgeExpandPasses,
    this.previewMaskOnly = false,
  });

  final int width;
  final int height;
  final Uint8List bfsRgba;
  final Uint8List tgtRgba;
  final int seedX;
  final int seedY;
  final FloodFillTolerance tolerance;
  final FloodFillConnectivity connectivity;

  /// Solid ARGB (0–255 channels).
  final FloodFillRenderMode mode;
  final int fillR;
  final int fillG;
  final int fillB;
  final int fillA;

  final Uint8List? patternRgba;
  final int patternWidth;
  final int patternHeight;
  final double patternRepeatPx;

  final int barrierLuminanceMax;
  final List<int> gapCloseBrightnessMins;
  final int edgeExpandPasses;

  /// When true, writes only a binary mask into [tgtRgba] (alpha 0/255, RGB 0)
  /// for preview overlays — same traversal cost as a real fill.
  final bool previewMaskOnly;

  FloodFillMetrics? metrics;

  int get pixelCount => width * height;
}

enum FloodFillRenderMode { solid, rainbow, pattern }

/// Scanline flood fill + post passes; typed-buffer friendly; no recursion.
///
/// **Algorithm — 4-way:** stack holds horizontal spans `(y, left, right)`.
/// Each pop finds the first unvisited matching run inside `[left,right]`,
/// extends it across the row, paints, marks visited, then enqueues spans on
/// `y±1` under that run. Every pixel is touched O(1) amortised; stack depth
/// is O(number of disjoint runs), not O(area).
///
/// **8-way:** iterative ring-queue BFS by pixel index (still no recursion);
/// frontier can grow larger than scanline stack for sparse regions.
///
/// **Uint32List:** barrier and match checks use a zero-copy view of `bfsRgba`
/// when byte offset is 4-aligned (always true for full-image buffers).
abstract final class FloodFillEngine {
  /// Runs fill synchronously (isolate or main thread).
  static void execute(FloodFillIsolateJob job) {
    final w = job.width;
    final h = job.height;
    if (w < 1 || h < 1) {
      job.metrics = const FloodFillMetrics(
        filledPixelCount: 0,
        minX: 0,
        minY: 0,
        maxX: 0,
        maxY: 0,
      );
      return;
    }

    final bfs = job.bfsRgba;
    final tgt = job.tgtRgba;
    final tol = job.tolerance;

    final sx = job.seedX.clamp(0, w - 1);
    final sy = job.seedY.clamp(0, h - 1);
    final start = sy * w + sx;
    final startByte = start * 4;

    if (!tol.matchesRgbaBytes(bfs, startByte)) {
      job.metrics = const FloodFillMetrics(
        filledPixelCount: 0,
        minX: 0,
        minY: 0,
        maxX: 0,
        maxY: 0,
      );
      return;
    }

    final filled = Uint8List(w * h);

    late void Function(int byteIndex) applyFillByte;

    switch (job.mode) {
      case FloodFillRenderMode.solid:
        final fr = job.fillR, fg = job.fillG, fb = job.fillB, fa = job.fillA;
        if (_solidMatchesSeedWithinTol(fr, fg, fb, fa, tol)) {
          job.metrics = const FloodFillMetrics(
            filledPixelCount: 0,
            minX: 0,
            minY: 0,
            maxX: 0,
            maxY: 0,
          );
          return;
        }
        applyFillByte = (int i) {
          if (job.previewMaskOnly) {
            tgt[i] = 0;
            tgt[i + 1] = 0;
            tgt[i + 2] = 0;
            tgt[i + 3] = 255;
          } else {
            tgt[i] = fr;
            tgt[i + 1] = fg;
            tgt[i + 2] = fb;
            tgt[i + 3] = fa;
          }
        };
        break;
      case FloodFillRenderMode.pattern:
        final pt = job.patternRgba;
        if (pt == null ||
            job.patternWidth < 1 ||
            job.patternHeight < 1) {
          job.metrics = const FloodFillMetrics(
            filledPixelCount: 0,
            minX: 0,
            minY: 0,
            maxX: 0,
            maxY: 0,
          );
          return;
        }
        final ptW = job.patternWidth;
        final ptH = job.patternHeight;
        final rep = job.patternRepeatPx;
        applyFillByte = (int i) {
          final pos = i >> 2;
          final px = pos % w;
          final py = pos ~/ w;
          final tu = ((px / rep) * ptW).floor() % ptW;
          final tv = ((py / rep) * ptH).floor() % ptH;
          final ptIdx = (tv * ptW + tu) * 4;
          if (job.previewMaskOnly) {
            tgt[i] = 0;
            tgt[i + 1] = 0;
            tgt[i + 2] = 0;
            tgt[i + 3] = 255;
          } else {
            tgt[i] = pt[ptIdx];
            tgt[i + 1] = pt[ptIdx + 1];
            tgt[i + 2] = pt[ptIdx + 2];
            tgt[i + 3] = pt[ptIdx + 3];
          }
        };
        break;
      case FloodFillRenderMode.rainbow:
        applyFillByte = (int _) {};
        break;
    }

    final bfsOffset = bfs.offsetInBytes;
    final bool usePacked = bfsOffset % 4 == 0;
    final Uint32List? bfs32 = usePacked
        ? bfs.buffer.asUint32List(bfsOffset ~/ 4, w * h)
        : null;

    bool matchAt(int pos) {
      if (usePacked && bfs32 != null) {
        return tol.matchesPackedRgba(bfs32[pos]);
      }
      return tol.matchesRgbaBytes(bfs, pos * 4);
    }

    final bool rainbowFirstPass = job.mode == FloodFillRenderMode.rainbow;
    void floodPaint(int pos) {
      if (!rainbowFirstPass) {
        applyFillByte(pos * 4);
      }
    }

    if (job.connectivity == FloodFillConnectivity.four) {
      _scanlineFill(
        w: w,
        h: h,
        startX: sx,
        startY: sy,
        filled: filled,
        matchAt: matchAt,
        paint: floodPaint,
        markFilled: (pos) => filled[pos] = 1,
        isFilled: (pos) => filled[pos] != 0,
      );
    } else {
      _ringBfsFill8Way(
        w: w,
        h: h,
        start: start,
        filled: filled,
        matchAt: matchAt,
        paint: floodPaint,
        markFilled: (pos) => filled[pos] = 1,
        isFilled: (pos) => filled[pos] != 0,
      );
    }

    if (job.mode == FloodFillRenderMode.rainbow) {
      final rainbowSpan = _rainbowPass(
        w: w,
        h: h,
        filled: filled,
        tgt: tgt,
        previewMaskOnly: job.previewMaskOnly,
      );
      final minRainbowX = rainbowSpan.$1;
      final rainbowWidth = rainbowSpan.$2;
      void writeRainbow(int ni) {
        if (job.previewMaskOnly) {
          tgt[ni] = 0;
          tgt[ni + 1] = 0;
          tgt[ni + 2] = 0;
          tgt[ni + 3] = 255;
        } else {
          final t = ((ni ~/ 4 % w) - minRainbowX).toDouble() / rainbowWidth;
          final c = ColorUtils.rainbowAt(t.clamp(0.0, 1.0));
          tgt[ni] = (c.r * 255).round();
          tgt[ni + 1] = (c.g * 255).round();
          tgt[ni + 2] = (c.b * 255).round();
          tgt[ni + 3] = 255;
        }
      }
      _closeGaps(
        bfs: bfs,
        filled: filled,
        w: w,
        h: h,
        barrierLuminanceMax: job.barrierLuminanceMax,
        gapCloseBrightnessMins: job.gapCloseBrightnessMins,
        applyFillByte: writeRainbow,
      );
      _expandFillIntoNonInk(
        bfsPx: bfs,
        filled: filled,
        w: w,
        h: h,
        passes: job.edgeExpandPasses,
        barrierLuminanceMax: job.barrierLuminanceMax,
        applyFillByte: writeRainbow,
      );
    } else {
      _closeGaps(
        bfs: bfs,
        filled: filled,
        w: w,
        h: h,
        barrierLuminanceMax: job.barrierLuminanceMax,
        gapCloseBrightnessMins: job.gapCloseBrightnessMins,
        applyFillByte: applyFillByte,
      );
      _expandFillIntoNonInk(
        bfsPx: bfs,
        filled: filled,
        w: w,
        h: h,
        passes: job.edgeExpandPasses,
        barrierLuminanceMax: job.barrierLuminanceMax,
        applyFillByte: applyFillByte,
      );
    }

    job.metrics = _metricsFromFilled(filled, w, h);
  }

  /// Top-level isolate entry (keeps [Isolate.run] happy with one argument).
  static FloodFillIsolateJob isolateRun(FloodFillIsolateJob job) {
    execute(job);
    return job;
  }

  static bool _solidMatchesSeedWithinTol(
    int fr,
    int fg,
    int fb,
    int fa,
    FloodFillTolerance t,
  ) {
    if (ColorUtils.rgbSquaredDistance(fr, fg, fb, t.seedR, t.seedG, t.seedB) >
        t.rgbSqMax) {
      return false;
    }
    if (t.seedIsWeakAlpha) {
      if (fa <= UIConfig.floodFillAlphaWeakNeighbourMax) return true;
      final da = fa - t.seedA;
      return da * da <= t.alphaSqMax;
    }
    final da = fa - t.seedA;
    return da * da <= t.alphaSqMax;
  }

  /// Stack stores triples: `y`, `left`, `right` (inclusive horizontal span).
  static void _scanlineFill({
    required int w,
    required int h,
    required int startX,
    required int startY,
    required Uint8List filled,
    required bool Function(int pos) matchAt,
    required void Function(int pos) paint,
    required void Function(int pos) markFilled,
    required bool Function(int pos) isFilled,
  }) {
    final stack = <int>[];

    void pushSpan(int y, int left, int right) {
      if (left > right) return;
      stack.add(y);
      stack.add(left);
      stack.add(right);
    }

    pushSpan(startY, startX, startX);

    while (stack.length >= 3) {
      final right = stack.removeLast();
      final left = stack.removeLast();
      final y = stack.removeLast();
      if (y < 0 || y >= h) continue;

      int x = left;
      final rowBase = y * w;
      while (x <= right) {
        final p = rowBase + x;
        if (isFilled(p) || !matchAt(p)) {
          x++;
          continue;
        }

        int lx = x;
        while (lx > 0) {
          final np = rowBase + (lx - 1);
          if (isFilled(np) || !matchAt(np)) break;
          lx--;
        }

        int rx = x;
        while (rx < w - 1) {
          final np = rowBase + (rx + 1);
          if (isFilled(np) || !matchAt(np)) break;
          rx++;
        }

        for (int xi = lx; xi <= rx; xi++) {
          final pos = rowBase + xi;
          markFilled(pos);
          paint(pos);
        }

        final nyAbove = y - 1;
        if (nyAbove >= 0) {
          _enqueueSpansOnNeighborRow(
            w: w,
            ny: nyAbove,
            lx: lx,
            rx: rx,
            filled: filled,
            matchAt: matchAt,
            pushSpan: pushSpan,
          );
        }
        final nyBelow = y + 1;
        if (nyBelow < h) {
          _enqueueSpansOnNeighborRow(
            w: w,
            ny: nyBelow,
            lx: lx,
            rx: rx,
            filled: filled,
            matchAt: matchAt,
            pushSpan: pushSpan,
          );
        }

        x = rx + 1;
      }
    }
  }

  static void _enqueueSpansOnNeighborRow({
    required int w,
    required int ny,
    required int lx,
    required int rx,
    required Uint8List filled,
    required bool Function(int pos) matchAt,
    required void Function(int y, int left, int right) pushSpan,
  }) {
    final rowBase = ny * w;
    int x = lx;
    while (x <= rx) {
      while (x <= rx) {
        final p = rowBase + x;
        if (filled[p] != 0 || !matchAt(p)) {
          x++;
          continue;
        }
        break;
      }
      if (x > rx) break;
      final sx = x;
      while (x <= rx) {
        final p = rowBase + x;
        if (filled[p] != 0 || !matchAt(p)) break;
        x++;
      }
      pushSpan(ny, sx, x - 1);
    }
  }

  /// 8-connected fill using a growable ring queue (no [Queue] node churn).
  static void _ringBfsFill8Way({
    required int w,
    required int h,
    required int start,
    required Uint8List filled,
    required bool Function(int pos) matchAt,
    required void Function(int pos) paint,
    required void Function(int pos) markFilled,
    required bool Function(int pos) isFilled,
  }) {
    final cap = w * h;
    var ring = Int32List(math.min(math.max(cap, 256), 65536));
    var head = 0;
    var tail = 0;

    void ensureCap(int need) {
      if (need < ring.length) return;
      final n = Int32List(math.max(need, ring.length * 2));
      final len = tail - head;
      n.setRange(0, len, ring, head);
      head = 0;
      tail = len;
      ring = n;
    }

    void push(int v) {
      ensureCap(tail - head + 1);
      ring[tail++] = v;
    }

    int pop() => ring[head++];

    if (!matchAt(start) || isFilled(start)) return;
    markFilled(start);
    paint(start);
    push(start);

    while (head < tail) {
      final pos = pop();
      final px = pos % w;
      final py = pos ~/ w;

      void tryPush(int np) {
        if (np < 0 || np >= w * h) return;
        if (filled[np] != 0) return;
        if (!matchAt(np)) return;
        filled[np] = 1;
        paint(np);
        push(np);
      }

      if (px > 0) tryPush(pos - 1);
      if (px < w - 1) tryPush(pos + 1);
      if (py > 0) tryPush(pos - w);
      if (py < h - 1) tryPush(pos + w);

      if (px > 0 && py > 0) tryPush(pos - w - 1);
      if (px < w - 1 && py > 0) tryPush(pos - w + 1);
      if (px > 0 && py < h - 1) tryPush(pos + w - 1);
      if (px < w - 1 && py < h - 1) tryPush(pos + w + 1);
    }
  }

  /// Paints the main rainbow gradient; returns `(minX, span)` for gap/expand.
  static (int minX, int span) _rainbowPass({
    required int w,
    required int h,
    required Uint8List filled,
    required Uint8List tgt,
    required bool previewMaskOnly,
  }) {
    var minX = w, maxX = -1;
    for (int pos = 0; pos < w * h; pos++) {
      if (filled[pos] == 0) continue;
      final x = pos % w;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
    }
    if (maxX < minX) return (0, 1);
    final span = (maxX - minX).clamp(1, w);

    for (int pos = 0; pos < w * h; pos++) {
      if (filled[pos] == 0) continue;
      final t = (pos % w - minX) / span;
      final bufIdx = pos * 4;
      if (previewMaskOnly) {
        tgt[bufIdx] = 0;
        tgt[bufIdx + 1] = 0;
        tgt[bufIdx + 2] = 0;
        tgt[bufIdx + 3] = 255;
      } else {
        final c = ColorUtils.rainbowAt(t.clamp(0.0, 1.0));
        tgt[bufIdx] = (c.r * 255).round();
        tgt[bufIdx + 1] = (c.g * 255).round();
        tgt[bufIdx + 2] = (c.b * 255).round();
        tgt[bufIdx + 3] = 255;
      }
    }
    return (minX, span);
  }

  static bool _isBarrierInk(
    Uint8List bfsPx,
    int i,
    int barrierLuminanceMax,
  ) {
    final lum = (bfsPx[i] + bfsPx[i + 1] + bfsPx[i + 2]) ~/ 3;
    return lum < barrierLuminanceMax;
  }

  static void _closeGaps({
    required Uint8List bfs,
    required Uint8List filled,
    required int w,
    required int h,
    required int barrierLuminanceMax,
    required List<int> gapCloseBrightnessMins,
    required void Function(int byteIndex) applyFillByte,
  }) {
    for (final lumMin in gapCloseBrightnessMins) {
      for (int pos = 0; pos < w * h; pos++) {
        if (filled[pos] == 0) continue;
        final px = pos % w;
        final py = pos ~/ w;
        void consider(int npos) {
          if (filled[npos] == 1) return;
          final ni = npos * 4;
          if (_isBarrierInk(bfs, ni, barrierLuminanceMax)) return;
          final brightness =
              (bfs[ni] + bfs[ni + 1] + bfs[ni + 2]) ~/ 3;
          if (brightness > lumMin) {
            applyFillByte(ni);
            filled[npos] = 1;
          }
        }

        if (px > 0) consider(pos - 1);
        if (px < w - 1) consider(pos + 1);
        if (py > 0) consider(pos - w);
        if (py < h - 1) consider(pos + w);
      }
    }
  }

  /// Pulls fill into anti-aliased fringes without crossing barrier ink.
  static void _expandFillIntoNonInk({
    required Uint8List bfsPx,
    required Uint8List filled,
    required int w,
    required int h,
    required int passes,
    required int barrierLuminanceMax,
    required void Function(int byteIndex) applyFillByte,
  }) {
    if (passes <= 0) return;
    final scratch = <int>[];

    for (var p = 0; p < passes; p++) {
      scratch.clear();
      for (int pos = 0; pos < w * h; pos++) {
        if (filled[pos] == 0) continue;
        final px = pos % w;
        final py = pos ~/ w;
        if (px > 0) {
          _tryExpandNeighbor(scratch, filled, bfsPx, pos - 1, barrierLuminanceMax);
        }
        if (px < w - 1) {
          _tryExpandNeighbor(scratch, filled, bfsPx, pos + 1, barrierLuminanceMax);
        }
        if (py > 0) {
          _tryExpandNeighbor(scratch, filled, bfsPx, pos - w, barrierLuminanceMax);
        }
        if (py < h - 1) {
          _tryExpandNeighbor(scratch, filled, bfsPx, pos + w, barrierLuminanceMax);
        }
      }
      for (final npos in scratch) {
        if (filled[npos] == 1) continue;
        applyFillByte(npos * 4);
        filled[npos] = 1;
      }
    }
  }

  static void _tryExpandNeighbor(
    List<int> scratch,
    Uint8List filled,
    Uint8List bfsPx,
    int npos,
    int barrierLuminanceMax,
  ) {
    if (filled[npos] == 1) return;
    final ni = npos * 4;
    if (_isBarrierInk(bfsPx, ni, barrierLuminanceMax)) return;
    scratch.add(npos);
  }

  static FloodFillMetrics _metricsFromFilled(Uint8List filled, int w, int h) {
    var count = 0;
    var minX = w, maxX = -1, minY = h, maxY = -1;
    for (var pos = 0; pos < filled.length; pos++) {
      if (filled[pos] == 0) continue;
      count++;
      final x = pos % w;
      final y = pos ~/ w;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    if (count == 0) {
      return const FloodFillMetrics(
        filledPixelCount: 0,
        minX: 0,
        minY: 0,
        maxX: 0,
        maxY: 0,
      );
    }
    return FloodFillMetrics(
      filledPixelCount: count,
      minX: minX,
      minY: minY,
      maxX: maxX,
      maxY: maxY,
    );
  }
}

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/drawing/services/flood_fill_engine.dart';

void main() {
  test('scanline fill paints contiguous region (4-way)', () {
    const w = 6, h = 4;
    final bfs = Uint8List(w * h * 4);
    for (var i = 0; i < bfs.length; i += 4) {
      bfs[i] = 255;
      bfs[i + 1] = 255;
      bfs[i + 2] = 255;
      bfs[i + 3] = 255;
    }
    // vertical barrier column x=3 → left region x=0..2 (12 px)
    for (var y = 0; y < h; y++) {
      final j = (y * w + 3) * 4;
      bfs[j] = 0;
      bfs[j + 1] = 0;
      bfs[j + 2] = 0;
      bfs[j + 3] = 255;
    }

    final tgt = Uint8List.fromList(bfs);
    final tol = FloodFillTolerance.fromBarrierPixel(bfs, 0);
    final job = FloodFillIsolateJob(
      width: w,
      height: h,
      bfsRgba: bfs,
      tgtRgba: tgt,
      seedX: 0,
      seedY: 0,
      tolerance: tol,
      connectivity: FloodFillConnectivity.four,
      mode: FloodFillRenderMode.solid,
      fillR: 255,
      fillG: 0,
      fillB: 0,
      fillA: 255,
      edgeExpandPasses: 0,
      gapCloseBrightnessMins: const [],
    );

    FloodFillEngine.execute(job);

    // Fills left region x=0..2 (3 cols × 4 rows = 12 px); x=3 is the ink wall.
    expect(job.metrics?.filledPixelCount, 12);
    expect(tgt[0], 255);
    expect(tgt[1], 0);
    expect(tgt[2], 0);
    // right half still paper
    final right = (0 * w + 4) * 4;
    expect(tgt[right], 255);
    expect(tgt[right + 1], 255);
  });

  test('early exit when fill color matches seed within tolerance', () {
    const w = 2, h = 2;
    final bfs = Uint8List(w * h * 4);
    for (var i = 0; i < bfs.length; i += 4) {
      bfs[i] = 200;
      bfs[i + 1] = 200;
      bfs[i + 2] = 200;
      bfs[i + 3] = 255;
    }
    final tgt = Uint8List.fromList(bfs);
    final tol = FloodFillTolerance.fromBarrierPixel(bfs, 0);
    final job = FloodFillIsolateJob(
      width: w,
      height: h,
      bfsRgba: bfs,
      tgtRgba: tgt,
      seedX: 0,
      seedY: 0,
      tolerance: tol,
      connectivity: FloodFillConnectivity.four,
      mode: FloodFillRenderMode.solid,
      fillR: 200,
      fillG: 200,
      fillB: 200,
      fillA: 255,
      edgeExpandPasses: 0,
      gapCloseBrightnessMins: const [],
    );

    FloodFillEngine.execute(job);

    expect(job.metrics?.filledPixelCount, 0);
  });

  test('does not bleed through anti-aliased line fringe into enclosed region', () {
    const w = 9, h = 5;
    final bfs = Uint8List(w * h * 4);
    for (var i = 0; i < bfs.length; i += 4) {
      bfs[i] = 255;
      bfs[i + 1] = 255;
      bfs[i + 2] = 255;
      bfs[i + 3] = 255;
    }

    // Vertical ink column with light-gray AA fringe (typical SVG edge).
    for (var y = 0; y < h; y++) {
      final ink = (y * w + 4) * 4;
      bfs[ink] = 0;
      bfs[ink + 1] = 0;
      bfs[ink + 2] = 0;
      bfs[ink + 3] = 255;
      final aa = (y * w + 5) * 4;
      bfs[aa] = 248;
      bfs[aa + 1] = 248;
      bfs[aa + 2] = 248;
      bfs[aa + 3] = 255;
    }

    final tgt = Uint8List.fromList(bfs);
    final tol = FloodFillTolerance.fromBarrierPixel(bfs, 0);
    final job = FloodFillIsolateJob(
      width: w,
      height: h,
      bfsRgba: bfs,
      tgtRgba: tgt,
      seedX: 0,
      seedY: 2,
      tolerance: tol,
      connectivity: FloodFillConnectivity.four,
      mode: FloodFillRenderMode.solid,
      fillR: 255,
      fillG: 0,
      fillB: 0,
      fillA: 255,
    );

    FloodFillEngine.execute(job);

    // Left of ink (x=0..3 with tolerance/edge expand); far right stays paper.
    expect(job.metrics?.filledPixelCount, 20);
    final leaked = (2 * w + 7) * 4;
    expect(tgt[leaked], 255);
    expect(tgt[leaked + 1], 255);
    expect(tgt[leaked + 2], 255);
  });
}

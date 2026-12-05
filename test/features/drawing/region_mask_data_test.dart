import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chukkys_drawing_book/features/drawing/services/region_mask_data.dart';

void main() {
  test('decodeRegionId matches Python mask encoding', () {
    expect(RegionMaskData.decodeRegionId(1, 0, 0), 1);
    expect(RegionMaskData.decodeRegionId(255, 1, 0), 255 | (1 << 8));
    expect(RegionMaskData.decodeRegionId(3, 2, 1), 3 | (2 << 8) | (1 << 16));
    expect(RegionMaskData.decodeRegionId(0, 0, 0), 0);
  });

  test('canvasPointToMaskPixel uses BoxFit.contain letterboxing', () {
    const canvas = Size(400, 200);
    const maskW = 200;
    const maskH = 200;
    // Square art in wide canvas: vertical letterbox, scale = 200/200 = 1, left = 100
    final center = RegionMaskData.canvasPointToMaskPixel(
      canvasPoint: const Offset(200, 100),
      canvasSize: canvas,
      maskWidth: maskW,
      maskHeight: maskH,
    );
    expect(center.dx, closeTo(100, 0.01));
    expect(center.dy, closeTo(100, 0.01));

    final topLeft = RegionMaskData.canvasPointToMaskPixel(
      canvasPoint: const Offset(100, 0),
      canvasSize: canvas,
      maskWidth: maskW,
      maskHeight: maskH,
    );
    expect(topLeft.dx, 0);
    expect(topLeft.dy, 0);
  });
}

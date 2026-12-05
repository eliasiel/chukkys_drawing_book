import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chukkys_drawing_book/features/drawing/services/region_fill_service.dart';
import 'package:chukkys_drawing_book/features/drawing/services/region_mask_data.dart';

RegionMaskData _tinyMask() {
  const w = 5, h = 5;
  final rgba = Uint8List(w * h * 4);
  final indices = <int, List<int>>{1: []};

  int idAt(int x, int y) {
    if (x == 0 || y == 0 || x == w - 1 || y == h - 1) return 0;
    return 1;
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final id = idAt(x, y);
      final o = (y * w + x) * 4;
      rgba[o] = id & 0xff;
      rgba[o + 1] = (id >> 8) & 0xff;
      rgba[o + 2] = (id >> 16) & 0xff;
      if (id != 0) indices[1]!.add(y * w + x);
    }
  }

  return RegionMaskData.forTest(
    width: w,
    height: h,
    maskRgba: rgba,
    pixelIndicesByRegion: indices,
  );
}

void main() {
  test('expandFillIntoMaskInk fills adjacent mask-ink pixels', () {
    final mask = _tinyMask();
    final fill = RegionFillService.createEmptyFillBuffer(5, 5);
    RegionFillService.paintRegion(
      fillRgba: fill,
      mask: mask,
      regionId: 1,
      color: Colors.red,
      fillWidth: 5,
      fillHeight: 5,
      edgeExpandPasses: 1,
    );

    // Ink pixel (1,0) borders interior (1,1); expand should copy fill color.
    final inkIdx = 0 * 5 + 1;
    final o = inkIdx * 4;
    expect(fill[o], (Colors.red.r * 255).round());
    expect(fill[o + 1], (Colors.red.g * 255).round());
    expect(fill[o + 2], (Colors.red.b * 255).round());
    expect(fill[o + 3], 255);

    // Corner ink (0,0) stays empty — not adjacent to filled interior.
    expect(fill[0 * 4 + 3], 0);
  });

  test('paintRegionAsync writes painted pixels back to caller buffer', () async {
    final mask = _tinyMask();
    final fill = RegionFillService.createEmptyFillBuffer(5, 5);
    await RegionFillService.paintRegionAsync(
      fillRgba: fill,
      mask: mask,
      regionId: 1,
      color: Colors.red,
      fillWidth: 5,
      fillHeight: 5,
    );
    final inkIdx = 0 * 5 + 1;
    expect(fill[inkIdx * 4 + 3], 0);
    final interiorIdx = 2 * 5 + 2;
    expect(fill[interiorIdx * 4 + 3], 255);
  });
}

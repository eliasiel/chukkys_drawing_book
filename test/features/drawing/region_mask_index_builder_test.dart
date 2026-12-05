import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:chukkys_drawing_book/features/drawing/services/region_mask_index_builder.dart';

void main() {
  test('buildRegionMaskIndices groups non-zero region pixels', () {
    // 3×2 mask: region 1 = (0,0), region 2 = (1,0) and (2,0)
    final rgba = Uint8List.fromList([
      1, 0, 0, 255, 2, 0, 0, 255, 2, 0, 0, 255,
      0, 0, 0, 255, 0, 0, 0, 255, 0, 0, 0, 255,
    ]);
    final indices = buildRegionMaskIndices(
      RegionMaskIndexArgs(rgba: rgba, width: 3, height: 2),
    );

    expect(indices.length, 2);
    expect(indices[1], [0]);
    expect(indices[2], [1, 2]);
    expect(decodeRegionMaskId(1, 0, 0), 1);
  });
}

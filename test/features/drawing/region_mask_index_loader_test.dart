import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:chukkys_drawing_book/features/drawing/services/region_mask_index_loader.dart';
import 'package:chukkys_drawing_book/features/drawing/services/region_pixel_run.dart';

Uint8List _buildRleIdx({
  required int width,
  required int height,
  required Map<int, List<RegionPixelRun>> regions,
}) {
  final ids = regions.keys.toList()..sort();
  final out = BytesBuilder(copy: false);
  out.add([0x52, 0x4d, 0x49, 0x44]); // RMID
  out.add([2, 0, 0, 0]); // version 2 + reserved
  out.add(_u32(width));
  out.add(_u32(height));
  out.add(_u32(ids.length));
  for (final id in ids) {
    final runs = regions[id]!;
    out.add(_u32(id));
    out.add(_u32(runs.length));
    for (final run in runs) {
      out.add(_u32(run.start));
      out.add(_u32(run.length));
    }
  }
  return out.toBytes();
}

List<int> _u32(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff];

void main() {
  test('parse reads v2 RLE index bytes', () {
    final bytes = _buildRleIdx(
      width: 3,
      height: 2,
      regions: {
        1: [const RegionPixelRun(0, 1)],
        2: [const RegionPixelRun(1, 2)],
      },
    );
    final parsed = RegionMaskIndexLoader.parse(bytes);
    expect(parsed, isNotNull);
    expect(parsed![1], [const RegionPixelRun(0, 1)]);
    expect(parsed[2], [const RegionPixelRun(1, 2)]);
  });

  test('parse rejects bad magic', () {
    final bytes = _buildRleIdx(
      width: 1,
      height: 1,
      regions: {1: [const RegionPixelRun(0, 1)]},
    );
    bytes[0] = 0;
    expect(RegionMaskIndexLoader.parse(bytes), isNull);
  });
}

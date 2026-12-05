import 'dart:typed_data';

/// Matches [RegionMaskData.decodeRegionId] — kept here so this file has no
/// circular import with [RegionMaskData].
int decodeRegionMaskId(int r, int g, int b) => r | (g << 8) | (b << 16);

/// Input for [buildRegionMaskIndices] sent to a background isolate via [compute].
class RegionMaskIndexArgs {
  const RegionMaskIndexArgs({
    required this.rgba,
    required this.width,
    required this.height,
  });

  final Uint8List rgba;
  final int width;
  final int height;
}

/// Top-level worker for [compute] — scans mask RGBA and groups pixels by region.
Map<int, List<int>> buildRegionMaskIndices(RegionMaskIndexArgs args) {
  final rgba = args.rgba;
  final w = args.width;
  final h = args.height;
  final indices = <int, List<int>>{};
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final o = (y * w + x) * 4;
      final id = decodeRegionMaskId(rgba[o], rgba[o + 1], rgba[o + 2]);
      if (id == 0) continue;
      (indices[id] ??= []).add(y * w + x);
    }
  }
  return indices;
}

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'region_pixel_run.dart';

/// Parses precomputed `*_mask.idx` region-index binaries (legacy; masks removed from assets).
abstract final class RegionMaskIndexLoader {
  static const _magic = [0x52, 0x4d, 0x49, 0x44]; // RMID
  static const _versionFlat = 1;
  static const _versionRle = 2;
  static const _headerSize = 20;
  static const _regionHeaderSize = 8;

  /// Returns region id → pixel runs, or null when missing/invalid.
  static Future<Map<int, List<RegionPixelRun>>?> loadFromAsset(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return parse(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static Map<int, List<RegionPixelRun>>? parse(Uint8List bytes) {
    if (bytes.length < _headerSize) return null;
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) return null;
    }
    final version = bytes[4];
    if (version != _versionFlat && version != _versionRle) return null;

    final width = _readU32(bytes, 8);
    final height = _readU32(bytes, 12);
    final regionCount = _readU32(bytes, 16);
    if (width <= 0 || height <= 0) return null;

    var offset = _headerSize;
    final runs = <int, List<RegionPixelRun>>{};

    for (var r = 0; r < regionCount; r++) {
      if (offset + _regionHeaderSize > bytes.length) return null;
      final regionId = _readU32(bytes, offset);
      final second = _readU32(bytes, offset + 4);
      offset += _regionHeaderSize;

      if (version == _versionFlat) {
        final pixelCount = second;
        final byteLen = pixelCount * 4;
        if (offset + byteLen > bytes.length) return null;
        if (pixelCount == 0) {
          runs[regionId] = const [];
        } else {
          final pixels = Uint32List.view(
            bytes.buffer,
            bytes.offsetInBytes + offset,
            pixelCount,
          );
          runs[regionId] = RegionPixelRun.fromSortedIndices(pixels);
        }
        offset += byteLen;
        continue;
      }

      final runCount = second;
      final regionRuns = <RegionPixelRun>[];
      for (var i = 0; i < runCount; i++) {
        if (offset + 8 > bytes.length) return null;
        regionRuns.add(
          RegionPixelRun(_readU32(bytes, offset), _readU32(bytes, offset + 4)),
        );
        offset += 8;
      }
      runs[regionId] = regionRuns;
    }

    if (offset != bytes.length) return null;
    return runs;
  }

  static int _readU32(Uint8List bytes, int offset) =>
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);
}

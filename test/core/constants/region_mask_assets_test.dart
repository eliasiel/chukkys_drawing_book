import 'dart:convert';
import 'dart:io';

import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AssetPaths.allColoringPageSvgs', () {
    test('lists every themed coloring SVG once', () {
      expect(AssetPaths.allColoringPageSvgs, isNotEmpty);
      expect(
        AssetPaths.allColoringPageSvgs.toSet().length,
        AssetPaths.allColoringPageSvgs.length,
      );
      for (final path in AssetPaths.allColoringPageSvgs) {
        expect(path, endsWith('.svg'));
        expect(path, startsWith('assets/images/'));
      }
    });

    test('every listed SVG exists on disk', () {
      final missing = AssetPaths.allColoringPageSvgs
          .where((p) => !File(p).existsSync())
          .toList();
      expect(missing, isEmpty, reason: 'missing SVGs: $missing');
    });
  });

  final coloringSvgsOnDisk = AssetPaths.allColoringPageSvgs
      .where((p) => File(p).existsSync())
      .toList();

  group('vector region assets match coloring SVGs', () {
    for (final svgAsset in coloringSvgsOnDisk) {
      test(svgAsset, () async {
        final vectorAsset = AssetPaths.vectorRegionsPathForSvg(svgAsset);
        final vectorFile = File(vectorAsset);

        expect(
          vectorFile.existsSync(),
          isTrue,
          reason: 'Run: python tools/mask_to_vector_regions.py --recursive assets/images',
        );

        final meta =
            jsonDecode(await vectorFile.readAsString()) as Map<String, dynamic>;
        expect(meta['schema'], 1);
        expect(meta['region_count'], isA<int>());
        expect(meta['width'], isA<int>());
        expect(meta['height'], isA<int>());

        final regions = meta['regions'] as List<dynamic>;
        final regionCount = meta['region_count'] as int;
        expect(regions.length, regionCount);
        expect(regionCount, greaterThan(0));

        final jsonW = meta['width'] as int;
        final jsonH = meta['height'] as int;
        expect(jsonW, greaterThan(0));
        expect(jsonH, greaterThan(0));

        for (final entry in regions) {
          final m = entry as Map<String, dynamic>;
          expect(m['id'], isA<int>());
          expect(m['subpaths'], isA<List<dynamic>>());
          expect((m['subpaths'] as List).isNotEmpty, isTrue);
        }

        final source = meta['source_svg'] as String? ?? '';
        expect(
          source.replaceAll('\\', '/').toLowerCase(),
          endsWith(svgAsset.toLowerCase()),
        );

        // Legacy mask PNG/idx must not ship in the app bundle.
        expect(
          File(AssetPaths.regionMaskPathForSvg(svgAsset)).existsSync(),
          isFalse,
          reason: 'remove _mask.png from assets',
        );
        expect(
          File(AssetPaths.regionMaskIndexPathForSvg(svgAsset)).existsSync(),
          isFalse,
          reason: 'remove _mask.idx from assets',
        );
      });
    }
  });
}

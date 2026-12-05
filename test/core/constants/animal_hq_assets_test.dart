import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Animal HQ asset lists', () {
    test('HQ + legacy partitions cover animalsImages', () {
      expect(
        {
          ...AssetPaths.animalHqSvgAssets,
          ...AssetPaths.animalLegacySvgAssets,
        },
        AssetPaths.animalsImages.toSet(),
      );
      expect(
        AssetPaths.animalHqSvgAssets.length +
            AssetPaths.animalLegacySvgAssets.length,
        AssetPaths.animalsImages.length,
      );
    });
  });

  group('HQ animal SVG artboards', () {
    for (final svgAsset in AssetPaths.animalHqSvgAssets) {
      test('$svgAsset has a viewBox', () {
        expectSvgHasViewBox(svgAsset);
      });
    }
  });

  group('HQ animal vector region dimensions', () {
    for (final svgAsset in AssetPaths.animalHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

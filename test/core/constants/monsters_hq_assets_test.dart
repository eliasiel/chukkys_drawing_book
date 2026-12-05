import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Monsters HQ asset lists', () {
    test('HQ list covers monstersImages', () {
      expect(
        AssetPaths.monstersHqSvgAssets.toSet(),
        AssetPaths.monstersImages.toSet(),
      );
      expect(
        AssetPaths.monstersHqSvgAssets.length,
        AssetPaths.monstersImages.length,
      );
    });
  });

  group('HQ monsters vector region dimensions', () {
    for (final svgAsset in AssetPaths.monstersHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

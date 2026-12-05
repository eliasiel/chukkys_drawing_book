import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Dinosaur HQ asset lists', () {
    test('HQ list covers dinosaursImages', () {
      expect(
        AssetPaths.dinosaurHqSvgAssets.toSet(),
        AssetPaths.dinosaursImages.toSet(),
      );
      expect(
        AssetPaths.dinosaurHqSvgAssets.length,
        AssetPaths.dinosaursImages.length,
      );
    });
  });

  group('HQ dinosaur vector region dimensions', () {
    for (final svgAsset in AssetPaths.dinosaurHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

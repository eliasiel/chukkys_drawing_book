import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Beach HQ asset lists', () {
    test('HQ list covers beachImages', () {
      expect(
        AssetPaths.beachHqSvgAssets.toSet(),
        AssetPaths.beachImages.toSet(),
      );
      expect(
        AssetPaths.beachHqSvgAssets.length,
        AssetPaths.beachImages.length,
      );
    });
  });

  group('HQ beach vector region dimensions', () {
    for (final svgAsset in AssetPaths.beachHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

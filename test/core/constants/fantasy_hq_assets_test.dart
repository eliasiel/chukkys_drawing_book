import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Fantasy HQ asset lists', () {
    test('HQ list covers fantasyImages', () {
      expect(
        AssetPaths.fantasyHqSvgAssets.toSet(),
        AssetPaths.fantasyImages.toSet(),
      );
      expect(
        AssetPaths.fantasyHqSvgAssets.length,
        AssetPaths.fantasyImages.length,
      );
    });
  });

  group('HQ fantasy vector region dimensions', () {
    for (final svgAsset in AssetPaths.fantasyHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Holidays HQ asset lists', () {
    test('HQ list covers holidaysImages', () {
      expect(
        AssetPaths.holidaysHqSvgAssets.toSet(),
        AssetPaths.holidaysImages.toSet(),
      );
      expect(
        AssetPaths.holidaysHqSvgAssets.length,
        AssetPaths.holidaysImages.length,
      );
    });
  });

  group('HQ holidays vector region dimensions', () {
    for (final svgAsset in AssetPaths.holidaysHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

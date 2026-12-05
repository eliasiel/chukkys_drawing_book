import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Transportation HQ asset lists', () {
    test('HQ list covers transportationImages', () {
      expect(
        AssetPaths.transportationHqSvgAssets.toSet(),
        AssetPaths.transportationImages.toSet(),
      );
      expect(
        AssetPaths.transportationHqSvgAssets.length,
        AssetPaths.transportationImages.length,
      );
    });
  });

  group('HQ transportation vector region dimensions', () {
    for (final svgAsset in AssetPaths.transportationHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

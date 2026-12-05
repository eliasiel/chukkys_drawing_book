import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Family HQ asset lists', () {
    test('HQ list covers familyImages', () {
      expect(AssetPaths.familyHqSvgAssets.toSet(), AssetPaths.familyImages.toSet());
      expect(AssetPaths.familyHqSvgAssets.length, AssetPaths.familyImages.length);
    });
  });

  group('HQ family SVG artboards', () {
    for (final svgAsset in AssetPaths.familyHqSvgAssets) {
      test('$svgAsset has a viewBox', () {
        expectSvgHasViewBox(svgAsset);
      });
    }
  });

  group('HQ family vector region dimensions', () {
    for (final svgAsset in AssetPaths.familyHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

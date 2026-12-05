import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hq_asset_test_helpers.dart';

void main() {
  group('Space HQ asset lists', () {
    test('HQ list covers spaceImages', () {
      expect(
        AssetPaths.spaceHqSvgAssets.toSet(),
        AssetPaths.spaceImages.toSet(),
      );
      expect(
        AssetPaths.spaceHqSvgAssets.length,
        AssetPaths.spaceImages.length,
      );
    });
  });

  group('HQ space vector region dimensions', () {
    for (final svgAsset in AssetPaths.spaceHqSvgAssets) {
      test('$svgAsset vector regions match SVG viewBox', () async {
        await expectVectorRegionsMatchSvg(svgAsset);
      });
    }
  });
}

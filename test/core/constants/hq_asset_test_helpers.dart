import 'dart:convert';
import 'dart:io';

import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:flutter_test/flutter_test.dart';

(int width, int height)? viewBoxSize(String svgText) {
  final match = RegExp(r'viewBox="0 0 (\d+) (\d+)"').firstMatch(svgText);
  if (match == null) return null;
  return (int.parse(match.group(1)!), int.parse(match.group(2)!));
}

void expectSvgHasViewBox(String svgAsset) {
  final file = File(svgAsset);
  expect(file.existsSync(), isTrue, reason: 'missing $svgAsset');

  final size = viewBoxSize(file.readAsStringSync());
  expect(size, isNotNull, reason: 'viewBox missing in $svgAsset');
  expect(size!.$1, greaterThan(0));
  expect(size.$2, greaterThan(0));
}

Future<void> expectVectorRegionsMatchSvg(String svgAsset) async {
  final svgFile = File(svgAsset);
  expect(svgFile.existsSync(), isTrue);

  final viewBox = viewBoxSize(svgFile.readAsStringSync());
  expect(viewBox, isNotNull, reason: 'viewBox missing in $svgAsset');

  final vectorFile = File(AssetPaths.vectorRegionsPathForSvg(svgAsset));
  expect(
    vectorFile.existsSync(),
    isTrue,
    reason:
        'Run: python tools/mask_to_vector_regions.py --recursive assets/images',
  );

  final meta =
      jsonDecode(await vectorFile.readAsString()) as Map<String, dynamic>;
  expect(meta['width'], viewBox!.$1);
  expect(meta['height'], viewBox.$2);
  expect(meta['region_count'], greaterThan(0));
}

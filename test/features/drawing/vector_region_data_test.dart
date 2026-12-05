import 'dart:ui';

import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:chukkys_drawing_book/features/drawing/services/vector_region_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const turtleSvg =
      'assets/images/Animals/1-coloring-page-of-a-small-turtle-walking-slowly--.svg';
  const sheepSvg =
      'assets/images/Animals/coloring-page-of-a-fluffy-sheep-standing-in-a-fiel.svg';

  group('VectorRegionData turtle pilot', () {
    test('loads vector regions JSON from bundle', () async {
      final path = AssetPaths.vectorRegionsPathForSvg(turtleSvg);
      expect(path, endsWith('_vector_regions.json'));

      final data = await VectorRegionData.loadFromAsset(path);
      expect(data, isNotNull);
      expect(data!.width, greaterThan(0));
      expect(data.height, greaterThan(0));
      expect(data.regions.length, greaterThan(0));
      expect(data.regionsById.length, data.regions.length);
    });

    test('hit-test finds a region in the shell area', () async {
      final data = await VectorRegionData.loadFromAsset(
        AssetPaths.vectorRegionsPathForSvg(turtleSvg),
      );
      expect(data, isNotNull);

      final probe = Offset(data!.width / 2, data.height * 0.55);
      final id = data.hitTestMaskPoint(probe);
      expect(id, isNotNull);
      expect(id, greaterThan(0));
    });

    test('canvas mapping matches mask pipeline', () async {
      final data = await VectorRegionData.loadFromAsset(
        AssetPaths.vectorRegionsPathForSvg(turtleSvg),
      );
      expect(data, isNotNull);

      const canvasSize = Size(400, 400);
      const canvasCenter = Offset(200, 200);
      final id = data!.regionIdAtCanvasPoint(canvasCenter, canvasSize);
      expect(id, isNotNull);
    });

    test('buildCanvasClipPath is non-empty for turtle', () async {
      final data = await VectorRegionData.loadFromAsset(
        AssetPaths.vectorRegionsPathForSvg(turtleSvg),
      );
      expect(data, isNotNull);

      const canvasSize = Size(400, 400);
      final clip = data!.buildCanvasClipPath(canvasSize);
      expect(clip.getBounds().width, greaterThan(0));
      expect(clip.getBounds().height, greaterThan(0));
      expect(
        data.containsFillableCanvasPoint(const Offset(200, 200), canvasSize),
        isTrue,
      );
    });
  });

  group('VectorRegionData sheep HQ page', () {
    test('loads svg_white_paths regions from bundle', () async {
      final data = await VectorRegionData.loadFromAsset(
        AssetPaths.vectorRegionsPathForSvg(sheepSvg),
      );
      expect(data, isNotNull);
      expect(data!.regions.length, greaterThan(0));
    });

    test('hit-test finds a non-background region in the body area', () async {
      final data = await VectorRegionData.loadFromAsset(
        AssetPaths.vectorRegionsPathForSvg(sheepSvg),
      );
      expect(data, isNotNull);

      Offset? probe;
      int? id;
      for (var y = data!.height * 0.45; y < data.height * 0.75; y += data.height * 0.05) {
        for (var x = data.width * 0.35; x < data.width * 0.65; x += data.width * 0.05) {
          final candidate = Offset(x, y);
          final hit = data.hitTestMaskPoint(candidate);
          if (hit != null && hit > 2) {
            probe = candidate;
            id = hit;
            break;
          }
        }
        if (id != null) break;
      }

      expect(probe, isNotNull, reason: 'no interior region found on sheep page');
      expect(id, isNotNull);
      expect(id, greaterThan(2));
    });
  });

  group('VectorRegion.fromSubpaths', () {
    test('builds a rectangular path', () {
      final region = VectorRegion.fromSubpaths(
        id: 1,
        subpaths: [
          [
            const Offset(0, 0),
            const Offset(100, 0),
            const Offset(100, 50),
            const Offset(0, 50),
          ],
        ],
      );
      expect(region.bounds.width, 100);
      expect(region.path.contains(const Offset(50, 25)), isTrue);
      expect(region.path.contains(const Offset(150, 25)), isFalse);
    });
  });
}

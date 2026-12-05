import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chukkys_drawing_book/features/drawing/bucket_fill/bucket_fill_pipeline.dart';
import 'package:chukkys_drawing_book/features/drawing/bucket_fill/bucket_paint_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Specialized SVG exercising closed shapes, nested rings, open paths,
/// anti-aliased strokes, and overlapping layers.
const kBucketFillTestSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" width="100%" height="100%">
  <rect width="400" height="400" fill="#FFFFFF" />

  <rect x="50" y="50" width="100" height="100" fill="none" stroke="#000000" stroke-width="4" />

  <circle cx="275" cy="100" r="50" fill="none" stroke="#000000" stroke-width="4" />
  <circle cx="275" cy="100" r="15" fill="none" stroke="#000000" stroke-width="4" />

  <path d="M 50 250 L 50 350 L 150 350 L 150 280" fill="none" stroke="#000000" stroke-width="4" />

  <circle cx="275" cy="275" r="30" fill="none" stroke="#808080" stroke-width="4" />

  <rect x="320" y="320" width="50" height="50" fill="#E0E0E0" />
  <circle cx="345" cy="345" r="15" fill="none" stroke="#000000" stroke-width="4" />
</svg>
''';

const _canvasSize = 400;
const _fillRed = Color(0xFFFF0000);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bucket fill — test SVG scenarios', () {
    test('Scenario 1: closed square fills only the square interior', () async {
      final result = await _fillAt(100, 100);
      final metrics = result.metrics!;
      final pixels = await _readPixels(result.image);

      expect(metrics.filledPixelCount, inInclusiveRange(5000, 11000));
      expect(_isRed(_px(pixels, 80, 80)), isTrue);
      expect(_isRed(_px(pixels, 120, 120)), isTrue);
      expect(_isWhite(_px(pixels, 30, 30)), isTrue);
      expect(_isWhite(_px(pixels, 200, 200)), isTrue);
      expect(metrics.maxX, lessThan(160));
      expect(metrics.minX, greaterThan(40));
    });

    test('Scenario 2a: nested shapes — inner circle only', () async {
      final result = await _fillAt(275, 100);
      final metrics = result.metrics!;
      final pixels = await _readPixels(result.image);

      expect(metrics.filledPixelCount, inInclusiveRange(400, 1200));
      expect(_isRed(_px(pixels, 275, 100)), isTrue);
      expect(_isWhite(_px(pixels, 240, 100)), isTrue);
    });

    test('Scenario 2b: nested shapes — outer ring only', () async {
      final result = await _fillAt(240, 100);
      final metrics = result.metrics!;
      final pixels = await _readPixels(result.image);

      expect(metrics.filledPixelCount, inInclusiveRange(4000, 9000));
      expect(_isRed(_px(pixels, 240, 100)), isTrue);
      expect(_isWhite(_px(pixels, 275, 100)), isTrue);
    });

    test('Scenario 3: open path bleeds into background', () async {
      final result = await _fillAt(100, 300);
      final metrics = result.metrics!;
      final pixels = await _readPixels(result.image);

      expect(metrics.filledPixelCount, greaterThan(80000));
      expect(_isRed(_px(pixels, 350, 50)), isTrue);
      expect(_isRed(_px(pixels, 200, 200)), isTrue);
    });

    test('Scenario 4: tolerance fills through anti-aliased gray stroke', () async {
      // Inside the gray circle, near its left stroke (viewBox center 275,275 r=30).
      final result = await _fillAt(262, 275);
      final metrics = result.metrics!;
      final pixels = await _readPixels(result.image);

      expect(metrics.filledPixelCount, inInclusiveRange(1500, 4000));
      expect(_isRed(_px(pixels, 275, 275)), isTrue);
      expect(_isRed(_px(pixels, 275, 255)), isTrue);
      expect(_isRed(_px(pixels, 255, 275)), isTrue);

      var haloGaps = 0;
      for (var angle = 0.0; angle < math.pi * 2; angle += 0.4) {
        final x = 275 + (22 * math.cos(angle)).round();
        final y = 275 + (22 * math.sin(angle)).round();
        if (!_isRed(_px(pixels, x, y))) haloGaps++;
      }
      expect(haloGaps, lessThan(4));
    });

    test('Scenario 5: top circle does not flood hidden gray rectangle', () async {
      final result = await _fillAt(345, 345);
      final metrics = result.metrics!;
      final pixels = await _readPixels(result.image);

      expect(metrics.filledPixelCount, inInclusiveRange(400, 1200));
      expect(_isRed(_px(pixels, 345, 345)), isTrue);
      // Corner of the gray rect — must not receive the red fill.
      expect(_isRed(_px(pixels, 318, 318)), isFalse);
      expect(metrics.maxX - metrics.minX, lessThan(40));
    });
  });

  group('Bucket fill pipeline', () {
    test('rasterizeSvg produces 400×400 barrier image', () async {
      final img = await BucketFillPipeline.rasterizeSvg(
        svgData: kBucketFillTestSvg,
        width: _canvasSize,
        height: _canvasSize,
      );
      addTearDown(() => img?.dispose());
      expect(img, isNotNull);
      expect(img!.width, _canvasSize);
      expect(img.height, _canvasSize);
    });

    test('fillAt runs on worker isolate for full canvas', () async {
      final barrier = await BucketFillPipeline.rasterizeSvg(
        svgData: kBucketFillTestSvg,
        width: _canvasSize,
        height: _canvasSize,
      );
      final paper = await BucketFillPipeline.blankPaper(_canvasSize, _canvasSize);
      addTearDown(() {
        barrier?.dispose();
        paper.dispose();
      });

      final result = await BucketFillPipeline.fillAt(
        barrierImage: barrier!,
        fillLayer: paper,
        tapPoint: const Offset(100, 100),
        fillColor: _fillRed,
        useIsolate: true,
      );
      addTearDown(() => result?.image.dispose());
      expect(result, isNotNull);
      expect(result!.metrics?.filledPixelCount, greaterThan(0));
    });
  });

  // Tap→image mapping is pure geometry; verified directly so the interactive
  // widget's letterbox math is covered without a flaky flutter_svg rasterize +
  // isolate round-trip under the widget-test harness.
  group('BucketPaintCanvas tap mapping', () {
    test('square-fit maps 1:1 with no letterbox', () {
      final p = mapTapToImage(
        local: const Offset(100, 100),
        layoutSize: const Size(400, 400),
        imageWidth: 400,
        imageHeight: 400,
      );
      expect(p, isNotNull);
      expect(p!.dx, closeTo(100, 0.01));
      expect(p.dy, closeTo(100, 0.01));
    });

    test('wide layout letterboxes horizontally', () {
      // 600×400 box, 400×400 image → art centered in x from 100..500.
      final inside = mapTapToImage(
        local: const Offset(300, 200),
        layoutSize: const Size(600, 400),
        imageWidth: 400,
        imageHeight: 400,
      );
      expect(inside, isNotNull);
      expect(inside!.dx, closeTo(200, 0.01));

      // x=10 is in the left padding → no image point.
      final padding = mapTapToImage(
        local: const Offset(10, 200),
        layoutSize: const Size(600, 400),
        imageWidth: 400,
        imageHeight: 400,
      );
      expect(padding, isNull);
    });

    test('high-DPR image scales tap into pixel space', () {
      // 400×400 layout, 1200×1200 image (DPR 3) → tap (100,100) → (300,300).
      final p = mapTapToImage(
        local: const Offset(100, 100),
        layoutSize: const Size(400, 400),
        imageWidth: 1200,
        imageHeight: 1200,
      );
      expect(p, isNotNull);
      expect(p!.dx, closeTo(300, 0.01));
      expect(p.dy, closeTo(300, 0.01));
    });
  });
}

Future<BucketFillResult> _fillAt(int x, int y) async {
  final barrier = await BucketFillPipeline.rasterizeSvg(
    svgData: kBucketFillTestSvg,
    width: _canvasSize,
    height: _canvasSize,
  );
  final paper = await BucketFillPipeline.blankPaper(_canvasSize, _canvasSize);
  final result = await BucketFillPipeline.fillAt(
    barrierImage: barrier!,
    fillLayer: paper,
    tapPoint: Offset(x.toDouble(), y.toDouble()),
    fillColor: _fillRed,
    useIsolate: false,
  );
  barrier.dispose();
  expect(result, isNotNull, reason: 'fill at ($x,$y) returned null');
  return result!;
}

Future<Uint8List> _readPixels(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  expect(data, isNotNull);
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

(int r, int g, int b, int a) _px(Uint8List px, int x, int y) {
  x = x.clamp(0, _canvasSize - 1);
  y = y.clamp(0, _canvasSize - 1);
  final i = (y * _canvasSize + x) * 4;
  return (px[i], px[i + 1], px[i + 2], px[i + 3]);
}

bool _isRed((int, int, int, int) c) => c.$1 > 200 && c.$2 < 80 && c.$3 < 80;

bool _isWhite((int, int, int, int) c) =>
    c.$1 > 240 && c.$2 > 240 && c.$3 > 240;

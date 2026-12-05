import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chukkys_drawing_book/features/drawing/services/svg_ink_overlay.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _solidImage(int w, int h, int r, int g, int b) async {
  final px = Uint8List(w * h * 4);
  for (var i = 0; i < px.length; i += 4) {
    px[i] = r;
    px[i + 1] = g;
    px[i + 2] = b;
    px[i + 3] = 255;
  }
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, completer.complete);
  return completer.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SvgInkOverlay.extract', () {
    test('white raster → mostly transparent overlay', () async {
      final full = await _solidImage(64, 64, 255, 255, 255);
      addTearDown(full.dispose);

      final result = await SvgInkOverlay.extract(full);
      expect(result, isNotNull);
      addTearDown(result!.image.dispose);

      expect(result.transparentFraction, greaterThan(0.99));
      expect(result.inkFraction, lessThan(0.01));
      expect(result.looksValid, isFalse, reason: 'no ink → use darken fallback');
    });

    test('white paper + black ink stroke → valid overlay stats', () async {
      final px = Uint8List(64 * 64 * 4);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          final i = (y * 64 + x) * 4;
          final ink = y == 32;
          px[i] = ink ? 0 : 255;
          px[i + 1] = ink ? 0 : 255;
          px[i + 2] = ink ? 0 : 255;
          px[i + 3] = 255;
        }
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(px, 64, 64, ui.PixelFormat.rgba8888, completer.complete);
      final full = await completer.future;
      addTearDown(full.dispose);

      final result = await SvgInkOverlay.extract(full);
      expect(result, isNotNull);
      addTearDown(result!.image.dispose);

      expect(result.transparentFraction, greaterThan(0.9));
      expect(result.inkFraction, greaterThan(0.01));
      expect(result.inkFraction, lessThan(0.15));
      expect(result.looksValid, isTrue);
    });

    test('transparent letterbox pixels stay paper, not ink', () async {
      final px = Uint8List(64 * 64 * 4);
      // Transparent margins (typical BoxFit.contain letterbox).
      for (var i = 0; i < px.length; i += 4) {
        px[i] = 0;
        px[i + 1] = 0;
        px[i + 2] = 0;
        px[i + 3] = 0;
      }
      // White paper + horizontal ink stroke in the middle band.
      for (var y = 20; y < 44; y++) {
        for (var x = 8; x < 56; x++) {
          final i = (y * 64 + x) * 4;
          final ink = y == 32;
          px[i] = ink ? 0 : 255;
          px[i + 1] = ink ? 0 : 255;
          px[i + 2] = ink ? 0 : 255;
          px[i + 3] = 255;
        }
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(px, 64, 64, ui.PixelFormat.rgba8888, completer.complete);
      final full = await completer.future;
      addTearDown(full.dispose);

      final result = await SvgInkOverlay.extract(full);
      expect(result, isNotNull);
      addTearDown(result!.image.dispose);

      expect(result.transparentFraction, greaterThan(0.55));
      expect(result.inkFraction, lessThan(0.15));
      expect(result.looksValid, isTrue);
    });

    test('all-black raster is rejected as invalid', () async {
      final full = await _solidImage(32, 32, 0, 0, 0);
      addTearDown(full.dispose);

      final result = await SvgInkOverlay.extract(full);
      expect(result, isNotNull);
      addTearDown(result!.image.dispose);

      expect(result.transparentFraction, lessThan(0.01));
      expect(result.looksValid, isFalse);
    });
  });
}

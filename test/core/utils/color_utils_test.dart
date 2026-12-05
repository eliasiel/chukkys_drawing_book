import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/utils/color_utils.dart';

void main() {
  group('ColorUtils.rgbSquaredDistance', () {
    test('identical channels return 0', () {
      expect(ColorUtils.rgbSquaredDistance(10, 20, 30, 10, 20, 30), 0);
    });

    test('single-channel delta', () {
      expect(ColorUtils.rgbSquaredDistance(0, 0, 0, 3, 0, 0), 9);
    });

    test('is symmetric', () {
      const a = (1, 2, 3);
      const b = (4, 5, 6);
      expect(
        ColorUtils.rgbSquaredDistance(a.$1, a.$2, a.$3, b.$1, b.$2, b.$3),
        ColorUtils.rgbSquaredDistance(b.$1, b.$2, b.$3, a.$1, a.$2, a.$3),
      );
    });
  });

  group('ColorUtils.isLight', () {
    test('white is light', () {
      expect(ColorUtils.isLight(Colors.white), isTrue);
    });

    test('black is not light', () {
      expect(ColorUtils.isLight(Colors.black), isFalse);
    });
  });

  group('ColorUtils.rainbowAt', () {
    test('endpoints are stable', () {
      expect(ColorUtils.rainbowAt(0.0), isA<Color>());
      expect(ColorUtils.rainbowAt(1.0), isA<Color>());
    });

    test('mid-range differs from start', () {
      expect(ColorUtils.rainbowAt(0.5), isNot(equals(ColorUtils.rainbowAt(0.0))));
    });

    test('clamps out-of-range t', () {
      expect(ColorUtils.rainbowAt(-1.0), equals(ColorUtils.rainbowAt(0.0)));
      expect(ColorUtils.rainbowAt(2.0), equals(ColorUtils.rainbowAt(1.0)));
    });
  });
}

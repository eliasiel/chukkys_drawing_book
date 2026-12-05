import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/rainbow_trail.dart';

void main() {
  group('RainbowTrailPaint.colorAtPathDistance', () {
    test('zero distance returns a spectrum color', () {
      expect(RainbowTrailPaint.colorAtPathDistance(0), isA<Color>());
    });

    test('one full cycle returns to same hue band', () {
      final start = RainbowTrailPaint.colorAtPathDistance(0);
      final end = RainbowTrailPaint.colorAtPathDistance(
        RainbowTrailConfig.cycleLengthPx,
      );
      expect(end, equals(start));
    });

    test('mid-cycle differs from start', () {
      final start = RainbowTrailPaint.colorAtPathDistance(0);
      final mid = RainbowTrailPaint.colorAtPathDistance(
        RainbowTrailConfig.cycleLengthPx * 0.5,
      );
      expect(mid, isNot(equals(start)));
    });
  });

  group('RainbowTrailPaint.colorAtDistanceRange', () {
    test('t=0 matches start distance color', () {
      const start = 10.0;
      const end = 50.0;
      expect(
        RainbowTrailPaint.colorAtDistanceRange(start, end, 0),
        RainbowTrailPaint.colorAtPathDistance(start),
      );
    });

    test('t=1 matches end distance color', () {
      const start = 10.0;
      const end = 50.0;
      expect(
        RainbowTrailPaint.colorAtDistanceRange(start, end, 1),
        RainbowTrailPaint.colorAtPathDistance(end),
      );
    });
  });
}

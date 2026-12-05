import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/drawing/services/rainbow_trail_sampler.dart';

void main() {
  group('RainbowTrailSampler', () {
    test('first sample seeds one point', () {
      final sampler = RainbowTrailSampler();
      final out = sampler.extend([], const Offset(10, 20));
      expect(out, hasLength(1));
      expect(out.first, const Offset(10, 20));
    });

    test('interpolates along a long segment', () {
      final sampler = RainbowTrailSampler();
      final points = <Offset>[];
      points.addAll(sampler.extend(points, Offset.zero));
      final added = sampler.extend(points, const Offset(100, 0));
      expect(added.length, greaterThan(5));
      for (final p in added) {
        expect(p.dx, greaterThan(0));
        expect(p.dx, lessThanOrEqualTo(100));
        expect(p.dy, closeTo(0, 1.0));
      }
    });

    test('tiny move adds at most one point', () {
      final sampler = RainbowTrailSampler();
      final points = <Offset>[];
      points.addAll(sampler.extend(points, Offset.zero));
      final added = sampler.extend(points, const Offset(0.05, 0));
      expect(added.length, lessThanOrEqualTo(1));
    });

    test('reset clears smoothing state', () {
      final sampler = RainbowTrailSampler();
      sampler.extend([], const Offset(50, 50));
      sampler.reset();
      final out = sampler.extend([], const Offset(1, 1));
      expect(out.single, const Offset(1, 1));
    });

    test('rapid long stroke accumulates many points', () {
      final sampler = RainbowTrailSampler();
      final points = <Offset>[];
      for (var i = 1; i <= 200; i++) {
        points.addAll(sampler.extend(points, Offset(i.toDouble(), 0)));
      }
      expect(points.length, greaterThan(50));
    });
  });
}

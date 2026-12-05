import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/stroke.dart';

void main() {
  group('Stroke', () {
    test('points list is mutable and ordered', () {
      final stroke = Stroke(color: Colors.red, width: 4);
      stroke.points.addAll([
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(10, 10),
      ]);
      expect(stroke.points, hasLength(3));
      expect(stroke.points.last, const Offset(10, 10));
    });

    test('shape stroke carries rect and kind', () {
      const rect = Rect.fromLTWH(1, 2, 30, 40);
      final stroke = Stroke(
        color: Colors.blue,
        width: 3,
        simpleShape: SimpleShape.star,
        shapeRect: rect,
      );
      expect(stroke.simpleShape, SimpleShape.star);
      expect(stroke.shapeRect, rect);
      expect(stroke.points, isEmpty);
    });

    test('interior fill color defaults null then updates', () {
      final stroke = Stroke(color: Colors.green, width: 2);
      expect(stroke.interiorFillColor, isNull);
      stroke.interiorFillColor = const Color(0xFFFF00FF);
      expect(stroke.interiorFillColor, const Color(0xFFFF00FF));
    });

    test('large point sequence stays performant enough to append', () {
      final stroke = Stroke(color: Colors.black, width: 1);
      for (var i = 0; i < 10000; i++) {
        stroke.points.add(Offset(i.toDouble(), 0));
      }
      expect(stroke.points.length, 10000);
    });
  });
}

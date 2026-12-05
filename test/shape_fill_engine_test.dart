import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/shape_interior_fill_action.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/stroke.dart';
import 'package:chukkys_drawing_book/features/drawing/services/shape_fill_engine.dart';

void main() {
  test('hitTest returns top-most overlapping outline', () {
    final a = Stroke(
      color: Colors.black,
      width: 4,
      simpleShape: SimpleShape.circle,
      shapeRect: const Rect.fromLTWH(0, 0, 100, 100),
    );
    final b = Stroke(
      color: Colors.black,
      width: 4,
      simpleShape: SimpleShape.circle,
      shapeRect: const Rect.fromLTWH(40, 40, 100, 100),
    );
    final actions = <dynamic>[a, b];
    expect(
      ShapeFillEngine.hitTestTopMostPlacedOutline(actions, const Offset(70, 70)),
      b,
    );
  });

  test('ShapeInteriorFillAction entries are ignored for hit testing', () {
    final stroke = Stroke(
      color: Colors.black,
      width: 4,
      simpleShape: SimpleShape.square,
      shapeRect: const Rect.fromLTWH(10, 10, 80, 80),
    );
    final actions = <dynamic>[
      stroke,
      ShapeInteriorFillAction(
        stroke: stroke,
        previousInterior: null,
        newInterior: Colors.red,
      ),
    ];
    expect(
      ShapeFillEngine.hitTestTopMostPlacedOutline(actions, const Offset(50, 50)),
      same(stroke),
    );
  });

  test('glyph outline hitTest', () {
    final g = Stroke(
      color: Colors.black,
      width: 4,
      simpleShape: SimpleShape.glyph,
      shapeGlyph: 'O',
      shapeRect: const Rect.fromLTWH(0, 0, 100, 100),
    );
    expect(
      ShapeFillEngine.hitTestTopMostPlacedOutline([g], const Offset(50, 50)),
      g,
    );
  });
}

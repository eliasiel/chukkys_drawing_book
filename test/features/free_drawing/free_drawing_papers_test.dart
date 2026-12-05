import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';

void main() {
  group('FreeDrawingPapers', () {
    test('all ids are unique', () {
      final ids = FreeDrawingPapers.all.map((p) => p.id).toSet();
      expect(ids.length, FreeDrawingPapers.all.length);
    });

    test('labels and colors are defined', () {
      for (final p in FreeDrawingPapers.all) {
        expect(p.label, isNotEmpty);
        expect(p.color.a, greaterThan(0));
        expect(p.canvasColor.a, 1.0);
      }
    });

    test('black canvas is opaque black', () {
      expect(FreeDrawingPapers.black.canvasColor, const Color(0xFF000000));
      expect(FreeDrawingPapers.black.canvasColor.a, 1.0);
    });
  });
}

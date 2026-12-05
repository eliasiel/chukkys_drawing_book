import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/free_drawing/paper_color_label.dart';

void main() {
  group('labelColorForPaper', () {
    test('white paper uses dark gray label', () {
      expect(
        labelColorForPaper(const Color(0xFFFFFFFF)),
        const Color(0xFF37474F),
      );
    });

    test('black paper uses white label', () {
      expect(labelColorForPaper(const Color(0xFF000000)), Colors.white);
    });

    test('mid blue paper uses darker blue label', () {
      const paper = Color(0xFF2196F3);
      final label = labelColorForPaper(paper);
      expect(label.computeLuminance(), lessThan(paper.computeLuminance()));
    });
  });
}

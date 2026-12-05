import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/drawing_themes.dart';

void main() {
  group('DrawingThemes', () {
    test('all themes have unique ids', () {
      final ids = DrawingThemes.all.map((t) => t.id).toSet();
      expect(ids.length, DrawingThemes.all.length);
    });

    test('each theme has images and background', () {
      for (final t in DrawingThemes.all) {
        expect(t.images, isNotEmpty, reason: t.id);
        expect(t.imageSelectBackground, startsWith('assets/'));
        expect(t.previewImage, isNotEmpty);
      }
    });
  });
}

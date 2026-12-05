import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/app_strings.dart';

void main() {
  group('AppStrings', () {
    test('app name is non-empty', () {
      expect(AppStrings.appName, isNotEmpty);
    });

    test('mode and free-drawing labels are non-empty', () {
      expect(AppStrings.modeSelectTitle, isNotEmpty);
      expect(AppStrings.modeThemedLabel, isNotEmpty);
      expect(AppStrings.modeFreeLabel, isNotEmpty);
      expect(AppStrings.freeCanvasTitle, isNotEmpty);
    });

    test('pick picture and start strings are non-empty', () {
      expect(AppStrings.pickPicture, isNotEmpty);
      expect(AppStrings.startButton, isNotEmpty);
    });
  });
}

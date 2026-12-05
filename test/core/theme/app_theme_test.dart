import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/theme/app_theme.dart';

void main() {
  group('AppTheme', () {
    test('theme uses Material 3 color scheme', () {
      final t = AppTheme.theme;
      expect(t.useMaterial3, isTrue);
      expect(t.colorScheme.primary, isNot(equals(Colors.transparent)));
    });

    test('intro gradient has expected stops', () {
      expect(AppTheme.introGradient.colors.length, greaterThanOrEqualTo(2));
    });

    test('screen gradient has expected stops', () {
      expect(AppTheme.screenGradient.colors.length, greaterThanOrEqualTo(2));
    });
  });
}

import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:chukkys_drawing_book/core/constants/app_strings.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_color_screen.dart';
import 'package:chukkys_drawing_book/services/audio_service.dart';

import '../../support/mock_audio_service.dart';

void main() {
  late MockAudioService audio;

  setUpAll(() {
    registerFallbackValue(0.4);
  });

  setUp(() {
    audio = MockAudioService();
    when(() => audio.playIntroMenuForNavigationLayer(volume: any(named: 'volume')))
        .thenAnswer((_) async {});
    when(() => audio.playMenuUiTap()).thenAnswer((_) {});
    when(() => audio.stop()).thenAnswer((_) async {});
    when(() => audio.playCanvasUiTap()).thenAnswer((_) {});
  });

  testWidgets('FreeDrawingColorScreen builds without layout exceptions',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      Provider<AudioService>.value(
        value: audio,
        child: const MaterialApp(
          home: FreeDrawingColorScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(AppStrings.freeCanvasTitle), findsOneWidget);
    expect(find.byType(CarouselSlider), findsOneWidget);
  });
}

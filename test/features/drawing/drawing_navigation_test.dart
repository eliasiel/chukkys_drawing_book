import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:chukkys_drawing_book/data/saved_drawings_store.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/fill_action.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/drawing_screen.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/widgets/drawing_canvas.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/widgets/right_toolbar.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';
import 'package:chukkys_drawing_book/services/audio_service.dart';
import '../../support/mock_audio_service.dart';

/// Native image rendering/decoding does not finish on Flutter's fake clock.
/// Poll an observable outcome with a bounded timeout, not pumpAndSettle on
/// a screen that contains repeating animations.
Future<void> until(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 150 && !condition(); i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(condition(), isTrue,
      reason: 'Expected drawing operation to complete within 3 seconds');
}

void main() {
  late MockAudioService audio;
  setUp(() {
    SavedDrawingsStore.resetForTest();
    audio = MockAudioService();
    when(() => audio.isMuted).thenReturn(false);
    when(() => audio.play(any(), volume: any(named: 'volume')))
        .thenAnswer((_) async {});
    when(() => audio.playSfx(any(), volume: any(named: 'volume')))
        .thenAnswer((_) async {});
    when(() => audio.playIntroMenuForNavigationLayer())
        .thenAnswer((_) async {});
    when(() => audio.playMenuUiTap()).thenAnswer((_) {});
    when(() => audio.notifyExitedDrawingCanvas()).thenAnswer((_) {});
  });

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(Provider<AudioService>.value(
        value: audio,
        child: MaterialApp(
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const DrawingScreen.free(
                                    paper: FreeDrawingPapers.pink))),
                        child: const Text('Open pink paper')))))));
  }

  Future<void> enter(WidgetTester tester) async {
    await tester.tap(find.text('Open pink paper'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  DrawingController controller(WidgetTester tester) =>
      tester.element(find.byType(RightToolbar)).read<DrawingController>();
  Future<void> leave(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await until(tester, () => find.byType(DrawingScreen).evaluate().isEmpty);
  }

  testWidgets(
      'real pencil drag saves on Back and restores visible red ink on reopen',
      (tester) async {
    await mount(tester);
    await enter(tester);
    controller(tester).selectColor(Colors.red);
    await tester.pump();
    await tester.drag(find.byType(DrawingCanvas), const Offset(70, 0));
    await until(tester,
        () => controller(tester).actions.whereType<FillAction>().isNotEmpty);
    await leave(tester);
    final key = FreeDrawingSaveKeys.primary('pink');
    expect(SavedDrawingsStore.getThumb(key), isNotNull);
    final saved = SavedDrawingsStore.getState(key)!;
    final redPixels = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(saved);
      final image = (await codec.getNextFrame()).image;
      try {
        final data =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List();
        var red = 0;
        for (var i = 0; i < data.length; i += 4) {
          if (data[i] > 200 &&
              data[i + 1] < 80 &&
              data[i + 2] < 80 &&
              data[i + 3] > 200) {
            red++;
          }
        }
        return red;
      } finally {
        codec.dispose();
        image.dispose();
      }
    });
    expect(redPixels, greaterThan(50));
    await enter(tester);
    await until(tester, () => controller(tester).actions.isNotEmpty);
    expect(controller(tester).actions.single, isA<FillAction>());
    await leave(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('two rapid Back requests exit once and retain the gallery route',
      (tester) async {
    await mount(tester);
    await enter(tester);
    await tester.binding.handlePopRoute();
    await tester.binding.handlePopRoute();
    await until(tester, () => find.byType(DrawingScreen).evaluate().isEmpty);
    expect(find.text('Open pink paper'), findsOneWidget);
    verify(() => audio.notifyExitedDrawingCanvas()).called(1);
    verify(() => audio.playIntroMenuForNavigationLayer()).called(1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'visiting blank pink paper does not overwrite the blue paper save',
      (tester) async {
    final blueKey = FreeDrawingSaveKeys.primary('blue');
    await SavedDrawingsStore.save(blueKey,
        thumb: Uint8List.fromList([1]), state: Uint8List.fromList([2, 3]));
    await mount(tester);
    await enter(tester);
    await leave(tester);
    expect(SavedDrawingsStore.getState(blueKey), [2, 3]);
    expect(
        SavedDrawingsStore.has(FreeDrawingSaveKeys.primary('pink')), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'backgrounding during Clear commits the deletion before animation finishes',
      (tester) async {
    await mount(tester);
    await enter(tester);
    final ctrl = controller(tester);
    ctrl.addAction(ctrl.createStroke()
      ..points.addAll([const Offset(10, 10), const Offset(80, 80)]));
    final key = FreeDrawingSaveKeys.primary('pink');
    await SavedDrawingsStore.save(key,
        thumb: Uint8List.fromList([1]), state: Uint8List.fromList([2]));
    tester.widget<RightToolbar>(find.byType(RightToolbar)).onClear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(ctrl.actions, isEmpty);
    expect(SavedDrawingsStore.getState(key), isNull);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    await leave(tester);
    expect(SavedDrawingsStore.getState(key), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}


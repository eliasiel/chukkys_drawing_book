import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:chukkys_drawing_book/data/saved_drawings_store.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/tool.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/widgets/drawing_canvas.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/drawing_screen.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/widgets/right_toolbar.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';
import 'package:chukkys_drawing_book/services/audio_service.dart';
import '../../support/mock_audio_service.dart';

void main() {
  late MockAudioService audio;
  var muted = true;
  setUp(() {
    SavedDrawingsStore.resetForTest();
    audio = MockAudioService();
    muted = true;
    when(() => audio.isMuted).thenAnswer((_) => muted);
    when(() => audio.toggleMute()).thenAnswer((_) async {
      muted = !muted;
    });
    when(() => audio.play(any(), volume: any(named: 'volume')))
        .thenAnswer((_) async {});
    when(() => audio.playIntroMenuForNavigationLayer())
        .thenAnswer((_) async {});
    when(() => audio.playMenuUiTap()).thenAnswer((_) {});
    when(() => audio.notifyExitedDrawingCanvas()).thenAnswer((_) {});
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(Provider<AudioService>.value(
      value: audio,
      child: const MaterialApp(
          home: DrawingScreen.free(paper: FreeDrawingPapers.pink)),
    ));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
  }

  DrawingController controller(WidgetTester tester) =>
      tester.element(find.byType(RightToolbar)).read<DrawingController>();

  Future<void> seed(WidgetTester tester, String key) async {
    final bytes = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
          const Rect.fromLTWH(0, 0, 4, 4), Paint()..color = Colors.red);
      final picture = recorder.endRecording();
      final image = await picture.toImage(4, 4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      return Uint8List.fromList(data!.buffer.asUint8List());
    });
    await SavedDrawingsStore.save(key, thumb: bytes!, state: bytes);
  }

  testWidgets('undo to blank removes the saved drawing on background',
      (tester) async {
    final key = FreeDrawingSaveKeys.primary('pink');
    await seed(tester, key);
    await open(tester);
    expect(controller(tester).actions, hasLength(1));
    tester.widget<RightToolbar>(find.byType(RightToolbar)).onUndo();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(SavedDrawingsStore.getState(key), isNull);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('clear removes restored legacy artwork', (tester) async {
    final legacy =
        FreeDrawingSaveKeys.legacyKeys(FreeDrawingPapers.pink).single;
    await seed(tester, legacy);
    await open(tester);
    expect(controller(tester).actions, hasLength(1));
    tester.widget<RightToolbar>(find.byType(RightToolbar)).onClear();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(controller(tester).actions, isEmpty);
    expect(FreeDrawingSaveKeys.loadState(FreeDrawingPapers.pink), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('music icon starts from global mute state and follows toggle',
      (tester) async {
    await open(tester);
    expect(controller(tester).musicMuted, isTrue);
    tester.widget<RightToolbar>(find.byType(RightToolbar)).onToggleMusic();
    await tester.pump();
    expect(muted, isFalse);
    expect(controller(tester).musicMuted, isFalse);
    await tester.pumpWidget(const SizedBox());
  });
  for (final leave in [false, true]) {
    testWidgets('pending fill is discarded on ${leave ? "dispose" : "clear"}',
        (tester) async {
      await open(tester);
      final ctrl = controller(tester);
      ctrl.selectTool(Tool.fill);
      await tester.pump();
      final gesture = tester.widget<GestureDetector>(find.descendant(
          of: find.byType(DrawingCanvas),
          matching: find.byType(GestureDetector)));
      gesture.onScaleStart!(
          ScaleStartDetails(localFocalPoint: const Offset(100, 100)));
      gesture.onScaleEnd!(ScaleEndDetails());
      expect(ctrl.isFilling, isTrue);
      if (leave) {
        await tester.pumpWidget(const SizedBox());
      } else {
        tester.widget<RightToolbar>(find.byType(RightToolbar)).onClear();
        await tester.pump();
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(seconds: 1));
      expect(ctrl.actions, isEmpty);
      expect(tester.takeException(), isNull);
      if (!leave) {
        expect(ctrl.isFilling, isFalse);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}

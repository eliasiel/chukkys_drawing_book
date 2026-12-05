import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/stroke.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/tool.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/fill_action.dart';
import 'package:chukkys_drawing_book/features/drawing/presentation/widgets/drawing_painter.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';

Future<ui.Image> render(List<dynamic> actions) async {
  final recorder = ui.PictureRecorder();
  DrawingPainter(actions: actions)
      .paint(Canvas(recorder), const Size(100, 100));
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(100, 100);
  } finally {
    picture.dispose();
  }
}

Future<Uint8List> pixels(List<dynamic> actions) async {
  final image = await render(actions);
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
  } finally {
    image.dispose();
  }
}

Color at(Uint8List data, int x, int y) {
  final i = (y * 100 + x) * 4;
  return Color.fromARGB(data[i + 3], data[i], data[i + 1], data[i + 2]);
}

Stroke line(Color color, Offset a, Offset b, {double width = 12}) =>
    Stroke(color: color, width: width)..points.addAll([a, b]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final paper in FreeDrawingPapers.all) {
    test('eraser restores ${paper.id} paper while preserving neighboring ink',
        () async {
      final ctrl = DrawingController();
      addTearDown(ctrl.dispose);
      ctrl.setSessionBaseColor(paper.canvasColor);
      ctrl.selectTool(Tool.eraser);
      final eraser = ctrl.createStroke()
        ..points.addAll([const Offset(50, 25), const Offset(50, 75)]);
      final data = await pixels([
        line(
            const Color(0xFFF44336), const Offset(5, 50), const Offset(95, 50)),
        eraser
      ]);
      expect(at(data, 50, 50), paper.canvasColor);
      expect(at(data, 15, 50), const Color(0xFFF44336));
      expect(at(data, 85, 50), const Color(0xFFF44336));
      expect(at(data, 5, 5).a, 0);
    });
  }

  test('shape fill undo removes interior pixels but retains the outline',
      () async {
    final ctrl = DrawingController();
    addTearDown(ctrl.dispose);
    ctrl.selectColor(Colors.black);
    final shape = ctrl.createShapeStroke(
        const Rect.fromLTWH(20, 20, 60, 60), SimpleShape.square);
    ctrl.addAction(shape);
    ctrl.applyShapeInteriorFill(shape, const Color(0xFFF44336));
    final filled = await pixels(ctrl.actions);
    expect(at(filled, 50, 50), const Color(0xFFF44336));
    expect(at(filled, 20, 50), Colors.black);
    expect(at(filled, 5, 5).a, 0);
    ctrl.undo();
    final undone = await pixels(ctrl.actions);
    expect(at(undone, 50, 50).a, 0);
    expect(at(undone, 20, 50), Colors.black);
  });

  test('crossing strokes honor draw order and undo reveals earlier ink',
      () async {
    final ctrl = DrawingController();
    addTearDown(ctrl.dispose);
    ctrl.addAction(line(
        const Color(0xFFF44336), const Offset(10, 50), const Offset(90, 50)));
    ctrl.addAction(line(
        const Color(0xFF2196F3), const Offset(50, 10), const Offset(50, 90)));
    expect(at(await pixels(ctrl.actions), 50, 50), const Color(0xFF2196F3));
    ctrl.undo();
    expect(at(await pixels(ctrl.actions), 50, 50), const Color(0xFFF44336));
  });

  test('PNG save and restored FillAction preserve ink and transparent paper',
      () async {
    final original = await render([
      line(const Color(0xFFF44336), const Offset(10, 50), const Offset(90, 50))
    ]);
    final png = await original.toByteData(format: ui.ImageByteFormat.png);
    final codec = await ui.instantiateImageCodec(png!.buffer.asUint8List());
    final restored = (await codec.getNextFrame()).image;
    try {
      final before =
          await original.toByteData(format: ui.ImageByteFormat.rawRgba);
      final after = await pixels([FillAction(snapshot: restored)]);
      expect(after, orderedEquals(before!.buffer.asUint8List()));
      expect(at(after, 5, 5).a, 0);
    } finally {
      original.dispose();
      restored.dispose();
      codec.dispose();
    }
  });

  test(
      'new ink stays above a restored drawing and undo reveals the restored image',
      () async {
    final image = await render([
      line(const Color(0xFFF44336), const Offset(10, 50), const Offset(90, 50))
    ]);
    final ctrl = DrawingController();
    try {
      ctrl.restoreFromFillAction(FillAction(snapshot: image));
      ctrl.addAction(line(
          const Color(0xFF2196F3), const Offset(50, 10), const Offset(50, 90)));
      expect(at(await pixels(ctrl.actions), 50, 50), const Color(0xFF2196F3));
      ctrl.undo();
      expect(at(await pixels(ctrl.actions), 50, 50), const Color(0xFFF44336));
    } finally {
      ctrl.dispose();
      image.dispose();
    }
  });

  test('rainbow trail renders different hues along one stroke', () async {
    final stroke =
        Stroke(color: const Color(0xFFF44336), width: 12, isRainbowTrail: true)
          ..points.addAll([const Offset(10, 50), const Offset(90, 50)]);
    final data = await pixels([stroke]);
    final first = at(data, 20, 50);
    final last = at(data, 80, 50);
    expect(first.a, greaterThan(0.9));
    expect(last.a, greaterThan(0.9));
    expect(first, isNot(last));
    expect(at(data, 50, 5).a, 0);
  });
}

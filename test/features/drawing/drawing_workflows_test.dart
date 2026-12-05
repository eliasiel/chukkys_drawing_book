import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/app_colors.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/stroke.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/tool.dart';
import 'package:chukkys_drawing_book/features/drawing/services/fill_controller.dart';

void main() {
  late DrawingController ctrl;
  setUp(() => ctrl = DrawingController(random: math.Random(123)));
  tearDown(() => ctrl.dispose());
  Stroke shape(SimpleShape kind, Rect bounds) {
    final stroke = ctrl.createShapeStroke(bounds, kind);
    ctrl.addAction(stroke);
    return stroke;
  }

  VectorFillAttempt fill(Color color,
          {Offset point = const Offset(50, 50), bool pattern = false}) =>
      FillController.tryApplyVectorPlacedShapeFill(
          controller: ctrl,
          canvasPoint: point,
          fillColor: color,
          isPatternFill: pattern);

  test(
      'recoloring a shape can be undone one color at a time then remove the outline',
      () {
    final outline =
        shape(SimpleShape.square, const Rect.fromLTWH(10, 10, 80, 80));
    ctrl.selectTool(Tool.fill);
    expect(fill(Colors.red), VectorFillAttempt.applied);
    expect(fill(Colors.blue), VectorFillAttempt.applied);
    ctrl.undo();
    expect(outline.interiorFillColor, Colors.red);
    ctrl.undo();
    expect(outline.interiorFillColor, isNull);
    expect(ctrl.actions, [outline]);
    ctrl.undo();
    expect(ctrl.actions, isEmpty);
  });

  test('repeated same-color bucket taps do not consume undo steps', () {
    final outline =
        shape(SimpleShape.circle, const Rect.fromLTWH(10, 10, 80, 80));
    ctrl.selectTool(Tool.fill);
    fill(Colors.red);
    for (var i = 0; i < 10; i++) {
      expect(fill(Colors.red), VectorFillAttempt.unchanged);
    }
    expect(ctrl.actions, hasLength(2));
    ctrl.undo();
    expect(outline.interiorFillColor, isNull);
  });

  test('overlapping shapes fill the upper shape; undo preserves the lower fill',
      () {
    final lower =
        shape(SimpleShape.square, const Rect.fromLTWH(0, 0, 100, 100));
    ctrl.selectTool(Tool.fill);
    fill(Colors.yellow);
    final upper =
        shape(SimpleShape.circle, const Rect.fromLTWH(25, 25, 50, 50));
    fill(Colors.blue);
    expect(lower.interiorFillColor, Colors.yellow);
    expect(upper.interiorFillColor, Colors.blue);
    ctrl.undo();
    expect(upper.interiorFillColor, isNull);
    expect(lower.interiorFillColor, Colors.yellow);
  });

  test(
      'tap in circle bounding-box corner falls back without changing its interior',
      () {
    final outline =
        shape(SimpleShape.circle, const Rect.fromLTWH(10, 10, 80, 80));
    ctrl.selectTool(Tool.fill);
    expect(fill(Colors.red, point: const Offset(12, 12)),
        VectorFillAttempt.notApplicable);
    expect(outline.interiorFillColor, isNull);
    expect(ctrl.actions, [outline]);
  });

  test(
      'pattern bucket and drawing tools do not accidentally apply solid vector fills',
      () {
    final outline =
        shape(SimpleShape.square, const Rect.fromLTWH(10, 10, 80, 80));
    ctrl.selectTool(Tool.fill);
    expect(fill(Colors.red, pattern: true), VectorFillAttempt.notApplicable);
    ctrl.selectTool(Tool.pencil);
    expect(fill(Colors.red), VectorFillAttempt.notApplicable);
    expect(outline.interiorFillColor, isNull);
    expect(ctrl.actions, hasLength(1));
  });

  test('pencil brush and eraser remember independent sizes across switching',
      () {
    ctrl.selectTool(Tool.pencil);
    ctrl.adjustBrushSize(0.5);
    final pencil = ctrl.brushWidth;
    ctrl.selectTool(Tool.brush);
    ctrl.adjustBrushSize(-0.5);
    final brush = ctrl.brushWidth;
    ctrl.selectTool(Tool.eraser);
    ctrl.adjustBrushSize(1);
    final eraser = ctrl.brushWidth;
    for (var i = 0; i < 3; i++) {
      ctrl.selectTool(Tool.pencil);
      expect(ctrl.brushWidth, pencil);
      ctrl.selectTool(Tool.brush);
      expect(ctrl.brushWidth, brush);
      ctrl.selectTool(Tool.eraser);
      expect(ctrl.brushWidth, eraser);
    }
  });

  test(
      'shape to letter to sticker workflow leaves only the selected placement active',
      () {
    ctrl.confirmShapeChoice(SimpleShape.heart);
    ctrl.openGlyphPickerStrip();
    expect(ctrl.shapePlacementKind, isNull);
    expect(ctrl.shapeGlyphStripPickingOnly, isTrue);
    ctrl.confirmGlyphChoice('B');
    ctrl.selectTool(Tool.stamps);
    ctrl.selectStickerIndex(1);
    expect(ctrl.isShapeModeActive, isFalse);
    expect(ctrl.selectedTool, Tool.stamps);
    expect(ctrl.selectedStickerIndex, 1);
    expect(ctrl.createStroke().isStampStroke, isTrue);
  });

  test(
      'selecting a solid color stops random and rainbow modes for later strokes',
      () {
    ctrl.selectTool(Tool.patterns);
    ctrl.setRandomColorMode(true);
    ctrl.selectColor(Colors.teal);
    for (var i = 0; i < 10; i++) {
      ctrl.rollRandomColorIfMode();
      final stroke = ctrl.createStroke();
      expect(stroke.color, Colors.teal);
      expect(stroke.pattern, isNull);
      expect(stroke.isRainbowTrail, isFalse);
    }
    expect(ctrl.randomColorMode, isFalse);
  });

  test(
      'random drawing produces palette colors without recoloring completed strokes',
      () {
    ctrl.setRandomColorMode(true);
    final completed = ctrl.createStroke();
    ctrl.addAction(completed);
    final original = completed.color;
    final colors = <Color>{};
    for (var i = 0; i < 40; i++) {
      ctrl.rollRandomColorIfMode();
      final color = ctrl.createStroke().color;
      expect(AppColors.palette, contains(color));
      colors.add(color);
    }
    expect(colors.length, greaterThan(1));
    expect(completed.color, original);
  });

  test('late stroke baking after undo or clear cannot resurrect artwork', () {
    for (final clear in [false, true]) {
      final stroke = ctrl.createStroke();
      ctrl.addAction(stroke);
      if (clear) {
        ctrl.clear();
      } else {
        ctrl.undo();
      }
      ctrl.replaceAction(stroke, Stroke(color: Colors.blue, width: 4));
      expect(ctrl.actions, isEmpty);
    }
  });

  test('canceling an old interrupted stroke does not delete a newer shape', () {
    final old = ctrl.createStroke();
    ctrl.addAction(old);
    final newer = shape(SimpleShape.star, const Rect.fromLTWH(10, 10, 60, 60));
    ctrl.abandonStrokeIfLast(old);
    expect(ctrl.actions, [old, newer]);
  });
}

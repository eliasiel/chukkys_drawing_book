import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/app_colors.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/stroke.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/tool.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';

/// Simulates canvas drag samples appended to a stroke.
void appendSamples(Stroke stroke, Iterable<Offset> samples) {
  stroke.points.addAll(samples);
}

void main() {
  group('DrawingController — strokes', () {
    late DrawingController ctrl;

    setUp(() {
      ctrl = DrawingController();
    });

    test('createStroke uses selected color and width for pencil', () {
      ctrl.selectColor(Colors.blue);
      ctrl.selectTool(Tool.pencil);
      final stroke = ctrl.createStroke();
      expect(stroke.color, Colors.blue);
      expect(stroke.width, 8.0);
      expect(stroke.isEraser, isFalse);
      expect(stroke.isRainbowTrail, isFalse);
    });

    test('eraser uses session base color when set', () {
      ctrl.setSessionBaseColor(Colors.black);
      ctrl.selectTool(Tool.eraser);
      expect(ctrl.createStroke().color, Colors.black);
    });

    test('eraser defaults to white without session base', () {
      ctrl.selectTool(Tool.eraser);
      expect(ctrl.createStroke().color, Colors.white);
    });

    test('patterns tool sets gradient pattern on stroke', () {
      ctrl.selectTool(Tool.patterns);
      final stroke = ctrl.createStroke();
      expect(stroke.pattern, isNotNull);
      expect(stroke.isGlow, isFalse);
    });

    test('rainbow trail flag on stroke', () {
      ctrl.selectTool(Tool.rainbowTrail);
      expect(ctrl.createStroke().isRainbowTrail, isTrue);
    });

    test('glow tool sets isGlow', () {
      ctrl.selectTool(Tool.glow);
      expect(ctrl.createStroke().isGlow, isTrue);
    });

    test('stamp and spray flags', () {
      ctrl.selectTool(Tool.stamps);
      expect(ctrl.createStroke().isStampStroke, isTrue);
      ctrl.selectTool(Tool.spray);
      expect(ctrl.createStroke().isSprayTrail, isTrue);
    });

    test('accumulated points on stroke via addAction', () {
      ctrl.selectTool(Tool.pencil);
      final stroke = ctrl.createStroke();
      appendSamples(stroke, [
        const Offset(0, 0),
        const Offset(5, 0),
        const Offset(10, 5),
      ]);
      ctrl.addAction(stroke);
      expect(ctrl.actions, hasLength(1));
      expect((ctrl.actions.single as Stroke).points, hasLength(3));
    });
  });

  group('DrawingController — history', () {
    test('clear removes all actions', () {
      final ctrl = DrawingController();
      ctrl.addAction(Stroke(color: Colors.red, width: 1));
      ctrl.clear();
      expect(ctrl.actions, isEmpty);
    });

    test('undo removes last stroke', () {
      final ctrl = DrawingController();
      final s1 = Stroke(color: Colors.red, width: 1);
      final s2 = Stroke(color: Colors.green, width: 1);
      ctrl.addAction(s1);
      ctrl.addAction(s2);
      ctrl.undo();
      expect(ctrl.actions, [s1]);
    });

    test('replaceAction swaps in place', () {
      final ctrl = DrawingController();
      final old = Stroke(color: Colors.red, width: 1);
      final neu = Stroke(color: Colors.blue, width: 2);
      ctrl.addAction(old);
      ctrl.replaceAction(old, neu);
      expect(ctrl.actions.single, same(neu));
    });

    test('replaceAction no-ops when missing', () {
      final ctrl = DrawingController();
      final a = Stroke(color: Colors.red, width: 1);
      final b = Stroke(color: Colors.blue, width: 1);
      ctrl.addAction(a);
      ctrl.replaceAction(b, a);
      expect(ctrl.actions.single, same(a));
    });

    test('abandonStrokeIfLast removes only matching tail', () {
      final ctrl = DrawingController();
      final s1 = Stroke(color: Colors.red, width: 1);
      final s2 = Stroke(color: Colors.green, width: 1);
      ctrl.addAction(s1);
      ctrl.addAction(s2);
      ctrl.abandonStrokeIfLast(s2);
      expect(ctrl.actions, [s1]);
      ctrl.abandonStrokeIfLast(s1);
      expect(ctrl.actions, isEmpty);
    });

    test('undo restores shape interior fill', () {
      final ctrl = DrawingController();
      final outline = Stroke(
        color: Colors.black,
        width: 2,
        simpleShape: SimpleShape.circle,
        shapeRect: const Rect.fromLTWH(0, 0, 50, 50),
      );
      ctrl.applyShapeInteriorFill(outline, Colors.yellow);
      expect(outline.interiorFillColor, Colors.yellow);
      ctrl.undo();
      expect(outline.interiorFillColor, isNull);
      expect(ctrl.actions, isEmpty);
    });
  });

  group('DrawingController — tools and colors', () {
    test('selectTool patterns enables rainbow flag', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.patterns);
      expect(ctrl.isRainbow, isTrue);
      ctrl.selectTool(Tool.pencil);
      expect(ctrl.isRainbow, isFalse);
    });

    test('crayon maps to brush', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.crayon);
      expect(ctrl.selectedTool, Tool.brush);
    });

    test('selectColor exits patterns and rainbow trail', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.rainbowTrail);
      ctrl.selectColor(Colors.purple);
      expect(ctrl.selectedTool, Tool.pencil);
      expect(ctrl.selectedColor, Colors.purple);
      expect(ctrl.isRainbow, isFalse);
    });

    test('adjustBrushSize clamps to 0.5–2.5', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.brush);
      for (var i = 0; i < 20; i++) {
        ctrl.adjustBrushSize(1.0);
      }
      expect(ctrl.brushSizeMultiplier, 2.5);
      for (var i = 0; i < 20; i++) {
        ctrl.adjustBrushSize(-1.0);
      }
      expect(ctrl.brushSizeMultiplier, 0.5);
    });

    test('stamps ignore brush size adjustment', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.stamps);
      final before = ctrl.brushSizeMultiplier;
      ctrl.adjustBrushSize(0.5);
      expect(ctrl.brushSizeMultiplier, before);
    });

    test('selectStickerIndex ignores out of range', () {
      final ctrl = DrawingController();
      ctrl.selectStickerIndex(0);
      final ok = ctrl.selectedStickerIndex;
      ctrl.selectStickerIndex(-1);
      ctrl.selectStickerIndex(99999);
      expect(ctrl.selectedStickerIndex, ok);
    });
  });

  group('DrawingController — random color', () {
    test('seeded random picks palette color when enabled', () {
      final ctrl = DrawingController(random: math.Random(42));
      ctrl.setRandomColorMode(true);
      final first = ctrl.selectedColor;
      expect(AppColors.palette, contains(first));
      ctrl.rollRandomColorIfMode();
      expect(AppColors.palette, contains(ctrl.selectedColor));
    });

    test('rollRandomColorIfMode no-ops when disabled', () {
      final ctrl = DrawingController(random: math.Random(1));
      ctrl.selectColor(Colors.teal);
      ctrl.rollRandomColorIfMode();
      expect(ctrl.selectedColor, Colors.teal);
    });
  });

  group('DrawingController — shape and glyph placement', () {
    test('enterShapePlacementPicker shows strip only', () {
      final ctrl = DrawingController();
      ctrl.enterShapePlacementPicker();
      expect(ctrl.shapePickerStripVisible, isTrue);
      expect(ctrl.shapePlacementKind, isNull);
      expect(ctrl.isShapeModeActive, isTrue);
      expect(ctrl.shapeGlyphStripPickingOnly, isTrue);
    });

    test('confirmShapeChoice locks shape kind and hides strip', () {
      final ctrl = DrawingController();
      ctrl.enterShapePlacementPicker();
      ctrl.confirmShapeChoice(SimpleShape.heart);
      expect(ctrl.shapePlacementKind, SimpleShape.heart);
      expect(ctrl.selectedTool, Tool.pencil);
      expect(ctrl.shapePickerStripVisible, isFalse);
      expect(ctrl.shapeGlyphStripPickingOnly, isFalse);
    });

    test('collapseShapePickerStrip hides strip but keeps shape', () {
      final ctrl = DrawingController();
      ctrl.enterShapePlacementPicker();
      ctrl.confirmShapeChoice(SimpleShape.circle);
      ctrl.collapseShapePickerStrip();
      expect(ctrl.shapePickerStripVisible, isFalse);
      expect(ctrl.shapePlacementKind, SimpleShape.circle);
      expect(ctrl.isShapeModeActive, isTrue);
    });

    test('openShapePickerStrip resetPlacement false reopens thumbnails', () {
      final ctrl = DrawingController();
      ctrl.enterShapePlacementPicker();
      ctrl.confirmShapeChoice(SimpleShape.star);
      ctrl.collapseShapePickerStrip();
      ctrl.openShapePickerStrip(resetPlacement: false);
      expect(ctrl.shapePickerStripVisible, isTrue);
      expect(ctrl.shapePlacementKind, SimpleShape.star);
    });

    test('selectStickerIndex collapses sticker strip when stamps active', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.stamps);
      expect(ctrl.stickerPickerStripVisible, isTrue);
      ctrl.selectStickerIndex(1);
      expect(ctrl.selectedStickerIndex, 1);
      expect(ctrl.stickerPickerStripVisible, isFalse);
    });

    test('sticker strip collapse keeps stamps tool', () {
      final ctrl = DrawingController();
      ctrl.selectTool(Tool.stamps);
      expect(ctrl.stickerPickerStripVisible, isTrue);
      ctrl.collapseStickerPickerStrip();
      expect(ctrl.selectedTool, Tool.stamps);
      expect(ctrl.stickerPickerStripVisible, isFalse);
      ctrl.expandStickerPickerStrip();
      expect(ctrl.stickerPickerStripVisible, isTrue);
    });

    test('confirmGlyphChoice uses first character and hides strip', () {
      final ctrl = DrawingController();
      ctrl.enterGlyphPlacementPicker();
      ctrl.confirmGlyphChoice('Z9');
      expect(ctrl.glyphPlacementChar, 'Z');
      expect(ctrl.glyphPickerStripVisible, isFalse);
    });

    test('confirmGlyphChoice ignores empty', () {
      final ctrl = DrawingController();
      ctrl.enterGlyphPlacementPicker();
      ctrl.confirmGlyphChoice('');
      expect(ctrl.glyphPlacementChar, isNull);
    });

    test('selectTool non-pencil exits shape mode', () {
      final ctrl = DrawingController();
      ctrl.confirmShapeChoice(SimpleShape.square);
      ctrl.selectTool(Tool.brush);
      expect(ctrl.isShapeModeActive, isFalse);
    });

    test('setOpenPanel brushes cancels shape picker', () {
      final ctrl = DrawingController();
      ctrl.enterShapePlacementPicker();
      ctrl.setOpenPanel('brushes');
      expect(ctrl.isShapeModeActive, isFalse);
      expect(ctrl.openPanel, 'brushes');
    });

    test('createShapeStroke and createGlyphStroke', () {
      final ctrl = DrawingController();
      ctrl.selectColor(Colors.red);
      const rect = Rect.fromLTWH(0, 0, 80, 80);
      final shape = ctrl.createShapeStroke(rect, SimpleShape.triangle);
      expect(shape.simpleShape, SimpleShape.triangle);
      expect(shape.shapeRect, rect);
      final glyph = ctrl.createGlyphStroke(rect, 'A');
      expect(glyph.simpleShape, SimpleShape.glyph);
      expect(glyph.shapeGlyph, 'A');
    });

    test('collapseGlyphPickerStrip hides strip but keeps character', () {
      final ctrl = DrawingController();
      ctrl.enterGlyphPlacementPicker();
      ctrl.confirmGlyphChoice('M');
      ctrl.collapseGlyphPickerStrip();
      expect(ctrl.glyphPickerStripVisible, isFalse);
      expect(ctrl.glyphPlacementChar, 'M');
      expect(ctrl.isShapeModeActive, isTrue);
    });

    test('exitPlacementModes clears all placement state', () {
      final ctrl = DrawingController();
      ctrl.enterGlyphPlacementPicker();
      ctrl.confirmGlyphChoice('B');
      ctrl.exitPlacementModes();
      expect(ctrl.isShapeModeActive, isFalse);
    });
  });

  group('DrawingController — notify', () {
    test('notifies listeners on selectColor', () {
      final ctrl = DrawingController();
      var count = 0;
      ctrl.addListener(() => count++);
      ctrl.selectColor(Colors.orange);
      expect(count, greaterThan(0));
    });
  });
}

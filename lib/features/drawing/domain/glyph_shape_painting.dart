import 'dart:math' as math;

import 'package:flutter/material.dart';

/// LuckiestGuy text for drag-placed [SimpleShape.glyph] strokes.
abstract final class GlyphShapePainting {
  static const _fontFamily = 'LuckiestGuy';

  /// Fully opaque fill (picker + canvas — avoids washed-out glyphs).
  static Color _opaque(Color c) => c.withValues(alpha: 1.0);

  /// Visual tweak: display caps still read slightly high vs geometric ink bounds.
  static double _opticalNudgeY(Rect r) => 0.062 * r.shortestSide;

  /// Centres using glyph ink bounds + small downward nudge (LuckiestGuy caps).
  static Offset _originCenterInk(Rect r, TextPainter tp, String ch) {
    final boxes = tp.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: ch.length),
    );

    late double inkMidX;
    late double inkMidY;

    if (boxes.isNotEmpty) {
      var minX = double.infinity;
      var maxX = double.negativeInfinity;
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      for (final box in boxes) {
        minX = math.min(minX, box.left);
        maxX = math.max(maxX, box.right);
        minY = math.min(minY, box.top);
        maxY = math.max(maxY, box.bottom);
      }
      inkMidX = (minX + maxX) / 2;
      inkMidY = (minY + maxY) / 2;
    } else {
      inkMidX = tp.width / 2;
      inkMidY = tp.height / 2;
    }

    return Offset(
      r.center.dx - inkMidX,
      r.center.dy - inkMidY + _opticalNudgeY(r),
    );
  }

  /// Even vertical metrics for single-line layout.
  static const TextHeightBehavior pickerTextHeight = TextHeightBehavior(
    applyHeightToFirstAscent: false,
    applyHeightToLastDescent: false,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// No [StrutStyle] — forced strut height skews LuckiestGuy vertically in square thumbs.

  static double _fitFontSize(String ch, Rect r) {
    var fontSize = r.shortestSide * 0.88;
    for (var i = 0; i < 22; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: ch,
          style: TextStyle(
            fontFamily: _fontFamily,
            fontSize: fontSize,
            height: 1.0,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textHeightBehavior: pickerTextHeight,
      )..layout(maxWidth: r.width * 0.94);
      if (tp.width <= r.width * 0.94 && tp.height <= r.height * 0.94) {
        return fontSize;
      }
      fontSize *= 0.9;
    }
    return fontSize;
  }

  /// Solid filled glyph (flood-fill barrier / mask).
  static void paintSolid(Canvas canvas, Rect r, String ch, Color color) {
    if (ch.length != 1) return;
    final fs = _fitFontSize(ch, r);
    final tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontFamily: _fontFamily,
          fontSize: fs,
          height: 1.0,
          color: _opaque(color),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textHeightBehavior: pickerTextHeight,
    )..layout(maxWidth: r.width * 0.94);
    final o = _originCenterInk(r, tp, ch);
    canvas.save();
    canvas.translate(o.dx, o.dy);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  /// Filled glyph centred horizontally and vertically in [r].
  static void paintFill(
    Canvas canvas,
    Rect r,
    String ch,
    Color fillColor, {
    TextHeightBehavior? textHeightBehavior,
  }) {
    if (ch.length != 1) return;
    final fs = _fitFontSize(ch, r);
    final th = textHeightBehavior ?? pickerTextHeight;
    final tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontFamily: _fontFamily,
          fontSize: fs,
          height: 1.0,
          color: _opaque(fillColor),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textHeightBehavior: th,
    )..layout(maxWidth: r.width * 0.94);
    final o = _originCenterInk(r, tp, ch);
    canvas.save();
    canvas.translate(o.dx, o.dy);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  static void paintStroke(
    Canvas canvas,
    Rect r,
    String ch,
    Color color,
    double strokeWidth,
  ) {
    if (ch.length != 1) return;
    final fs = _fitFontSize(ch, r);
    final tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontFamily: _fontFamily,
          fontSize: fs,
          height: 1.0,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth.clamp(1.5, 24.0)
            ..color = _opaque(color)
            ..isAntiAlias = true,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textHeightBehavior: pickerTextHeight,
    )..layout(maxWidth: r.width * 0.94);
    final o = _originCenterInk(r, tp, ch);
    canvas.save();
    canvas.translate(o.dx, o.dy);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  /// Hit test for vector bucket fill (same layout as [paintFill]).
  static bool hitTest(Offset canvasPoint, Rect r, String ch) {
    if (ch.length != 1) return false;
    if (!r.contains(canvasPoint)) return false;
    final fs = _fitFontSize(ch, r);
    final tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontFamily: _fontFamily,
          fontSize: fs,
          height: 1.0,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textHeightBehavior: pickerTextHeight,
    )..layout(maxWidth: r.width * 0.94);
    final o = _originCenterInk(r, tp, ch);
    final local = canvasPoint - o;
    for (final box in tp.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: ch.length),
    )) {
      if (box.toRect().contains(local)) return true;
    }
    return false;
  }
}

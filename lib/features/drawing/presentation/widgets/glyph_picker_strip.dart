import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../services/audio_service.dart';
import '../../domain/glyph_shape_painting.dart';
import '../../drawing_controller.dart';
import 'shape_picker_palette.dart';

/// Letters on the first row; swipe **up** inside the strip to reach the numbers row.
/// Each row scrolls horizontally if it does not fit on screen.
class GlyphPickerStrip extends StatelessWidget {
  final double screenH;

  const GlyphPickerStrip({
    super.key,
    required this.screenH,
  });

  @override
  Widget build(BuildContext context) {
    final thumb = (screenH * 0.118).clamp(72.0, 96.0);
    final rowH = thumb + 26;
    final ctrl = context.watch<DrawingController>();

    return Material(
      color: ShapePickerPalette.stripSurface,
      borderRadius: BorderRadius.circular(28),
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: SizedBox(
          height: rowH,
          child: ListView(
            scrollDirection: Axis.vertical,
            physics: const BouncingScrollPhysics(),
            children: [
              SizedBox(
                height: rowH,
                child: _GlyphRow(
                  chars: ShapePickerPalette.glyphPickerLetters,
                  thumb: thumb,
                  selectedChar: ctrl.glyphPlacementChar,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: rowH,
                child: _GlyphRow(
                  chars: ShapePickerPalette.glyphPickerDigits,
                  thumb: thumb,
                  selectedChar: ctrl.glyphPlacementChar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlyphRow extends StatelessWidget {
  final String chars;
  final double thumb;
  final String? selectedChar;

  const _GlyphRow({
    required this.chars,
    required this.thumb,
    required this.selectedChar,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: chars.length,
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (ctx, i) {
        final ch = chars.substring(i, i + 1);
        final selected = selectedChar == ch;
        final glyphColor = ShapePickerPalette.glyphTileColor(ch);
        return GestureDetector(
          onTap: () {
            ctx.read<AudioService>().playCanvasUiTap();
            ctx.read<DrawingController>().confirmGlyphChoice(ch);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: selected
                  ? ShapePickerPalette.chipSelectedSurface
                  : ShapePickerPalette.chipSurface,
              border: Border.all(
                width: selected ? 2 : 1,
                color: selected
                    ? ShapePickerPalette.chipSelectedBorder
                    : ShapePickerPalette.chipBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                  spreadRadius: 0,
                ),
                if (selected)
                  BoxShadow(
                    color: const Color(0xFF9FA8DA).withValues(alpha: 0.28),
                    blurRadius: 12,
                    spreadRadius: 0,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: CustomPaint(
              size: Size(thumb, thumb),
              painter: _GlyphThumbPainter(
                character: ch,
                glyphColor: glyphColor,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// White rounded plate; centred glyph (fill only).
class _GlyphThumbPainter extends CustomPainter {
  _GlyphThumbPainter({
    required this.character,
    required this.glyphColor,
  });

  final String character;
  final Color glyphColor;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 2.5;
    final r = Rect.fromLTWH(
      inset,
      inset,
      size.width - 2 * inset,
      size.height - 2 * inset,
    );
    final rr = RRect.fromRectAndRadius(
      r,
      Radius.circular(r.shortestSide * 0.14),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );

    GlyphShapePainting.paintFill(canvas, r, character, glyphColor);
  }

  @override
  bool shouldRepaint(covariant _GlyphThumbPainter old) =>
      old.character != character || old.glyphColor != glyphColor;
}

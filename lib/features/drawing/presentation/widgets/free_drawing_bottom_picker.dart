import 'package:flutter/material.dart';

import 'glyph_picker_strip.dart';
import 'picker_strip_entrance.dart';
import 'shape_picker_strip.dart';
import 'sticker_picker_strip.dart';

/// One bottom slot — stickers, letters, or shapes (never stacked).
class FreeDrawingBottomPicker extends StatelessWidget {
  final double screenH;
  final bool stickerVisible;
  final bool glyphVisible;
  final bool shapeVisible;

  const FreeDrawingBottomPicker({
    super.key,
    required this.screenH,
    required this.stickerVisible,
    required this.glyphVisible,
    required this.shapeVisible,
  });

  @override
  Widget build(BuildContext context) {
    final visible = stickerVisible || glyphVisible || shapeVisible;

    final Widget strip;
    if (stickerVisible) {
      strip = StickerPickerStrip(screenH: screenH);
    } else if (glyphVisible) {
      strip = GlyphPickerStrip(screenH: screenH);
    } else if (shapeVisible) {
      strip = ShapePickerStrip(screenH: screenH);
    } else {
      strip = const SizedBox.shrink();
    }

    return PickerStripEntrance(
      visible: visible,
      child: strip,
    );
  }
}

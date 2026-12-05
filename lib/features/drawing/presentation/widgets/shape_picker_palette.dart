import 'package:flutter/material.dart';

/// Soft pastel fills for shape thumbnails — low saturation, playful.
abstract final class ShapePickerPalette {
  /// Outline stroke on thumbnails (muted blue‑grey, readable on pastels).
  static const Color outline = Color(0xFF8FA8BC);

  /// Selected chip surface (very soft lilac‑pink).
  static const Color chipSelectedSurface = Color(0xFFF5F0FF);

  /// Unselected chip surface.
  static const Color chipSurface = Color(0xFFFAFAFA);

  /// Selected chip border / ring (lavender, not harsh).
  static const Color chipSelectedBorder = Color(0xFFC5CAE9);

  /// Unselected chip border.
  static const Color chipBorder = Color(0xFFE8E8EE);

  /// Strip container background.
  static const Color stripSurface = Color(0xFFFCFCFE);

  static const List<Color> _fills = [
    Color(0xFFB8E0FF), // sky
    Color(0xFFFFD6E8), // blush pink
    Color(0xFFC8F7DC), // mint
    Color(0xFFFFF4CC), // butter
    Color(0xFFE8D5FF), // lavender
    Color(0xFFFFE5D9), // peach
    Color(0xFFD4F1F4), // aqua
    Color(0xFFE2F5D5), // soft green
    Color(0xFFF0E6FF), // lilac
    Color(0xFFFFEBE6), // shell
    Color(0xFFCCE8FF), // light blue
    Color(0xFFFFF9D6), // soft yellow
    Color(0xFFE0F2F1), // seafoam
    Color(0xFFFFE0EE), // rose mist
    Color(0xFFDCEEFB), // powder blue
    Color(0xFFE8F5E9), // pale leaf
    Color(0xFFF3E5F5), // pale plum
    Color(0xFFFFF3E0), // cream orange
  ];

  static Color fillForIndex(int index) =>
      _fills[index % _fills.length];

  /// Saturated fills for letter/number tiles + placed glyphs (readable on white).
  static const List<Color> _glyphStrongFills = [
    Color(0xFF1565C0), // blue
    Color(0xFFC2185B), // pink
    Color(0xFF2E7D32), // green
    Color(0xFFF57C00), // orange
    Color(0xFF6A1B9A), // purple
    Color(0xFF00838F), // cyan
    Color(0xFFD84315), // deep orange
    Color(0xFF3949AB), // indigo
    Color(0xFFAD1457), // magenta
    Color(0xFF00695C), // teal
    Color(0xFFF9A825), // amber
    Color(0xFF5E35B1), // deep purple
    Color(0xFFC62828), // red
    Color(0xFF0277BD), // light blue
    Color(0xFF558B2F), // olive
    Color(0xFFEF6C00), // orange deep
    Color(0xFF4527A0), // violet
    Color(0xFF00897B), // teal green
  ];

  /// [GlyphPickerStrip]: letters row, swipe up for digits row.
  static const String glyphPickerLetters =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String glyphPickerDigits = '0123456789';
  static const String glyphPickerChars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// Preview / canvas colour for a glyph character (same index as tile strip).
  static Color glyphTileColor(String ch) {
    final i = glyphPickerChars.indexOf(ch);
    if (i < 0) return _glyphStrongFills[0].withValues(alpha: 1.0);
    return _glyphStrongFills[i % _glyphStrongFills.length].withValues(alpha: 1.0);
  }
}

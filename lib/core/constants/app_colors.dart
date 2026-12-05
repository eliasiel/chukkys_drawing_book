import 'package:flutter/material.dart';

/// Central color palette for the entire app.
abstract final class AppColors {
  // ── Toolbar (right bar behind tools; keep neutral, not wood-brown) ────────
  static const toolbarBackground = Color(0xFFF0F2F5);
  static const defaultDrawColor = Color(0xFFFF0000);

  /// Area behind the colouring SVG (canvas / export fallbacks only).
  static const canvasUnderpaint = Color(0xFFF9E79F);

  // ── Full drawing palette (normal + neon + B&W) ────────────────────────────
  static const List<Color> palette = [
    Color(0xFFFF0000), Color(0xFFE91E63), Color(0xFFFF4081),
    Color(0xFFFF9800), Color(0xFFFFEB3B), Color(0xFFFFF176),
    Color(0xFF8BC34A), Color(0xFF4CAF50), Color(0xFF009688),
    Color(0xFF00BCD4), Color(0xFF2196F3), Color(0xFF3F51B5),
    Color(0xFF9C27B0), Color(0xFF7B1FA2), Color(0xFFFFD700),
    Color(0xFFC0C0C0), Color(0xFFCD7F32), Color(0xFFE8B4B8),
    Color(0xFFB9F2FF), Color(0xFFAAF0D1), Color(0xFFF4C2C2),
    // Skin tones (faces, hands — inclusive light → deep)
    Color(0xFFFFE0BD), Color(0xFFF1C27D), Color(0xFFE0AC69),
    Color(0xFFCFA07E), Color(0xFFC68642), Color(0xFF8D5524),
    Color(0xFF6B4423), Color(0xFF4A3728),
    Color(0xFFFFB7CE), Color(0xFFCDA4DE), Color(0xFFA7F3D0),
    Color(0xFF795548), Color(0xFF9E9E9E),
    // Extra hues (main colour tab — not glow neons)
    Color(0xFFFF7F50), Color(0xFFFF6347), Color(0xFFE9967A),
    Color(0xFFF4A460), Color(0xFFD2691E), Color(0xFFDEB887),
    Color(0xFFF5DEB3), Color(0xFFBC8F8F), Color(0xFFC71585),
    Color(0xFFDB7093), Color(0xFF6495ED), Color(0xFF4682B4),
    Color(0xFF4169E1), Color(0xFF483D8B), Color(0xFF6A5ACD),
    Color(0xFF20B2AA), Color(0xFF5F9EA0), Color(0xFF3CB371),
    Color(0xFF6B8E23), Color(0xFF556B2F), Color(0xFFBDB76B),
    Color(0xFFF0E68C), Color(0xFFDDA0DD), Color(0xFFB0E0E6),
    Color(0xFF87CEEB), Color(0xFF708090),
    // Neon
    Color(0xFF00FFFF), Color(0xFF00FF41), Color(0xFFFF00FF),
    Color(0xFFFF073A), Color(0xFFFF6600), Color(0xFFFFFF00),
    Color(0xFF7B00FF), Color(0xFF00BFFF),
    Color(0xFF000000), Color(0xFFFFFFFF),
  ];

  /// Colors that receive a glow effect in both the palette and on the canvas.
  static final Set<Color> neonColors = {
    const Color(0xFF00FFFF),
    const Color(0xFF00FF41),
    const Color(0xFFFF00FF),
    const Color(0xFFFF073A),
    const Color(0xFFFF6600),
    const Color(0xFFFFFF00),
    const Color(0xFF7B00FF),
    const Color(0xFF00BFFF),
  };

  /// Palette shown for the glow brush — only neon colours.
  static final List<Color> glowPalette = neonColors.toList();

  /// Palette shown for every other brush — normal colours only (no neon).
  static final List<Color> normalPalette =
      palette.where((c) => !neonColors.contains(c)).toList();

  /// Colors used by the rainbow gradient / sweep gradients.
  static const List<Color> rainbow = [
    Color(0xFFFF0000),
    Color(0xFFFF9800),
    Color(0xFFFFEB3B),
    Color(0xFF4CAF50),
    Color(0xFF2196F3),
    Color(0xFF9C27B0),
    Color(0xFFFF0000), // wrap back to red
  ];
}

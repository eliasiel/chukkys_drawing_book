import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Result of [SvgInkOverlay.extract] with pixel stats for sanity checks.
class InkOverlayResult {
  const InkOverlayResult({
    required this.image,
    required this.transparentFraction,
    required this.inkFraction,
  });

  final ui.Image image;
  final double transparentFraction;
  final double inkFraction;

  /// Typical coloring page: mostly paper (transparent), ~3–25% ink.
  bool get looksValid =>
      transparentFraction >= 0.55 && inkFraction >= 0.002 && inkFraction <= 0.45;
}

/// Builds a line-art overlay where paper is transparent and ink is opaque black.
///
/// Used for vector bucket fill so the overlay never paints white into halo gaps.
abstract final class SvgInkOverlay {
  static Future<InkOverlayResult?> extract(
    ui.Image full, {
    int inkLumMax = 200,
  }) async {
    final bd = await full.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bd == null) return null;

    final w = full.width;
    final h = full.height;
    final out = Uint8List.fromList(bd.buffer.asUint8List());
    var transparent = 0;
    var ink = 0;
    final total = w * h;

    for (var i = 0; i < out.length; i += 4) {
      final r = out[i];
      final g = out[i + 1];
      final b = out[i + 2];
      final a = out[i + 3];
      final lum = (0.299 * r + 0.587 * g + 0.114 * b).round();
      // Letterbox / clear pixels are often rgba(0,0,0,0) — must not become ink.
      if (a < 128 || lum > inkLumMax) {
        out[i + 3] = 0;
        transparent++;
      } else {
        out[i] = 0;
        out[i + 1] = 0;
        out[i + 2] = 0;
        out[i + 3] = 255;
        ink++;
      }
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      out,
      w,
      h,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    return InkOverlayResult(
      image: image,
      transparentFraction: transparent / total,
      inkFraction: ink / total,
    );
  }
}

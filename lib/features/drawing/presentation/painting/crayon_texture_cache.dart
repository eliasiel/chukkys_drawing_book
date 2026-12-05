import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Small repeating noise tile for crayon multiply / paper grain (built once).
abstract final class CrayonTextureCache {
  static ui.Image? _tile;
  static Future<ui.Image>? _inFlight;

  static ui.Image? get tileOrNull => _tile;

  /// Idempotent warm-up; safe to call from [State.initState].
  static Future<ui.Image?> warmUp() {
    if (_tile != null) return Future<ui.Image?>.value(_tile);
    _inFlight ??= _buildTile();
    return _inFlight!.then((ui.Image img) {
      _tile = img;
      return img;
    });
  }

  static Future<ui.Image> _buildTile() async {
    const size = 64;
    final rnd = math.Random(0xfacecafe);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    for (var i = 0; i < 850; i++) {
      final x = rnd.nextDouble() * size;
      final y = rnd.nextDouble() * size;
      final a = 35 + rnd.nextInt(75);
      canvas.drawCircle(
        Offset(x, y),
        0.35 + rnd.nextDouble() * 0.75,
        Paint()
          ..color = Color.fromARGB(a, 95 + rnd.nextInt(40), 72 + rnd.nextInt(35), 55 + rnd.nextInt(30))
          ..isAntiAlias = false,
      );
    }
    for (var i = 0; i < 180; i++) {
      final x = rnd.nextDouble() * size;
      final y = rnd.nextDouble() * size;
      canvas.drawRect(
        Rect.fromLTWH(x, y, 1, 1.5 + rnd.nextDouble() * 2.5),
        Paint()
          ..color = Color.fromARGB(18 + rnd.nextInt(22), 70, 65, 55)
          ..isAntiAlias = false,
      );
    }

    final picture = recorder.endRecording();
    return picture.toImage(size, size);
  }
}

import 'package:flutter/material.dart';

import 'stroke.dart';

/// Undo token for a vector bucket fill on a placed [Stroke] outline.
///
/// Not painted — [DrawingPainter] skips this type. The [stroke] carries
/// [Stroke.interiorFillColor], which is restored when this action is undone.
class ShapeInteriorFillAction {
  ShapeInteriorFillAction({
    required this.stroke,
    required this.previousInterior,
    required this.newInterior,
  });

  final Stroke stroke;
  final Color? previousInterior;
  final Color newInterior;
}

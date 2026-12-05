import 'dart:ui' as ui;

/// A rasterised snapshot produced by the flood-fill tool.
/// Stored in the actions list alongside [Stroke] objects and painted in order.
class FillAction {
  final ui.Image snapshot;

  /// When true the fill used a neon colour and should be rendered with a
  /// luminous bloom halo in [DrawingPainter].
  final bool isGlow;

  const FillAction({required this.snapshot, this.isGlow = false});
}

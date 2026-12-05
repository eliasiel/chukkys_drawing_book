import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../services/audio_service.dart';
import '../../domain/shape_paths.dart';
import '../../domain/stroke.dart' show SimpleShape;
import '../../drawing_controller.dart';
import 'shape_picker_palette.dart';

/// Horizontal shape thumbnails — soft pastels, rounded strokes, generous spacing.
/// Taps call [DrawingController.confirmShapeChoice] and hide the strip.
class ShapePickerStrip extends StatelessWidget {
  final double screenH;

  const ShapePickerStrip({
    super.key,
    required this.screenH,
  });

  static const double _thumbStrokeWidth = 3.5;

  @override
  Widget build(BuildContext context) {
    final thumb =
        (screenH * 0.118).clamp(72.0, 96.0);
    final ctrl = context.watch<DrawingController>();

    return Material(
      color: ShapePickerPalette.stripSurface,
      borderRadius: BorderRadius.circular(28),
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: SizedBox(
          height: thumb + 26,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: ShapePaths.pickerOrder.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (ctx, i) {
              final shape = ShapePaths.pickerOrder[i];
              final selected = ctrl.shapePlacementKind == shape;
              final fill = ShapePickerPalette.fillForIndex(i);
              return GestureDetector(
                onTap: () {
                  ctx.read<AudioService>().playCanvasUiTap();
                  ctrl.confirmShapeChoice(shape);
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
                          color: const Color(0xFF9FA8DA)
                              .withValues(alpha: 0.28),
                          blurRadius: 12,
                          spreadRadius: 0,
                          offset: const Offset(0, 2),
                        ),
                    ],
                  ),
                  child: CustomPaint(
                    size: Size(thumb, thumb),
                    painter: _ShapeThumbPainter(
                      shape,
                      fill,
                      strokeWidth: _thumbStrokeWidth,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ShapeThumbPainter extends CustomPainter {
  _ShapeThumbPainter(
    this.kind,
    this.fillColor, {
    required this.strokeWidth,
  });

  final SimpleShape kind;
  final Color fillColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 2.5;
    final r = Rect.fromLTWH(
      inset,
      inset,
      size.width - 2 * inset,
      size.height - 2 * inset,
    );
    final path = ShapePaths.pathInRect(kind, r);

    final fillPaint = Paint()
      ..color = fillColor.withValues(alpha: 0.93)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = ShapePickerPalette.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ShapeThumbPainter old) =>
      old.kind != kind ||
      old.fillColor != fillColor ||
      old.strokeWidth != strokeWidth;
}

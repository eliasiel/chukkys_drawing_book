import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/asset_paths.dart';
import '../../../../services/audio_service.dart';
import '../../drawing_controller.dart';
import 'shape_picker_palette.dart';

/// Horizontal sticker thumbnails for the stamp tool.
class StickerPickerStrip extends StatelessWidget {
  final double screenH;

  const StickerPickerStrip({
    super.key,
    required this.screenH,
  });

  @override
  Widget build(BuildContext context) {
    // Match [GlyphPickerStrip] / [ShapePickerStrip] sizing.
    final thumb = (screenH * 0.118).clamp(72.0, 96.0);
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
            itemCount: AssetPaths.stickerPaths.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (ctx, i) {
              final selected = ctrl.selectedStickerIndex == i;
              return GestureDetector(
                onTap: () {
                  ctx.read<AudioService>().playCanvasUiTap();
                  ctrl.selectStickerIndex(i);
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
                          color: const Color(0xFFCE93D8).withValues(alpha: 0.24),
                          blurRadius: 12,
                          spreadRadius: 0,
                          offset: const Offset(0, 2),
                        ),
                    ],
                  ),
                  child: SvgPicture.asset(
                    AssetPaths.stickerPaths[i],
                    width: thumb,
                    height: thumb,
                    fit: BoxFit.contain,
                    allowDrawingOutsideViewBox: true,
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

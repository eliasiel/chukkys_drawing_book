import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/ui_config.dart';
import '../../../../services/audio_service.dart';
import '../../domain/tool.dart';
import '../../drawing_controller.dart';
import 'tool_circle_button.dart';

/// Left vertical bar: shapes, stamps. Rainbow brush: [BrushesPanel] on free canvas.
/// Random line colours: [ColorsPanel] tab 4.
class LeftToolsBar extends StatelessWidget {
  final double screenH;
  final double barW;
  final AnimationController wiggleCtrl;
  final VoidCallback onToolSelected;

  const LeftToolsBar({
    super.key,
    required this.screenH,
    required this.barW,
    required this.wiggleCtrl,
    required this.onToolSelected,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<DrawingController>();
    final transfer = Duration(milliseconds: UIConfig.leftToolbarAnimationMs);
    final selSz = (screenH * UIConfig.brushToolBtnMul)
        .clamp(UIConfig.brushToolBtnMin, UIConfig.brushToolBtnMax);
    final normSz = selSz * 0.82;

    final shapePickerOpen = ctrl.shapePickerStripVisible;
    final glyphPickerOpen = ctrl.glyphPickerStripVisible;
    final inGeomShape = shapePickerOpen || ctrl.shapePlacementKind != null;
    final inGlyphShape = glyphPickerOpen || ctrl.glyphPlacementChar != null;
    final isStamps = ctrl.selectedTool == Tool.stamps;

    Widget toolBtn(
      Tool tool,
      bool isSelected,
      Color accent,
      Widget icon,
      VoidCallback onTap,
    ) {
      return ToolCircleButton(
        isSelected: isSelected,
        accent: accent,
        size: isSelected ? selSz : normSz,
        wiggleCtrl: wiggleCtrl,
        isLastTapped: ctrl.lastTappedTool == tool,
        onTap: onTap,
        layoutDuration: transfer,
        child: icon,
      );
    }

    return Container(
      width: barW,
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: AppColors.toolbarBackground,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(2, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Divider(
            height: 1,
            indent: 14,
            endIndent: 14,
            color: Colors.white.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ToolCircleButton(
                      isSelected: inGeomShape,
                      accent: const Color(0xFF5C6BC0),
                      size: inGeomShape ? selSz : normSz,
                      wiggleCtrl: wiggleCtrl,
                      isLastTapped: inGeomShape,
                      layoutDuration: transfer,
                      onTap: () {
                        context.read<AudioService>().playCanvasUiTap();
                        final c = context.read<DrawingController>();
                        if (c.shapePickerStripVisible) {
                          if (c.shapePlacementKind != null) {
                            c.collapseShapePickerStrip();
                          } else {
                            c.exitPlacementModes();
                          }
                        } else if (c.shapePlacementKind != null) {
                          c.openShapePickerStrip(resetPlacement: false);
                        } else {
                          c.enterShapePlacementPicker();
                        }
                        onToolSelected();
                      },
                      child: AnimatedOpacity(
                        duration: transfer,
                        curve: Curves.easeOutCubic,
                        opacity: inGeomShape
                            ? 1.0
                            : (inGlyphShape ? 0.38 : 0.45),
                        child: SvgPicture.asset(
                          AssetPaths.shapesToolIcon,
                          width:  30,
                          height: 30,
                          fit:    BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ToolCircleButton(
                      isSelected: inGlyphShape,
                      accent: const Color(0xFF7E57C2),
                      size: inGlyphShape ? selSz : normSz,
                      wiggleCtrl: wiggleCtrl,
                      isLastTapped: inGlyphShape,
                      layoutDuration: transfer,
                      onTap: () {
                        context.read<AudioService>().playCanvasUiTap();
                        final c = context.read<DrawingController>();
                        if (c.glyphPickerStripVisible) {
                          if (c.glyphPlacementChar != null) {
                            c.collapseGlyphPickerStrip();
                          } else {
                            c.exitPlacementModes();
                          }
                        } else if (c.glyphPlacementChar != null) {
                          c.openGlyphPickerStrip(resetPlacement: false);
                        } else {
                          c.enterGlyphPlacementPicker();
                        }
                        onToolSelected();
                      },
                      child: AnimatedOpacity(
                        duration: transfer,
                        curve: Curves.easeOutCubic,
                        opacity: inGlyphShape
                            ? 1.0
                            : (inGeomShape ? 0.38 : 0.45),
                        child: SvgPicture.asset(
                          AssetPaths.glyphShapesToolIcon,
                          width: 30,
                          height: 30,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    toolBtn(
                      Tool.stamps,
                      isStamps,
                      const Color(0xFFAB47BC),
                      AnimatedOpacity(
                        duration: transfer,
                        curve: Curves.easeOutCubic,
                        opacity: isStamps
                            ? 1.0
                            : (inGeomShape || inGlyphShape ? 0.38 : 0.45),
                        child: SvgPicture.asset(
                          AssetPaths.stickersBrushIcon,
                          width: 30,
                          height: 30,
                          fit: BoxFit.contain,
                        ),
                      ),
                      () {
                        context.read<AudioService>().playCanvasUiTap();
                        final c = context.read<DrawingController>();
                        if (c.selectedTool == Tool.stamps) {
                          if (c.stickerPickerStripVisible) {
                            c.collapseStickerPickerStrip();
                          } else {
                            c.expandStickerPickerStrip();
                          }
                        } else {
                          c.selectTool(Tool.stamps);
                        }
                        onToolSelected();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

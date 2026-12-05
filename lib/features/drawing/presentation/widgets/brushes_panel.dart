import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/ui_config.dart';
import '../../../../services/audio_service.dart';
import '../../domain/tool.dart';
import '../../drawing_controller.dart';
import 'tool_circle_button.dart';

Widget _assetIcon(String path, {BoxFit fit = BoxFit.contain}) =>
    path.endsWith('.svg')
        ? SvgPicture.asset(path, fit: fit)
        : Image.asset(path, fit: fit);

/// Icon for the pencil slot: glow tab art, otherwise pencil (patterns keep pencil).
Widget _pencilFamilyIcon(DrawingController ctrl) {
  if (ctrl.selectedTool == Tool.glow) {
    return SvgPicture.asset(AssetPaths.tabGlowIcon, fit: BoxFit.contain);
  }
  return _assetIcon(AssetPaths.pencilIcon);
}

/// Floating tool sheet: on free canvas, pencil, brush, bucket, spray, rainbow, eraser.
/// Shape popup and stamps live on [LeftToolsBar]. Random line colours: [ColorsPanel] tab 4.
/// Use the separate toolbar bin to clear. Glow/pattern from the Colours panel.
class BrushesPanel extends StatelessWidget {
  final double screenH;
  final double barW;
  final AnimationController wiggleCtrl;
  final VoidCallback onToolSelected;
  /// Free drawing only — spray paint then rainbow.
  final bool showSprayBrush;
  /// Free drawing only — spectrum stroke tool.
  final bool showRainbowBrush;

  const BrushesPanel({
    super.key,
    required this.screenH,
    required this.barW,
    required this.wiggleCtrl,
    required this.onToolSelected,
    this.showSprayBrush = false,
    this.showRainbowBrush = false,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl      = context.watch<DrawingController>();
    final panelW    = (screenH * UIConfig.brushPanelWidthMul)
        .clamp(UIConfig.brushPanelWidthMin, UIConfig.brushPanelWidthMax);
    final selSz     = (screenH * UIConfig.brushToolBtnMul)
        .clamp(UIConfig.brushToolBtnMin, UIConfig.brushToolBtnMax);
    final normSz    = selSz * 0.82;

    final isRainbowTrailActive =
        showRainbowBrush && ctrl.selectedTool == Tool.rainbowTrail;
    final isSprayActive =
        showSprayBrush && ctrl.selectedTool == Tool.spray;
    // Pencil button covers pencil, glow, and patterns tools (not spray/rainbow).
    final isPencilActive = !isRainbowTrailActive &&
        !isSprayActive &&
        (ctrl.selectedTool == Tool.pencil ||
            ctrl.selectedTool == Tool.glow ||
            ctrl.selectedTool == Tool.patterns);
    final isBrushActive  = ctrl.selectedTool == Tool.brush;
    final isFillActive  = ctrl.selectedTool == Tool.fill;
    final isEraserActive = ctrl.selectedTool == Tool.eraser;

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
        child: icon,
      );
    }

    return Positioned(
      right: barW + 6,
      top: 0,
      bottom: 0,
      child: Center(
        child: Container(
          width: panelW,
          constraints: BoxConstraints(maxHeight: screenH - 16),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 14,
                spreadRadius: 1,
              ),
            ],
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Pencil (also represents glow/pattern modes) ────────────
                toolBtn(
                  Tool.pencil,
                  isPencilActive,
                  const Color(0xFF42A5F5),
                  Opacity(
                    opacity: isPencilActive ? 1.0 : 0.45,
                    child: _pencilFamilyIcon(ctrl),
                  ),
                  () {
                    context.read<AudioService>().playCanvasUiTap();
                    context.read<DrawingController>().selectTool(Tool.pencil);
                    onToolSelected();
                  },
                ),

                // ── Brush ──────────────────────────────────────────────────
                toolBtn(
                  Tool.brush,
                  isBrushActive,
                  const Color(0xFF66BB6A),
                  Opacity(
                    opacity: isBrushActive ? 1.0 : 0.45,
                    child: _assetIcon(AssetPaths.brushIcon),
                  ),
                  () {
                    context.read<AudioService>().playCanvasUiTap();
                    context.read<DrawingController>().selectTool(Tool.brush);
                    onToolSelected();
                  },
                ),

                const SizedBox(height: 10),

                // ── Bucket fill (3rd: after pencil + brush on free canvas) ─
                toolBtn(
                  Tool.fill,
                  isFillActive,
                  const Color(0xFFFF7043),
                  Opacity(
                    opacity: isFillActive ? 1.0 : 0.45,
                    child: _assetIcon(AssetPaths.bucketIcon),
                  ),
                  () {
                    context.read<AudioService>().playCanvasUiTap();
                    context.read<DrawingController>().selectTool(Tool.fill);
                    onToolSelected();
                  },
                ),

                if (showSprayBrush) ...[
                  const SizedBox(height: 10),
                  toolBtn(
                    Tool.spray,
                    isSprayActive,
                    const Color(0xFFAB47BC),
                    Opacity(
                      opacity: isSprayActive ? 1.0 : 0.45,
                      child: SvgPicture.asset(
                        AssetPaths.sprayPaintIcon,
                        width: 30,
                        height: 30,
                        fit: BoxFit.contain,
                      ),
                    ),
                    () {
                      context.read<AudioService>().playCanvasUiTap();
                      context.read<DrawingController>().selectTool(Tool.spray);
                      onToolSelected();
                    },
                  ),
                ],

                if (showRainbowBrush) ...[
                  const SizedBox(height: 10),
                  toolBtn(
                    Tool.rainbowTrail,
                    isRainbowTrailActive,
                    const Color(0xFFFF6F00),
                    Opacity(
                      opacity: isRainbowTrailActive ? 1.0 : 0.45,
                      child: SvgPicture.asset(
                        AssetPaths.rainbowTrailIcon,
                        width: 30,
                        height: 30,
                        fit: BoxFit.contain,
                      ),
                    ),
                    () {
                      context.read<AudioService>().playCanvasUiTap();
                      context
                          .read<DrawingController>()
                          .selectTool(Tool.rainbowTrail);
                      onToolSelected();
                    },
                  ),
                ],

                // ── Eraser ─────────────────────────────────────────────────
                toolBtn(
                  Tool.eraser,
                  isEraserActive,
                  const Color(0xFF78909C),
                  Opacity(
                    opacity: isEraserActive ? 1.0 : 0.45,
                    child: _assetIcon(AssetPaths.eraserIcon),
                  ),
                  () {
                    context.read<AudioService>().playCanvasUiTap();
                    context.read<DrawingController>().selectTool(Tool.eraser);
                    onToolSelected();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

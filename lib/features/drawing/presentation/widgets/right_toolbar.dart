import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/ui_config.dart';
import '../../../../services/audio_service.dart';
import '../../../../widgets/pressable_scale_wrapper.dart';
import '../../domain/tool.dart';
import '../../drawing_controller.dart';

/// Renders a PNG or SVG asset icon based on file extension.
Widget _assetIcon(
  String path, {
  BoxFit fit = BoxFit.contain,
  ColorFilter? colorFilter,
}) =>
    path.endsWith('.svg')
        ? SvgPicture.asset(path, fit: fit, colorFilter: colorFilter)
        : Image.asset(path, fit: fit);

/// Same size and styling as the back control on [ImageSelectScreen] / free canvas picker.
class ImageSelectStyleBackButton extends StatelessWidget {
  final double       screenH;
  final VoidCallback onTap;

  const ImageSelectStyleBackButton({
    super.key,
    required this.screenH,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final backBtnSz = (screenH * UIConfig.imageBackBtnMul)
        .clamp(UIConfig.imageBackBtnMin, UIConfig.imageBackBtnMax);
    return PressableScaleWrapper(
      onTap: onTap,
      child: Container(
        width:  backBtnSz,
        height: backBtnSz,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color:      Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(backBtnSz * 0.12),
          child: SvgPicture.asset(AssetPaths.exitIcon, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Themed drawing screen: same diameter as brushes / bucket / bin (large ring).
class ThemedCanvasLargeBackButton extends StatelessWidget {
  final double       screenH;
  final VoidCallback onTap;
  final String asset;

  const ThemedCanvasLargeBackButton({
    super.key,
    required this.screenH,
    required this.onTap,
    this.asset = AssetPaths.exitIcon,
  });

  @override
  Widget build(BuildContext context) {
    // Match default (non-expanded) brushes / colours / bin ring diameter.
    final largeSz = (screenH * UIConfig.toolbarLargeBtnMul)
        .clamp(UIConfig.toolbarLargeBtnMin, UIConfig.toolbarLargeBtnMax);
    final sz = largeSz * 0.86;
    return PressableScaleWrapper(
      onTap: onTap,
      child: Container(
        width:  sz,
        height: sz,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.72),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.55),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 5,
            ),
          ],
        ),
        child: ClipOval(
          child: Padding(
            padding: EdgeInsets.all(sz * 0.07),
            child: SvgPicture.asset(asset, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

/// Small circular control — music / undo on [RightToolbar].
class ToolbarSmallCircleButton extends StatelessWidget {
  final double               screenH;
  final String               asset;
  final VoidCallback         onTap;
  final double               opacity;
  final ColorFilter?         colorFilter;

  const ToolbarSmallCircleButton({
    super.key,
    required this.screenH,
    required this.asset,
    required this.onTap,
    this.opacity = 1.0,
    this.colorFilter,
  });

  @override
  Widget build(BuildContext context) {
    final smallSz = (screenH * UIConfig.toolbarSmallBtnMul)
        .clamp(UIConfig.toolbarSmallBtnMin, UIConfig.toolbarSmallBtnMax);
    final s = smallSz * 0.78;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: opacity,
        child: Container(
          width:  s,
          height: s,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.82),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 4,
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(s * 0.08),
            child: _assetIcon(asset, colorFilter: colorFilter),
          ),
        ),
      ),
    );
  }
}

/// Right-side toolbar: music, undo, brushes, colours (middle), bin (bottom).
class RightToolbar extends StatelessWidget {
  final double screenH;
  final double barW;
  final AnimationController wiggleCtrl;
  final AnimationController binPressAnim;
  final VoidCallback onClear;
  final VoidCallback onToggleMusic;
  final VoidCallback onUndo;
  final VoidCallback onToolSelected;
  final bool showUndoButton;

  const RightToolbar({
    super.key,
    required this.screenH,
    required this.barW,
    required this.wiggleCtrl,
    required this.binPressAnim,
    required this.onClear,
    required this.onToggleMusic,
    required this.onUndo,
    required this.onToolSelected,
    this.showUndoButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl    = context.watch<DrawingController>();
    final largeSz = (screenH * UIConfig.toolbarLargeBtnMul)
        .clamp(UIConfig.toolbarLargeBtnMin, UIConfig.toolbarLargeBtnMax);

    return Container(
      width: barW,
      margin: const EdgeInsets.only(right: 4, top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: AppColors.toolbarBackground,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(-2, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ToolbarSmallCircleButton(
                screenH:  screenH,
                asset:     AssetPaths.musicIcon,
                onTap:     () {
                  context.read<AudioService>().playCanvasUiTap();
                  onToggleMusic();
                },
                opacity:   ctrl.musicMuted ? 0.35 : 1.0,
                // No ColorFilter: multi-color illustrated SVGs go invisible/wrong with srcIn on some GPUs.
              ),
              SizedBox(width: screenH * 0.012),
              if (showUndoButton)
                ToolbarSmallCircleButton(
                  screenH: screenH,
                  asset:   AssetPaths.undoIcon,
                  onTap:   () {
                    context.read<AudioService>().playCanvasUiTap();
                    onUndo();
                  },
                  opacity: ctrl.actions.isEmpty ? 0.35 : 1.0,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Divider(
            height: 1,
            indent: 14,
            endIndent: 14,
            color: Colors.white.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Center(child: _brushesBtn(context, ctrl, largeSz)),
                Center(
                  child: _AnimatedColorsToolbarButton(ctrl: ctrl, largeSz: largeSz),
                ),
                Center(
                  child: _binBtn(
                    context,
                    ctrl,
                    largeSz,
                    onClear,
                    binPressAnim,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _brushesBtn(BuildContext ctx, DrawingController ctrl, double largeSz) {
    final isOpen = ctrl.openPanel == 'brushes';
    final t = ctrl.selectedTool;
    // Rainbow brush: brushes sheet on free canvas ([BrushesPanel]); ring stays highlighted.
    final inBrushesToolset = ctrl.isShapeModeActive ||
        t == Tool.pencil ||
        t == Tool.brush ||
        t == Tool.patterns ||
        t == Tool.spray ||
        t == Tool.rainbowTrail ||
        t == Tool.stamps ||
        t == Tool.glow ||
        t == Tool.fill ||
        t == Tool.eraser;
    final ringActive = isOpen || inBrushesToolset;
    final sz = ringActive ? largeSz : largeSz * 0.86;

    Widget buttonIcon() {
      final inGlyph = ctrl.glyphPickerStripVisible ||
          ctrl.glyphPlacementChar != null;
      final inGeom = ctrl.shapePickerStripVisible ||
          ctrl.shapePlacementKind != null;
      if (inGlyph) {
        return SvgPicture.asset(
          AssetPaths.glyphShapesToolIcon,
          width:  26,
          height: 26,
          fit:    BoxFit.contain,
        );
      }
      if (inGeom) {
        return SvgPicture.asset(
          AssetPaths.shapesToolIcon,
          width:  26,
          height: 26,
          fit:    BoxFit.contain,
        );
      }
      switch (t) {
        case Tool.fill:
          return _assetIcon(AssetPaths.bucketIcon);
        case Tool.stamps:
          return SvgPicture.asset(
            AssetPaths.stickersBrushIcon,
            width:  26,
            height: 26,
            fit:    BoxFit.contain,
          );
        case Tool.spray:
          return SvgPicture.asset(
            AssetPaths.sprayPaintIcon,
            width:  26,
            height: 26,
            fit:    BoxFit.contain,
          );
        case Tool.crayon:
          return _assetIcon(AssetPaths.brushIcon);
        case Tool.rainbowTrail:
          return SvgPicture.asset(
            AssetPaths.rainbowTrailIcon,
            width:  26,
            height: 26,
            fit:    BoxFit.contain,
          );
        case Tool.brush:
          return _assetIcon(AssetPaths.brushIcon);
        case Tool.glow:
          return _assetIcon(AssetPaths.tabGlowIcon);
        case Tool.eraser:
          return _assetIcon(AssetPaths.eraserIcon);
        case Tool.bin:
          return _assetIcon(AssetPaths.pencilIcon);
        case Tool.pencil:
        case Tool.patterns:
          return _assetIcon(AssetPaths.pencilIcon);
      }
    }

    return GestureDetector(
      onTap: () {
        ctx.read<AudioService>().playCanvasUiTap();
        ctx.read<DrawingController>().setOpenPanel(isOpen ? null : 'brushes');
        onToolSelected();
      },
      // Listen to [ctrl] as well as wiggle: icon must refresh when glyph vs shape
      // mode changes (AnimatedBuilder's static [child] can otherwise keep a stale SVG).
      child: AnimatedBuilder(
        animation: Listenable.merge([wiggleCtrl, ctrl]),
        builder: (_, __) {
          final ring = AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: sz,
            height: sz,
            decoration: BoxDecoration(
              color: ringActive
                  ? Colors.white.withValues(alpha: 0.95)
                  : Colors.white.withValues(alpha: 0.72),
              shape: BoxShape.circle,
              border: Border.all(
                color: ringActive ? Colors.white : Colors.white.withValues(alpha: 0.55),
                width: ringActive ? 3 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: ringActive ? 0.22 : 0.10),
                  blurRadius: ringActive ? 12 : 5,
                  spreadRadius: ringActive ? 1 : 0,
                ),
              ],
            ),
            child: ClipOval(
              child: Padding(
                padding: EdgeInsets.all(sz * 0.07),
                child: buttonIcon(),
              ),
            ),
          );
          if (ctrl.lastTappedPanel != 'brushes' || !wiggleCtrl.isAnimating) {
            return ring;
          }
          final t = wiggleCtrl.value;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..rotateZ(math.sin(t * 3 * math.pi) * 0.12)
              // ignore: deprecated_member_use
              ..scale(1.0 + math.sin(t * math.pi) * 0.15),
            child: ring,
          );
        },
      ),
    );
  }

  /// Clear canvas; keeps the current tool / colour / sticker (no reset to pencil).
  Widget _binBtn(
    BuildContext ctx,
    DrawingController ctrl,
    double largeSz,
    VoidCallback onClear,
    AnimationController binPressAnim,
  ) {
    final t = ctrl.selectedTool;
    final isBin = t == Tool.bin;
    final ringActive = isBin;
    final sz = ringActive ? largeSz : largeSz * 0.86;
    final wiggleThis = ctrl.lastTappedTool == Tool.bin;

    return GestureDetector(
      onTap: () {
        ctx.read<AudioService>().playCanvasUiTap();
        onClear();
        onToolSelected();
      },
      child: AnimatedBuilder(
        animation: binPressAnim,
        builder: (_, child) {
          final pressScale =
              1.0 - math.sin(binPressAnim.value * math.pi) * 0.16;
          return Transform.scale(
            scale: pressScale,
            alignment: Alignment.center,
            child: child,
          );
        },
        child: AnimatedBuilder(
          animation: wiggleCtrl,
          builder: (_, child) {
            if (!wiggleThis || !wiggleCtrl.isAnimating) return child!;
            final v = wiggleCtrl.value;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..rotateZ(math.sin(v * 3 * math.pi) * 0.12)
                // ignore: deprecated_member_use
                ..scale(1.0 + math.sin(v * math.pi) * 0.15),
              child: child,
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: sz,
            height: sz,
            decoration: BoxDecoration(
              color: ringActive
                  ? Colors.white.withValues(alpha: 0.95)
                  : Colors.white.withValues(alpha: 0.72),
              shape: BoxShape.circle,
              border: Border.all(
                color: ringActive
                    ? const Color(0xFFE53935)
                    : Colors.white.withValues(alpha: 0.55),
                width: ringActive ? 3 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: ringActive ? 0.22 : 0.10),
                  blurRadius: ringActive ? 12 : 5,
                  spreadRadius: ringActive ? 1 : 0,
                ),
              ],
            ),
            child: ClipOval(
              child: Padding(
                padding: EdgeInsets.all(sz * 0.07),
                child: _assetIcon(AssetPaths.binIcon),
              ),
            ),
          ),
        ),
      ),
    );
  }

}

/// Colours toolbar button with a short rainbow ring pulse when [DrawingController.selectedColor] changes.
class _AnimatedColorsToolbarButton extends StatefulWidget {
  final DrawingController ctrl;
  final double largeSz;

  const _AnimatedColorsToolbarButton({
    required this.ctrl,
    required this.largeSz,
  });

  @override
  State<_AnimatedColorsToolbarButton> createState() =>
      _AnimatedColorsToolbarButtonState();
}

class _AnimatedColorsToolbarButtonState extends State<_AnimatedColorsToolbarButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  static bool _ringApplies(DrawingController c) {
    if (c.randomColorMode) return false;
    if (c.selectedTool == Tool.patterns) return false;
    if (c.selectedTool == Tool.rainbowTrail) return false;
    return true;
  }

  @override
  void didUpdateWidget(covariant _AnimatedColorsToolbarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldC = oldWidget.ctrl;
    final c = widget.ctrl;
    if (oldC.selectedColor != c.selectedColor && _ringApplies(c)) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final isOpen = ctrl.openPanel == 'colors';
    final isPatterns = ctrl.selectedTool == Tool.patterns;
    final isRainbowTrail = ctrl.selectedTool == Tool.rainbowTrail;
    final sz = (isOpen && !isPatterns) ? widget.largeSz : widget.largeSz * 0.86;
    const ringPad = 5.0;
    final outer = sz + ringPad * 2;

    return GestureDetector(
      onTap: () {
        context.read<AudioService>().playCanvasUiTap();
        ctrl.setOpenPanel(isOpen ? null : 'colors');
      },
      child: SizedBox(
        width: outer,
        height: outer,
        child: AnimatedBuilder(
          animation: Listenable.merge([ctrl, _pulse]),
          builder: (_, __) {
            final t = _pulse.value;
            final showRing = _ringApplies(ctrl) && t > 0.002;
            return Stack(
              alignment: Alignment.center,
              children: [
                if (showRing)
                  CustomPaint(
                    size: Size(outer, outer),
                    painter: _ToolbarColorPulsePainter(
                      t: t,
                      spectrum: [
                        ...AppColors.rainbow,
                        AppColors.rainbow.first,
                      ],
                    ),
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: sz,
                  height: sz,
                  decoration: BoxDecoration(
                    color: (isPatterns || isRainbowTrail) ? null : ctrl.selectedColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          isOpen ? Colors.white : Colors.white.withValues(alpha: 0.55),
                      width: isOpen ? 3 : 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isOpen ? 0.22 : 0.10),
                        blurRadius: isOpen ? 12 : 5,
                        spreadRadius: isOpen ? 1 : 0,
                      ),
                    ],
                  ),
                  child: isPatterns
                      ? ClipOval(
                          child: SizedBox(
                            width: sz,
                            height: sz,
                            child: FittedBox(
                              fit: BoxFit.cover,
                              clipBehavior: Clip.hardEdge,
                              child: SizedBox(
                                width: sz / UIConfig.patternColorSwatchScale,
                                height: sz / UIConfig.patternColorSwatchScale,
                                child: Image.asset(
                                  AssetPaths.patternImages[
                                      ctrl.selectedPatternIndex.clamp(
                                        0,
                                        AssetPaths.patternImages.length - 1,
                                      )],
                                  width: sz / UIConfig.patternColorSwatchScale,
                                  height: sz / UIConfig.patternColorSwatchScale,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                        )
                      : isRainbowTrail
                          ? ClipOval(child: _RainbowToolbarSwatch(size: sz))
                          : null,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ToolbarColorPulsePainter extends CustomPainter {
  _ToolbarColorPulsePainter({
    required this.t,
    required this.spectrum,
  });

  final double t;
  final List<Color> spectrum;

  @override
  void paint(Canvas canvas, Size size) {
    final bell = (math.sin(math.pi * t)).clamp(0.0, 1.0);
    if (bell < 0.02) return;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: size.shortestSide / 2);
    final faded = [
      for (final c in spectrum) c.withValues(alpha: (c.a * bell).clamp(0.0, 1.0)),
    ];
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: faded,
        transform: GradientRotation(t * math.pi * 6),
      ).createShader(rect);
    canvas.drawCircle(center, (size.shortestSide / 2) - paint.strokeWidth / 2, paint);
  }

  @override
  bool shouldRepaint(covariant _ToolbarColorPulsePainter oldDelegate) =>
      oldDelegate.t != t;
}

/// Spinning spectrum fill for the colours toolbar button when [Tool.rainbowTrail] is active.
class _RainbowToolbarSwatch extends StatefulWidget {
  final double size;

  const _RainbowToolbarSwatch({required this.size});

  @override
  State<_RainbowToolbarSwatch> createState() => _RainbowToolbarSwatchState();
}

class _RainbowToolbarSwatchState extends State<_RainbowToolbarSwatch>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = [
      ...AppColors.rainbow,
      AppColors.rainbow.first,
    ];
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          return DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                colors: colors,
                transform: GradientRotation(_ctrl.value * 2 * math.pi),
              ),
            ),
          );
        },
      ),
    );
  }
}

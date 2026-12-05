import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/ui_config.dart';
import '../../../../core/utils/color_utils.dart';
import '../../../../services/audio_service.dart';
import '../../domain/tool.dart';
import '../../drawing_controller.dart';

/// Speech-bubble colour picker with four tabs:
///   Colours  |  Glow  |  Patterns  |  Random (one colour per line)
class ColorsPanel extends StatefulWidget {
  final double screenH;
  final double barW;

  const ColorsPanel({super.key, required this.screenH, required this.barW});

  @override
  State<ColorsPanel> createState() => _ColorsPanelState();
}

class _ColorsPanelState extends State<ColorsPanel>
    with TickerProviderStateMixin {
  late final TabController _tabs;
  late final AnimationController _rainbowRingCtrl;
  /// Avoid re-syncing on every paint; still follow [selectedColor] for the Glow tab
  /// (not when [DrawingController.randomColorMode] rolls a new colour each stroke).
  Tool?  _lastSyncTool;
  Color? _lastSyncColor;

  static const _arrowW      = 16.0;
  static const _arrowH      = 28.0;
  static const _bubbleR     = 20.0;
  static const _borderColor = Color(0x22000000);

  static const _tabAnim = Duration(milliseconds: 160);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 4,
      vsync: this,
      animationDuration: _tabAnim,
    );
    _tabs.addListener(_onTabChanged);
    _rainbowRingCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    // Pre-select the tab that matches the active tool.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncTab());
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) {
      setState(() {});
      return;
    }
    if (_tabs.index == 3) {
      final d = context.read<DrawingController>();
      d.setRandomColorMode(true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        d.setOpenPanel(null);
      });
    }
    setState(() {});
  }

  /// Tile size in the patterns tab — must match [_PatternsGrid] `cellSide`.
  double _patternCellSide(DrawingController ctrl, double dotSz) {
    final s = UIConfig.colorPanelScale;
    final thumbBase = ctrl.selectedTool == Tool.fill
        ? dotSz * 0.88
        : dotSz * 0.86;
    final bucket = ctrl.selectedTool == Tool.fill;
    return bucket
        ? (thumbBase * 1.05).clamp(44.0 * s, 64.0 * s)
        : thumbBase.clamp(38.0 * s, 58.0 * s);
  }

  /// Patterns tab: height from wrap grid (not a fraction of screen — was staying too tall).
  double _patternTabBodyHeight(DrawingController ctrl, double dotSz) {
    final scale = UIConfig.colorPanelScale;
    final n = AssetPaths.patternImages.length;
    const wrapCols = 4;
    final spacing = 6.0 * scale;
    final verticalPad = 12.0 * scale;
    final side = _patternCellSide(ctrl, dotSz);
    final rows = (n + wrapCols - 1) ~/ wrapCols;
    final rowStep = side + spacing;
    var inner = rows * side +
        (rows > 0 ? (rows - 1) * spacing : 0) +
        verticalPad;
    // One line shorter than full grid — last row scrolls in [SingleChildScrollView].
    if (rows > 1) {
      inner -= rowStep;
    }
    return inner.clamp(110.0 * scale, widget.screenH * 0.40);
  }

  /// Tab-view body height from color count (glow is shorter; patterns = tight grid).
  double _colorPanelBodyHeight(
    int tabIndex,
    DrawingController ctrl,
    double dotSz,
    double spacing,
  ) {
    final scale = UIConfig.colorPanelScale;
    final maxH = (widget.screenH * UIConfig.colorPanelHeightMul * scale)
        .clamp(
          UIConfig.colorPanelHeightMin * scale,
          UIConfig.colorPanelHeightMax * scale,
        );
    if (tabIndex == 2) {
      return _patternTabBodyHeight(ctrl, dotSz);
    }
    if (tabIndex == 3) {
      // Active random mode: no body under tabs (avoids clipped button / ink bleed).
      return ctrl.randomColorMode ? 0.0 : 72.0 * scale;
    }

    const cols = UIConfig.colorDotCols;
    final verticalPad = 20.0 * scale;

    final count = tabIndex == 0
        ? AppColors.normalPalette.length
        : AppColors.glowPalette.length;
    final rows = (count + cols - 1) ~/ cols;
    final gridH = rows * dotSz +
        (rows > 0 ? (rows - 1) * spacing : 0) +
        verticalPad;

    if (tabIndex == 0) {
      return gridH.clamp(UIConfig.colorPanelHeightMin * scale, maxH);
    }
    return gridH.clamp(88.0 * scale, maxH * 0.5);
  }

  void _syncTab() {
    if (!mounted) return;
    final ctrl = context.read<DrawingController>();
    if (ctrl.selectedTool == Tool.rainbowTrail) {
      if (_tabs.index != 0) {
        _tabs.animateTo(0, duration: _tabAnim);
      }
    } else if (ctrl.selectedTool == Tool.glow ||
        AppColors.neonColors.contains(ctrl.selectedColor)) {
      if (_tabs.index != 1) {
        _tabs.animateTo(1, duration: _tabAnim);
      }
    } else if (ctrl.selectedTool == Tool.patterns) {
      if (_tabs.index != 2) {
        _tabs.animateTo(2, duration: _tabAnim);
      }
    } else {
      if (_tabs.index != 0) {
        _tabs.animateTo(0, duration: _tabAnim);
      }
    }
  }

  @override
  void dispose() {
    _rainbowRingCtrl.dispose();
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl    = context.watch<DrawingController>();
    final t   = ctrl.selectedTool;
    final c   = ctrl.selectedColor;
    final cOk = !ctrl.randomColorMode;
    if (t != _lastSyncTool || (cOk && c != _lastSyncColor)) {
      _lastSyncTool = t;
      if (cOk) {
        _lastSyncColor = c;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _syncTab();
        }
      });
    }
    final scale = UIConfig.colorPanelScale;
    final iconSz = UIConfig.colorTabIconSize * scale;
    final bubbleR = _bubbleR * scale;
    final dotSz = (widget.screenH * UIConfig.colorDotScreenMul * scale)
        .clamp(
          UIConfig.colorDotMin * scale,
          UIConfig.colorDotMax * scale,
        );
    const cols = UIConfig.colorDotCols;
    final spacing = UIConfig.colorDotSpacing * scale;
    final gridW = cols * dotSz + (cols - 1) * spacing;

    final bubbleDecoration = BoxDecoration(
      color:        Colors.white.withValues(alpha: 0.97),
      borderRadius: BorderRadius.circular(bubbleR),
      border: Border.all(color: _borderColor, width: 1.5 * scale),
      boxShadow: [
        BoxShadow(
          color:      Colors.black.withValues(alpha: 0.18),
          blurRadius: 18 * scale,
          spreadRadius: 1 * scale,
          offset:     Offset(-2 * scale, 2 * scale),
        ),
      ],
    );

    final bubbleColumn = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(bubbleR - 1),
          ),
          child: TabBar(
            controller:       _tabs,
            onTap: (_) => context.read<AudioService>().playCanvasUiTap(),
            isScrollable:     true,
            labelPadding:     EdgeInsets.symmetric(horizontal: 4 * scale),
            indicatorColor:   const Color(0xFFFF7043),
            indicatorWeight:  3 * scale,
            labelColor:       const Color(0xFFFF7043),
            unselectedLabelColor: Colors.grey.shade400,
            tabAlignment:     TabAlignment.start,
            padding:          EdgeInsets.symmetric(horizontal: 2 * scale),
            tabs: [
              Tab(icon: SvgPicture.asset(
                AssetPaths.tabColorIcon,
                width:  iconSz,
                height: iconSz,
              )),
              Tab(icon: SvgPicture.asset(
                AssetPaths.tabGlowIcon,
                width:  iconSz,
                height: iconSz,
              )),
              Tab(icon: SvgPicture.asset(
                AssetPaths.tabPatternIcon,
                width:  iconSz,
                height: iconSz,
              )),
              Tab(
                icon: SvgPicture.asset(
                  AssetPaths.randomColorButton,
                  width:  iconSz,
                  height: iconSz,
                  fit:    BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
        AnimatedContainer(
          duration: ctrl.randomColorMode && _tabs.index == 3
              ? Duration.zero
              : _tabAnim,
          curve: Curves.easeOutCubic,
          height: _colorPanelBodyHeight(_tabs.index, ctrl, dotSz, spacing),
          child: ClipRect(
            clipBehavior: Clip.hardEdge,
            child: TabBarView(
              controller: _tabs,
              physics: const NeverScrollableScrollPhysics(),
              children: [
              _ColorGrid(
                colors:  AppColors.normalPalette,
                ctrl:    ctrl,
                dotSz:   dotSz,
                spacing: spacing,
                cols:    cols,
                gridW:   gridW,
              ),
              _ColorGrid(
                colors:  AppColors.glowPalette,
                ctrl:    ctrl,
                dotSz:   dotSz,
                spacing: spacing,
                cols:    cols,
                gridW:   gridW,
              ),
              _PatternsGrid(
                ctrl:     ctrl,
                cellSide: _patternCellSide(ctrl, dotSz),
              ),
              _RandomColorModeTab(ctrl: ctrl),
              ],
            ),
          ),
        ),
        SizedBox(height: 8 * scale),
      ],
    );

    final bubbleMargin = EdgeInsets.only(right: _arrowW * scale - 2);
    final whiteBubbleCard = Container(
      width:   gridW + 40 * scale,
      margin:  bubbleMargin,
      decoration: bubbleDecoration,
      child: bubbleColumn,
    );

    final rainbowSpectrum = [
      ...AppColors.rainbow,
      AppColors.rainbow.first,
    ];

    final bubbleBody = ctrl.selectedTool == Tool.rainbowTrail
        ? AnimatedBuilder(
            animation: _rainbowRingCtrl,
            builder: (_, __) => Container(
              margin: bubbleMargin,
              padding: EdgeInsets.all(3 * scale),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(bubbleR + 3 * scale),
                gradient: SweepGradient(
                  colors: rainbowSpectrum,
                  transform: GradientRotation(
                    _rainbowRingCtrl.value * 2 * math.pi,
                  ),
                ),
              ),
              child: Container(
                width: gridW + 40 * scale,
                decoration: bubbleDecoration,
                child: bubbleColumn,
              ),
            ),
          )
        : whiteBubbleCard;

    return Positioned(
      right:  widget.barW + _arrowW * scale + 4,
      top:    0,
      bottom: 0,
      child: Align(
        alignment: Alignment.center,
        child: TweenAnimationBuilder<double>(
          tween:    Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 240),
          curve:    Curves.easeOutCubic,
          builder:  (_, v, child) => Transform.scale(
            scale:     v.clamp(0.0, 1.15),
            alignment: Alignment.centerRight,
            child:     child,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment:    Alignment.centerRight,
            children: [
              bubbleBody,

              // ── Arrow tail ─────────────────────────────────────────────────
              Positioned(
                right: 0,
                child: CustomPaint(
                  size: Size(_arrowW * scale, _arrowH * scale),
                  painter: const _ArrowPainter(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Random line colours tab ───────────────────────────────────────────────────

class _RandomColorModeTab extends StatelessWidget {
  final DrawingController ctrl;

  const _RandomColorModeTab({required this.ctrl});

  static final _panelBg = Colors.white.withValues(alpha: 0.97);

  @override
  Widget build(BuildContext context) {
    if (ctrl.randomColorMode) {
      // Solid fill matches bubble — hides PageView neighbour bleed / ink remnants.
      return ColoredBox(color: _panelBg, child: const SizedBox.expand());
    }
    final p = UIConfig.colorPanelScale;
    return ColoredBox(
      color: _panelBg,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: 12 * p, vertical: 8 * p),
        child: Semantics(
          label: 'Random colour each action',
          button: true,
          excludeSemantics: true,
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(
              minimumSize: const Size(120, 48),
              splashFactory: NoSplash.splashFactory,
            ).copyWith(
              overlayColor: WidgetStateProperty.all(Colors.transparent),
            ),
            onPressed: () {
              context.read<AudioService>().playCanvasUiTap();
              final d = context.read<DrawingController>();
              d.setRandomColorMode(true);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!context.mounted) return;
                d.setOpenPanel(null);
              });
            },
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

// ── Color grid ────────────────────────────────────────────────────────────────

class _ColorGrid extends StatelessWidget {
  final List<Color> colors;
  final DrawingController ctrl;
  final double dotSz;
  final double spacing;
  final int cols;
  final double gridW;

  const _ColorGrid({
    required this.colors,
    required this.ctrl,
    required this.dotSz,
    required this.spacing,
    required this.cols,
    required this.gridW,
  });

  @override
  Widget build(BuildContext context) {
    final pad = 10.0 * UIConfig.colorPanelScale;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.all(pad),
      child: SizedBox(
        width: gridW,
        child: Wrap(
          spacing:    spacing,
          runSpacing: spacing,
          children: colors
              .map((c) => _ColorDot(color: c, ctrl: ctrl, dotSz: dotSz))
              .toList(),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  final DrawingController ctrl;
  final double dotSz;

  const _ColorDot({
    required this.color,
    required this.ctrl,
    required this.dotSz,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = ctrl.selectedColor == color && !ctrl.isRainbow;
    final isNeon     = AppColors.neonColors.contains(color);
    final sz         = isSelected ? dotSz : dotSz * 0.80;

    return GestureDetector(
      onTap: () {
        context.read<AudioService>().playCanvasUiTap();
        context.read<DrawingController>().selectColor(color);
      },
      child: SizedBox(
        width:  dotSz,
        height: dotSz,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: sz, height: sz,
            decoration: BoxDecoration(
              color:  color,
              shape:  BoxShape.circle,
              border: Border.all(
                color: isSelected
                    ? Colors.white
                    : (isNeon ? Colors.transparent : Colors.grey.shade300),
                width: isSelected ? 3.0 : 1.5,
              ),
              boxShadow: [
                if (isNeon)
                  BoxShadow(
                    color:      color.withValues(alpha: isSelected ? 1.0 : 0.7),
                    blurRadius: isSelected ? 22 : 14,
                    spreadRadius: isSelected ? 6 : 4,
                  ),
                if (isSelected && !isNeon)
                  BoxShadow(
                    color: color.withValues(alpha: 0.6),
                    blurRadius: 10, spreadRadius: 2,
                  ),
              ],
            ),
            child: isSelected
                ? Icon(
                    Icons.check_rounded,
                    size:  sz * 0.44,
                    color: ColorUtils.isLight(color)
                        ? Colors.black87
                        : Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

// ── Patterns grid ─────────────────────────────────────────────────────────────

class _PatternsGrid extends StatelessWidget {
  final DrawingController ctrl;
  final double cellSide;

  const _PatternsGrid({
    required this.ctrl,
    required this.cellSide,
  });

  @override
  Widget build(BuildContext context) {
    final selected = ctrl.selectedPatternIndex;
    const accent = Color(0xFFFF7043);
    final bucket = ctrl.selectedTool == Tool.fill;
    final side = cellSide;

    final scale = UIConfig.colorPanelScale;
    final gap = 6.0 * scale;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 8 * scale, vertical: 6 * scale),
      child: Wrap(
        spacing: gap,
        runSpacing: gap,
        alignment: WrapAlignment.center,
        children: List.generate(AssetPaths.patternImages.length, (i) {
          final isSelected = i == selected;
          return GestureDetector(
            onTap: () {
              context.read<AudioService>().playCanvasUiTap();
              final d = context.read<DrawingController>();
              d.selectPatternIndex(i);
              d.selectTool(Tool.patterns);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: side,
              height: side,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? accent : Colors.grey.shade300,
                  width: isSelected ? (bucket ? 2.5 : 3) : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.4),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ]
                    : [],
              ),
              child: Image.asset(
                AssetPaths.patternImages[i],
                width: side,
                height: side,
                fit: BoxFit.cover,
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── Arrow painter ─────────────────────────────────────────────────────────────

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  static const _fill   = Color(0xF7FFFFFF);
  static const _border = Color(0x22000000);

  @override
  void paint(Canvas canvas, Size size) {
    final fillPath = Path()
      ..moveTo(2, 2)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(2, size.height - 2)
      ..close();
    canvas.drawPath(fillPath, Paint()..color = _fill);

    final borderPaint = Paint()
      ..color       = _border
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawLine(
        const Offset(2, 2), Offset(size.width, size.height / 2), borderPaint);
    canvas.drawLine(
        Offset(size.width, size.height / 2),
        Offset(2, size.height - 2),
        borderPaint);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => false;
}

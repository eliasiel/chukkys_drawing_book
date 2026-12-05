import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_log.dart';
import '../../../core/utils/svg_aspect_ratio.dart';
import '../../../core/constants/asset_paths.dart';
import '../../../core/constants/ui_config.dart';
import '../../../core/constants/drawing_themes.dart';
import '../../../data/saved_drawings_store.dart';
import '../../../services/audio_service.dart';
import '../../free_drawing/free_drawing_papers.dart';
import '../domain/fill_action.dart';
import '../domain/tool.dart';
import '../drawing_controller.dart';
import '../services/canvas_render_service.dart';
import '../services/svg_ink_overlay.dart';
import 'widgets/brushes_panel.dart';
import 'widgets/colors_panel.dart';
import 'widgets/drawing_canvas.dart';
import 'widgets/left_tools_bar.dart';
import 'widgets/right_toolbar.dart';
import 'widgets/glyph_picker_strip.dart';
import 'widgets/picker_strip_entrance.dart';
import 'widgets/shape_picker_strip.dart';
import 'widgets/sticker_picker_strip.dart';

/// Root screen for the drawing experience.
///
/// Owns:
///   • [DrawingController]  — provided to the whole subtree via [ChangeNotifierProvider].
///   • [AnimationController] _wiggle — shared by [LeftToolsBar] (free mode), [RightToolbar], [BrushesPanel].
///   • [AudioService]       — app-wide via [Provider]; drawing track here, stopped on back.
///   • [GlobalKey]s for canvas & SVG boundary — passed to [DrawingCanvas].
///   • [_svgRaster]         — rasterised SVG snapshot used for flood-fill & thumbnails.
///   • [_svgInkOverlay]     — black ink only (transparent paper) for on-screen overlay.
class DrawingScreen extends StatefulWidget {
  final String? imagePath;
  final DrawingTheme? theme;
  final FreeDrawingPaper? paper;

  const DrawingScreen.thematic({
    super.key,
    required this.imagePath,
    required this.theme,
  }) : paper = null;

  const DrawingScreen.free({
    super.key,
    required this.paper,
  })  : imagePath = null,
        theme = null;

  bool get isFree => paper != null;

  Color? get freeCanvasColor => paper?.color;

  @override
  State<DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends State<DrawingScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // ── Keys ──────────────────────────────────────────────────────────────────
  final GlobalKey _canvasKey = GlobalKey();
  final GlobalKey _svgBgKey = GlobalKey();

  // ── State ─────────────────────────────────────────────────────────────────
  ui.Image? _svgRaster;
  ui.Image? _svgInkOverlay;
  double? _themedAspectRatio;
  late final AnimationController _wiggle;
  late final AnimationController _binPressAnim;
  final DrawingController _ctrl = DrawingController();

  /// Signals [DrawingCanvas] to clear after the bin press animation completes.
  final ValueNotifier<int> _clearWipeTick = ValueNotifier<int>(0);

  /// True between bin tap and [_clearWipeTick] fire — defers clear so the squeeze anim paints.
  bool _pendingBinClear = false;
  bool _restorationComplete = false;
  bool _leaving = false;
  int _saveRequest = 0;

  String get _saveKey => widget.isFree
      ? FreeDrawingSaveKeys.primary(widget.paper!.id)
      : widget.imagePath!;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _ctrl.setMusicMuted(context.read<AudioService>().isMuted);
    if (widget.isFree) {
      _ctrl.setSessionBaseColor(widget.freeCanvasColor!);
    }
    WidgetsBinding.instance.addObserver(this);
    _wiggle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    final binMs = UIConfig.binClearAnimationDurationMs;
    _binPressAnim = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: binMs > 0 ? binMs : 1),
    );
    _binPressAnim.addStatusListener(_onBinPressAnimStatus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AudioService>().play(AssetPaths.drawingMusic, volume: 0.4);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.isFree) {
        _loadSavedDrawing();
        return;
      }
      // Theming mode has no left strip — avoid rainbow / stamps / shape placement.
      _ctrl.exitPlacementModes();
      if (_ctrl.selectedTool == Tool.stamps ||
          _ctrl.selectedTool == Tool.rainbowTrail ||
          _ctrl.selectedTool == Tool.spray) {
        _ctrl.selectTool(Tool.pencil);
      }
      await _prepareThemedCanvas();
      _loadSavedDrawing();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_leaving) return;
    // Save on both transitions: inactive (loses focus) and paused (goes to background).
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_pendingBinClear) {
        _pendingBinClear = false;
        _onClearWipeCommitted();
      }
      _autoSave();
    }
  }

  @override
  void deactivate() {
    // Ensure the current paper slot is persisted when leaving the canvas.
    if (!_leaving) unawaited(_autoSave());
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wiggle.dispose();
    _binPressAnim.removeStatusListener(_onBinPressAnimStatus);
    _binPressAnim.dispose();
    _clearWipeTick.dispose();
    _svgRaster?.dispose();
    _svgRaster = null;
    _svgInkOverlay?.dispose();
    _svgInkOverlay = null;
    _ctrl.dispose();
    super.dispose();
  }

  // ── SVG rasterisation ─────────────────────────────────────────────────────

  /// Parses aspect ratio first so the canvas never lays out full-bleed then
  /// jumps to [AspectRatio]; rasterises after the first stable themed frame.
  Future<void> _prepareThemedCanvas() async {
    final path = widget.imagePath;
    if (path == null) return;
    try {
      final raw = await rootBundle.loadString(path);
      _themedAspectRatio = parseSvgAspectRatio(raw);
    } catch (e, st) {
      appLog('Themed aspect ratio ($path)', error: e, stackTrace: st);
    }
    if (!mounted) return;
    setState(() {});
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 32));
    if (!mounted) return;
    await _rasterizeSvg();
  }

  /// Captures the themed line-art layer for the overlay, bucket fill, and
  /// thumbnails. Retries until layout exists — a single short delay often missed
  /// the [RepaintBoundary], producing thumbs with fills only and no black paths.
  Future<void> _rasterizeSvg() async {
    if (widget.isFree) return;
    const maxAttempts = 16;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (!mounted) return;
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(
        Duration(milliseconds: attempt == 0 ? 24 : 56),
      );
      final boundary = _svgBgKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) continue;
      final sz = boundary.size;
      if (sz.width < 1 || sz.height < 1) continue;
      try {
        final image = await boundary.toImage(pixelRatio: 2.0);
        if (!mounted) {
          image.dispose();
          return;
        }
        final prev = _svgRaster;
        final prevInk = _svgInkOverlay;
        ui.Image? inkImage;
        final inkResult = await SvgInkOverlay.extract(image);
        if (inkResult != null && inkResult.looksValid) {
          inkImage = inkResult.image;
        } else {
          inkResult?.image.dispose();
        }
        if (!mounted) {
          image.dispose();
          inkImage?.dispose();
          return;
        }
        setState(() {
          _svgRaster = image;
          _svgInkOverlay = inkImage;
        });
        prev?.dispose();
        prevInk?.dispose();
        return;
      } catch (e, st) {
        appLog('SVG rasterize attempt $attempt', error: e, stackTrace: st);
      }
    }
    appLog(
      'SVG rasterize failed after $maxAttempts tries (thumbs may lack line art): '
      '${widget.imagePath}',
    );
  }

  /// Ensures a line-art snapshot exists before encoding thumbnails (thematic).
  Future<void> _ensureSvgRaster() async {
    if (widget.isFree || _svgRaster != null) return;
    await _rasterizeSvg();
  }

  // ── Saved state restoration ───────────────────────────────────────────────

  void _loadSavedDrawing() {
    if (!mounted) return;
    final revision = _ctrl.revision;
    final saved = widget.isFree
        ? FreeDrawingSaveKeys.loadState(widget.paper!)
        : SavedDrawingsStore.getState(_saveKey);
    if (saved == null) {
      _restorationComplete = true;
      return;
    }
    ui.decodeImageFromList(saved, (image) {
      if (!mounted) {
        image.dispose();
        return;
      }
      _restorationComplete = true;
      if (!_ctrl.isRevisionCurrent(revision)) {
        image.dispose();
        return;
      }
      _ctrl.restoreFromFillAction(FillAction(snapshot: image));
    });
  }

  // ── Toolbar actions ────────────────────────────────────────────────────────

  void _triggerWiggle() => _wiggle.forward(from: 0);

  void _onBinPressAnimStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_pendingBinClear) return;
    _pendingBinClear = false;
    if (!mounted) return;
    _clearWipeTick.value++;
  }

  /// Clears all drawing actions AND removes the saved state from disk so the
  /// blank canvas is correctly reflected when the app is reopened.
  /// Bin squeeze runs first unless [UIConfig.binClearAnimationDurationMs] is 0.
  Future<void> _deleteSavedDrawing() async {
    if (widget.isFree) {
      await FreeDrawingSaveKeys.deleteAll(widget.paper!);
    } else {
      await SavedDrawingsStore.delete(_saveKey);
    }
  }

  void _onClear() {
    _ctrl.invalidatePendingOperations();
    _saveRequest++;
    _restorationComplete = true;
    if (UIConfig.binClearAnimationDurationMs <= 0) {
      unawaited(_deleteSavedDrawing());
      if (_ctrl.actions.isNotEmpty) {
        _ctrl.clear();
      }
      return;
    }
    if (_ctrl.actions.isEmpty) {
      unawaited(_deleteSavedDrawing());
      _binPressAnim.forward(from: 0);
      return;
    }
    _pendingBinClear = true;
    _binPressAnim.forward(from: 0);
  }

  void _onClearWipeCommitted() {
    _ctrl.clear();
    unawaited(_deleteSavedDrawing());
  }

  void _toggleMusic() {
    final audio = context.read<AudioService>();
    unawaited(audio.toggleMute());
    _ctrl.setMusicMuted(audio.isMuted);
  }

  void _onUndo() {
    _ctrl.invalidatePendingOperations();
    if (_ctrl.actions.isEmpty) return;
    _ctrl.undo();
  }

  /// Saves the current drawing state silently (no navigation).
  Future<void> _autoSave() async {
    if (!_restorationComplete || _ctrl.isDisposed) return;
    final request = ++_saveRequest;
    final revision = _ctrl.revision;
    bool current() =>
        request == _saveRequest && _ctrl.isRevisionCurrent(revision);
    if (_ctrl.actions.isEmpty) {
      await _deleteSavedDrawing();
      return;
    }
    ui.Image? thumbImg;
    ui.Image? stateImg;
    try {
      final free = widget.isFree;
      if (!free) await _ensureSvgRaster();
      if (!current()) return;
      final actions = List<dynamic>.from(_ctrl.actions);
      thumbImg = await CanvasRenderService.renderOffscreen(
        canvasKey: _canvasKey,
        actions: actions,
        svgRaster: _svgRaster,
        svgInkOverlay: _svgInkOverlay,
        withSvg: true,
        freeBaseColor: free ? widget.freeCanvasColor : null,
      );
      if (!current()) return;
      stateImg = await CanvasRenderService.renderOffscreen(
        canvasKey: _canvasKey,
        actions: actions,
        svgRaster: _svgRaster,
        withSvg: false,
      );
      if (thumbImg == null || stateImg == null || !current()) return;
      final thumbBytes =
          await thumbImg.toByteData(format: ui.ImageByteFormat.png);
      final stateBytes =
          await stateImg.toByteData(format: ui.ImageByteFormat.png);
      if (thumbBytes == null || stateBytes == null || !current()) return;
      final saved = await SavedDrawingsStore.save(
        _saveKey,
        thumb: thumbBytes.buffer.asUint8List(),
        state: stateBytes.buffer.asUint8List(),
      );
      if (saved && free && widget.paper != null) {
        FreeDrawingSaveKeys.dropLegacySlots(widget.paper!);
        await SavedDrawingsStore.flush();
      }
    } catch (e) {
      appLog('Auto-save failed', error: e);
    } finally {
      thumbImg?.dispose();
      stateImg?.dispose();
    }
  }

  Future<void> _backToSelect() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    _ctrl.invalidatePendingOperations();
    if (_pendingBinClear) {
      _pendingBinClear = false;
      _onClearWipeCommitted();
    }
    context.read<AudioService>().playMenuUiTap();
    int revision;
    do {
      revision = _ctrl.revision;
      await _autoSave();
    } while (mounted && revision != _ctrl.revision);
    if (!mounted) return;
    context.read<AudioService>().notifyExitedDrawingCanvas();
    await context.read<AudioService>().playIntroMenuForNavigationLayer();
    if (!mounted) return;
    Navigator.pop(context);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final barW = (h * 0.26).clamp(78.0, 108.0);
    final imageBackDim = (h * UIConfig.imageBackBtnMul)
        .clamp(UIConfig.imageBackBtnMin, UIConfig.imageBackBtnMax);
    final themedLargeBackDim = (h * UIConfig.toolbarLargeBtnMul)
            .clamp(UIConfig.toolbarLargeBtnMin, UIConfig.toolbarLargeBtnMax) *
        0.86;
    final free = widget.isFree;
    // Free: image-select back; themed: large back matches brushes / bucket size.
    final topBarClearance =
        free ? (8.0 + imageBackDim + 6.0) : (4.0 + themedLargeBackDim + 6.0);
    final frame =
        widget.isFree ? const Color(0xFF78909C) : widget.theme!.cardColor;

    final canvasLeftPad = free ? (4 + barW + 4) : 4.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToSelect();
      },
      child: ChangeNotifierProvider.value(
        value: _ctrl,
        builder: (context, child) =>
            AbsorbPointer(absorbing: _leaving, child: child),
        child: Scaffold(
          backgroundColor:
              widget.isFree ? const Color(0xFFECEFF1) : Colors.transparent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (!widget.isFree)
                Positioned.fill(
                  child: IgnorePointer(
                    child: SvgPicture.asset(
                      AssetPaths.canvasBg,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Color(0xFFFFFFFF),
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Consumer<DrawingController>(
                  builder: (_, ctrl, __) => Stack(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (free)
                            Padding(
                              padding: EdgeInsets.only(
                                left: 4,
                                top: topBarClearance,
                                bottom: 4,
                              ),
                              child: _LeftToolsBarEntrance(
                                child: LeftToolsBar(
                                  screenH: h,
                                  barW: barW,
                                  wiggleCtrl: _wiggle,
                                  onToolSelected: _triggerWiggle,
                                ),
                              ),
                            ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4,
                                horizontal: 4,
                              ),
                              child: widget.isFree
                                  ? DrawingCanvas(
                                      canvasKey: _canvasKey,
                                      svgBgKey: _svgBgKey,
                                      svgRaster: null,
                                      frameColor: frame,
                                      freeBaseColor: widget.freeCanvasColor!,
                                      stickerIndex: ctrl.selectedStickerIndex,
                                      clearWipeTick: _clearWipeTick,
                                      onClearWipeCommitted:
                                          _onClearWipeCommitted,
                                    )
                                  : DrawingCanvas(
                                      canvasKey: _canvasKey,
                                      svgBgKey: _svgBgKey,
                                      imagePath: widget.imagePath!,
                                      svgAspectRatio: _themedAspectRatio,
                                      svgRaster: _svgRaster,
                                      svgInkOverlay: _svgInkOverlay,
                                      frameColor: frame,
                                      stickerIndex: ctrl.selectedStickerIndex,
                                      clearWipeTick: _clearWipeTick,
                                      onClearWipeCommitted:
                                          _onClearWipeCommitted,
                                    ),
                            ),
                          ),
                          RightToolbar(
                            screenH: h,
                            barW: barW,
                            wiggleCtrl: _wiggle,
                            binPressAnim: _binPressAnim,
                            onClear: _onClear,
                            onToggleMusic: _toggleMusic,
                            onUndo: _onUndo,
                            onToolSelected: _triggerWiggle,
                            showUndoButton: free,
                          ),
                        ],
                      ),
                      if (ctrl.openPanel != null ||
                          ctrl.shapeGlyphStripPickingOnly)
                        Positioned(
                          left: canvasLeftPad,
                          top: 0,
                          bottom: 0,
                          right: barW + 4,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              context.read<AudioService>().playCanvasUiTap();
                              final picking = ctrl.shapeGlyphStripPickingOnly;
                              ctrl.setOpenPanel(null);
                              if (picking) {
                                ctrl.exitPlacementModes();
                              }
                            },
                            child: const SizedBox.expand(),
                          ),
                        ),
                      if (ctrl.openPanel == 'brushes')
                        BrushesPanel(
                          screenH: h,
                          barW: barW,
                          wiggleCtrl: _wiggle,
                          onToolSelected: _triggerWiggle,
                          showSprayBrush: free,
                          showRainbowBrush: free,
                        ),
                      if (ctrl.openPanel == 'colors')
                        ColorsPanel(screenH: h, barW: barW),
                      if (free)
                        Positioned(
                          left: canvasLeftPad,
                          right: barW + 4,
                          bottom: 6,
                          child: PickerStripEntrance(
                            visible: ctrl.stickerPickerStripVisible,
                            child: StickerPickerStrip(screenH: h),
                          ),
                        ),
                      if (free)
                        Positioned(
                          left: canvasLeftPad,
                          right: barW + 4,
                          bottom: 6,
                          child: PickerStripEntrance(
                            visible: ctrl.glyphPickerStripVisible,
                            child: GlyphPickerStrip(screenH: h),
                          ),
                        ),
                      if (free)
                        Positioned(
                          left: canvasLeftPad,
                          right: barW + 4,
                          bottom: 6,
                          child: PickerStripEntrance(
                            visible: ctrl.shapePickerStripVisible,
                            child: ShapePickerStrip(screenH: h),
                          ),
                        ),
                      Positioned(
                        left: free ? 8 : 4,
                        top: free ? 8 : 4,
                        child: free
                            ? ImageSelectStyleBackButton(
                                screenH: h,
                                onTap: _backToSelect,
                              )
                            : ThemedCanvasLargeBackButton(
                                screenH: h,
                                onTap: _backToSelect,
                              ),
                      ),
                      if (!free)
                        Positioned(
                          left: 4,
                          top: 4 + themedLargeBackDim + 8,
                          child: IgnorePointer(
                            ignoring: ctrl.actions.isEmpty,
                            child: Opacity(
                              opacity: ctrl.actions.isEmpty ? 0.35 : 1.0,
                              child: ThemedCanvasLargeBackButton(
                                screenH: h,
                                asset: AssetPaths.undoIcon,
                                onTap: () {
                                  context
                                      .read<AudioService>()
                                      .playCanvasUiTap();
                                  _onUndo();
                                },
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slide + fade when the free-canvas left toolbar first appears (stable vs rebuilds).
class _LeftToolsBarEntrance extends StatefulWidget {
  final Widget child;

  const _LeftToolsBarEntrance({required this.child});

  @override
  State<_LeftToolsBarEntrance> createState() => _LeftToolsBarEntranceState();
}

class _LeftToolsBarEntranceState extends State<_LeftToolsBarEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: UIConfig.leftToolbarAnimationMs),
  )..forward();

  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (_, __) {
        final v = _t.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-16 * (1 - v), 0),
            child: widget.child,
          ),
        );
      },
    );
  }
}

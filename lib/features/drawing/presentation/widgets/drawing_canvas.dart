import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/app_log.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/rainbow_trail.dart';
import '../../../../core/constants/ui_config.dart';
import '../../../../services/audio_service.dart';
import '../../../../core/utils/rasterize_svg.dart';
import '../../../../core/utils/svg_aspect_ratio.dart';
import '../../domain/fill_action.dart';
import '../../domain/glyph_shape_painting.dart';
import '../../domain/shape_paths.dart';
import '../../domain/stroke.dart' show SimpleShape, Stroke;
import '../../domain/tool.dart';
import '../../drawing_controller.dart';
import '../../services/canvas_render_service.dart';
import '../../services/fill_controller.dart';
import '../../services/flood_fill_service.dart';
import '../../services/rainbow_trail_sampler.dart';
import 'drawing_painter.dart';
import 'shape_picker_palette.dart';
import 'star_trail_painter.dart';

/// The interactive drawing surface.
///
/// Responsibilities:
///   • Renders the SVG background, user strokes, and fill snapshots.
///   • Handles 1-finger draw; 2-finger pinch adjusts brush size (no zoom) and
///     shows a ring matching the current brush diameter at the pinch focal point.
///   • Executes flood-fill on tap when [Tool.fill] is active (optional vertical reveal —
///     see [UIConfig.bucketFillRevealDurationMs], 0 = instant).
///   • Shows a circular brush cursor and a GPU-light star particle trail while drawing.
class DrawingCanvas extends StatefulWidget {
  final GlobalKey canvasKey;
  final GlobalKey svgBgKey;

  /// Themed coloring page asset; null for the free-drawing mode.
  final String? imagePath;
  final ui.Image? svgRaster;

  /// Black ink only (transparent paper) — composited on top of strokes without white halos.
  final ui.Image? svgInkOverlay;

  /// Theme-colored frame + inner highlight drawn tight around the SVG (not the letterbox).
  final Color frameColor;

  /// When set (themed), avoids a full-bleed frame before aspect ratio is known.
  final double? svgAspectRatio;

  /// Fills the draw area; null when [imagePath] is set.
  final Color? freeBaseColor;

  /// Selected entry in [AssetPaths.stickerPaths] for the stamp tool.
  final int stickerIndex;

  /// Increment to play a vertical “paper wipe” before [onClearWipeCommitted] runs.
  final ValueNotifier<int>? clearWipeTick;

  /// Called when the wipe animation finishes; should clear actions / disk.
  final VoidCallback? onClearWipeCommitted;

  const DrawingCanvas({
    super.key,
    required this.canvasKey,
    required this.svgBgKey,
    this.imagePath,
    required this.svgRaster,
    this.svgInkOverlay,
    required this.frameColor,
    this.svgAspectRatio,
    this.freeBaseColor,
    required this.stickerIndex,
    this.clearWipeTick,
    this.onClearWipeCommitted,
  }) : assert(
          (imagePath != null) != (freeBaseColor != null),
        );

  bool get isFree => freeBaseColor != null;

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas>
    with TickerProviderStateMixin {
  /// Bucket fill: vertical band expands from tap Y (up + down).
  late final AnimationController _fillRevealCtrl;
  FillAction? _revealingFill;
  Offset _verticalRevealOrigin = Offset.zero;

  /// Low-cost repeating clock for star particles (repaint only, no per-frame setState).
  late final AnimationController _trailTick;
  final List<StarParticle> _trailParticles = [];
  final math.Random _trailRandom = math.Random();
  static const StarTrailConfig _trailConfig = StarTrailConfig();
  Offset? _trailLastEmit;

  /// True while two pointers are down (pinch = brush size, not drawing).
  bool _isPinchSizing = false;

  /// Previous frame [ScaleUpdateDetails.scale] for incremental pinch.
  double? _pinchPrevScale;

  /// Focal point for the live brush-diameter ring during pinch-resize.
  Offset? _pinchBrushPreviewCenter;

  Offset? _cursorPos;
  bool _isDrawing = false;

  /// Reference to the stroke currently being drawn (already inside ctrl.actions).
  Stroke? _currentStroke;

  /// Set on scale-start for fill/patterns; cleared if the pointer moves.
  /// Used to detect a "tap" without relying on onTapUp competing with scale.
  Offset? _pendingFillPoint;

  /// Drag to size a placed shape; canvas-space A→B (null until hold or drag).
  Offset? _shapeDragA;
  Offset? _shapeDragB;

  /// First pointer-down for shape mode (tap vs hold/drag).
  Offset? _shapePointerDown;
  Stopwatch? _shapeDownWatch;
  double _shapeMaxMove = 0;
  Timer? _shapeHoldTimer;

  /// Long-press fired: same as drag mode with A=B until finger moves.
  bool _shapeHoldSizing = false;

  /// Raster cache for [AssetPaths.stickerPaths] (lazy-filled).
  final List<ui.Image?> _stickerRasterCache =
      List<ui.Image?>.filled(AssetPaths.stickerPaths.length, null);

  bool _scheduledStickerPrime = false;

  /// Minimum movement (screen px) before a patterns touch becomes a stroke
  /// instead of a tap-to-fill.
  static const double _patternDragThreshold = 8.0;

  /// Fill is cancelled only after movement past this — [GestureDetector] scale
  /// updates still fire on a plain tap, so clearing on every update broke fills.
  static const double _fillMoveCancelThreshold = 20.0;
  static const double _minShapeRectPixels = 12.0;

  /// Loaded pattern tile images — populated asynchronously at startup.
  final List<ui.Image> _patternImages = [];

  /// Parsed from SVG so gestures / drawable layer match [BoxFit.contain] bounds.
  double? _svgAspectRatio;

  final RainbowTrailSampler _rainbowSampler = RainbowTrailSampler();

  @override
  void initState() {
    super.initState();
    final revealMs = UIConfig.bucketFillRevealDurationMs;
    _fillRevealCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: revealMs > 0 ? revealMs : 1),
    );
    _fillRevealCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _revealingFill = null;
          _verticalRevealOrigin = Offset.zero;
        });
      }
    });

    widget.clearWipeTick?.addListener(_onClearWipeTick);

    _trailTick = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onTrailPhysicsTick);

    _loadPatternImages();
    if (widget.imagePath != null) {
      if (widget.svgAspectRatio == null) {
        _loadSvgAspectRatio();
      }
    } else {
      // Free canvas: fill the layout area (no letterbox aspect).
      setState(() => _svgAspectRatio = null);
    }
  }

  double? get _effectiveAspectRatio => widget.svgAspectRatio ?? _svgAspectRatio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_scheduledStickerPrime) {
      _scheduledStickerPrime = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _ensureStickerRaster(widget.stickerIndex);
      });
    }
  }

  void _onClearWipeTick() {
    if (!mounted) return;
    final ctrl = context.read<DrawingController>();
    if (ctrl.actions.isEmpty) return;
    // No canvas overlay — avoids a full-frame paper wipe hiding line art. Bin
    // button scale animation is handled on [RightToolbar].
    widget.onClearWipeCommitted?.call();
  }

  @override
  void didUpdateWidget(covariant DrawingCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clearWipeTick != widget.clearWipeTick) {
      oldWidget.clearWipeTick?.removeListener(_onClearWipeTick);
      widget.clearWipeTick?.addListener(_onClearWipeTick);
    }
    if (oldWidget.stickerIndex != widget.stickerIndex) {
      _ensureStickerRaster(widget.stickerIndex);
    }
    if (oldWidget.imagePath != widget.imagePath) {
      _svgAspectRatio = null;
      if (widget.imagePath != null) {
        _loadSvgAspectRatio();
      } else {
        setState(() => _svgAspectRatio = null);
      }
    }
  }

  Future<void> _loadSvgAspectRatio() async {
    final p = widget.imagePath;
    if (p == null) return;
    try {
      final raw = await rootBundle.loadString(p);
      final ar = parseSvgAspectRatio(raw);
      if (!mounted) return;
      setState(() => _svgAspectRatio = ar);
    } catch (e) {
      appLog('SVG aspect ratio failed ($p)', error: e);
    }
  }

  static Future<ui.Image> _decodeImageFromBundleBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  Future<void> _ensureStickerRaster(int index) async {
    if (!mounted) return;
    if (index < 0 || index >= AssetPaths.stickerPaths.length) return;
    if (_stickerRasterCache[index] != null) return;
    final path = AssetPaths.stickerPaths[index];
    // Sticker SVGs are 512×512 — rasterize at native edge for crisp stamps.
    var img = await rasterizeSvgAsset(path, maxEdge: 512, context: context);
    img ??= await _proceduralStampImage();
    if (!mounted) return;
    setState(() => _stickerRasterCache[index] = img);
  }

  /// Fallback chip if an SVG fails to rasterize.
  static Future<ui.Image> _proceduralStampImage() async {
    const size = 64.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
    );
    final paint = ui.Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFFEC407A);
    final r = ui.RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, 2, size - 4, size - 4),
      const Radius.circular(8),
    );
    canvas.drawRRect(r, paint);
    final picture = recorder.endRecording();
    return picture.toImage(64, 64);
  }

  Future<void> _loadPatternImages() async {
    for (final path in AssetPaths.patternImages) {
      try {
        final data = await rootBundle.load(path);
        final img = await _decodeImageFromBundleBytes(
          data.buffer.asUint8List(),
        );
        if (mounted) setState(() => _patternImages.add(img));
      } catch (e) {
        appLog('Pattern load failed ($path)', error: e);
      }
    }
  }

  // ── Coordinate helpers ─────────────────────────────────────────────────────

  void _onTrailPhysicsTick() {
    StarTrailPainter.tickParticles(_trailParticles, 1 / 60.0, _trailConfig);
    if (_trailParticles.isEmpty && !_isDrawing) {
      _trailTick.stop();
    }
  }

  Color _starStrokeColor(DrawingController ctrl) {
    if (ctrl.selectedTool == Tool.eraser) {
      return Colors.white;
    }
    if (ctrl.selectedTool == Tool.rainbowTrail) {
      return _rainbowStarHue(ctrl);
    }
    return ctrl.selectedColor;
  }

  /// Star tint matches the hue at the end of the current rainbow-stroke path.
  Color _rainbowStarHue(DrawingController ctrl) {
    if (ctrl.actions.isEmpty) {
      return RainbowTrailPaint.colorAtPathDistance(0);
    }
    final a = ctrl.actions.last;
    if (a is! Stroke || !a.isRainbowTrail || a.points.isEmpty) {
      return RainbowTrailPaint.colorAtPathDistance(0);
    }
    var d = 0.0;
    for (var i = 1; i < a.points.length; i++) {
      d += (a.points[i] - a.points[i - 1]).distance;
    }
    return RainbowTrailPaint.colorAtPathDistance(d);
  }

  void _emitStarTrail(Offset screenPos, DrawingController ctrl) {
    if (!_isDrawing) return;
    if (ctrl.selectedTool == Tool.fill ||
        ctrl.selectedTool == Tool.bin ||
        ctrl.selectedTool == Tool.stamps ||
        ctrl.shapePlacementKind != null ||
        ctrl.glyphPlacementChar != null) {
      return;
    }
    if (!_trailTick.isAnimating) {
      _trailTick.repeat();
    }
    final c = _starStrokeColor(ctrl);
    final last = _trailLastEmit;
    _trailLastEmit = screenPos;
    if (last != null) {
      final s = _currentStroke;
      if (s != null && s.isRainbowTrail && s.points.length >= 2) {
        final d0 = pathDistanceAtStartOfLastSegment(s.points);
        StarTrailPainter.spawnAlongSegmentDistanceColored(
          _trailParticles,
          last,
          screenPos,
          d0,
          RainbowTrailPaint.colorAtPathDistance,
          _trailRandom,
          _trailConfig,
        );
      } else {
        StarTrailPainter.spawnAlongSegment(
          _trailParticles,
          last,
          screenPos,
          c,
          _trailRandom,
          _trailConfig,
        );
      }
    } else if (ctrl.selectedTool == Tool.rainbowTrail) {
      StarTrailPainter.spawnAt(
        _trailParticles,
        screenPos,
        RainbowTrailPaint.colorAtPathDistance(0),
        _trailRandom,
        _trailConfig,
      );
    } else {
      StarTrailPainter.spawnAt(
        _trailParticles,
        screenPos,
        c,
        _trailRandom,
        _trailConfig,
      );
    }
  }

  Offset _toCanvasPos(Offset screenPos) => screenPos;

  String? _drawingSfxPath(
    DrawingController ctrl, {
    required bool patternRegionFill,
  }) {
    if (patternRegionFill) return AssetPaths.sfxBrushAction;
    return switch (ctrl.selectedTool) {
      Tool.stamps => AssetPaths.sfxStickerAction,
      Tool.pencil => AssetPaths.sfxPencilAction,
      Tool.brush => AssetPaths.sfxBrushAction,
      Tool.crayon => AssetPaths.sfxBrushAction,
      Tool.spray => AssetPaths.sfxSprayAction,
      Tool.glow => AssetPaths.sfxNeonAction,
      Tool.eraser => AssetPaths.sfxEraserAction,
      Tool.fill => AssetPaths.sfxBucketAction,
      Tool.rainbowTrail => AssetPaths.sfxRainbowAction,
      Tool.patterns => AssetPaths.sfxBrushAction,
      Tool.bin => null,
    };
  }

  void _fireDrawingSfx(
    DrawingController ctrl, {
    required bool patternRegionFill,
  }) {
    final p = _drawingSfxPath(ctrl, patternRegionFill: patternRegionFill);
    if (p == null || !mounted) return;
    unawaited(context.read<AudioService>().playSfx(p));
  }

  Rect _normalizeRect(Offset a, Offset b) {
    return Rect.fromLTRB(
      a.dx < b.dx ? a.dx : b.dx,
      a.dy < b.dy ? a.dy : b.dy,
      a.dx < b.dx ? b.dx : a.dx,
      a.dy < b.dy ? b.dy : a.dy,
    );
  }

  // ── Gesture handlers ───────────────────────────────────────────────────────

  void _onScaleStart(ScaleStartDetails d) {
    final ctrl = context.read<DrawingController>();
    if (ctrl.shapeGlyphStripPickingOnly) return;

    if (d.pointerCount > 1) {
      final stroke = _currentStroke;
      if (stroke != null) {
        ctrl.abandonStrokeIfLast(stroke);
      }
      _currentStroke = null;
      _pendingFillPoint = null;
      _shapeDragA = null;
      _shapeDragB = null;
      _shapePointerDown = null;
      _shapeDownWatch = null;
      _shapeMaxMove = 0;
      _shapeHoldTimer?.cancel();
      _shapeHoldTimer = null;
      _shapeHoldSizing = false;
      _trailLastEmit = null;
      _isPinchSizing = true;
      _pinchPrevScale = null;
      setState(() {
        _cursorPos = null;
        _isDrawing = false;
        _pinchBrushPreviewCenter = d.localFocalPoint;
      });
      return;
    }

    _isPinchSizing = false;

    if (ctrl.selectedTool == Tool.bin) {
      _pendingFillPoint = null;
      _shapeDragA = null;
      _shapeDragB = null;
      _shapePointerDown = null;
      _shapeDownWatch = null;
      _shapeMaxMove = 0;
      _shapeHoldTimer?.cancel();
      _shapeHoldTimer = null;
      _shapeHoldSizing = false;
      return;
    }

    // Fill: save the tap point; fill runs in _onScaleEnd if the pointer never moved.
    if (ctrl.selectedTool == Tool.fill) {
      _pendingFillPoint = d.localFocalPoint;
      return;
    }

    // Patterns: tap → pattern fill; drag → pattern stroke (same pending point until drag).
    if (ctrl.selectedTool == Tool.patterns) {
      _pendingFillPoint = d.localFocalPoint;
      return;
    }

    if (ctrl.shapePlacementKind != null || ctrl.glyphPlacementChar != null) {
      _shapeHoldTimer?.cancel();
      _shapeHoldTimer = null;
      _shapePointerDown = d.localFocalPoint;
      _shapeDownWatch = Stopwatch()..start();
      _shapeMaxMove = 0;
      _shapeHoldSizing = false;
      _shapeDragA = null;
      _shapeDragB = null;
      setState(() {
        _cursorPos = d.localFocalPoint;
        _isDrawing = true;
      });
      _shapeHoldTimer = Timer(
        Duration(milliseconds: UIConfig.shapePlacementHoldMs),
        () {
          if (!mounted || _shapePointerDown == null) return;
          setState(() {
            _shapeHoldSizing = true;
            _shapeDragA = _shapePointerDown;
            _shapeDragB = _shapePointerDown;
          });
        },
      );
      return;
    }

    if (ctrl.selectedTool == Tool.stamps) {
      _pendingFillPoint = null;
      final si = ctrl.selectedStickerIndex.clamp(
        0,
        AssetPaths.stickerPaths.length - 1,
      );
      final raster = _stickerRasterCache[si];
      if (raster == null) return;
      ctrl.rollRandomColorIfMode();
      final stroke = ctrl.createStroke()..stampImage = raster;
      final canvasPos = _toCanvasPos(d.localFocalPoint);
      stroke.points.add(canvasPos);
      ctrl.addAction(stroke);
      _fireDrawingSfx(ctrl, patternRegionFill: false);
      // One sticker per touch; no follow-up draw state, no star trail, no brush ring.
      setState(() {
        _cursorPos = null;
        _isDrawing = false;
        _currentStroke = null;
      });
      return;
    }

    _pendingFillPoint = null;
    _trailLastEmit = null;
    ctrl.rollRandomColorIfMode();
    final canvasPos = _toCanvasPos(d.localFocalPoint);
    final stroke = ctrl.createStroke();
    if (ctrl.selectedTool == Tool.rainbowTrail) {
      _rainbowSampler.reset();
      for (final p in _rainbowSampler.extend(stroke.points, canvasPos)) {
        stroke.points.add(p);
      }
    } else {
      stroke.points.add(canvasPos);
    }

    _currentStroke = stroke;
    ctrl.addAction(stroke);
    _fireDrawingSfx(ctrl, patternRegionFill: false);
    setState(() {
      _cursorPos = d.localFocalPoint;
      _isDrawing = true;
    });
    _emitStarTrail(d.localFocalPoint, ctrl);
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final stripCtrl = context.read<DrawingController>();
    if (stripCtrl.shapeGlyphStripPickingOnly) {
      return;
    }

    if (_isPinchSizing || d.pointerCount > 1) {
      if (d.pointerCount > 1) {
        setState(() {
          _pinchBrushPreviewCenter = d.localFocalPoint;
          _isPinchSizing = true;
        });
      }
      final ctrl = context.read<DrawingController>();
      final scale = d.scale;
      if (scale.isFinite && scale > 0) {
        final prev = _pinchPrevScale;
        _pinchPrevScale = scale;
        if (prev != null && prev > 0) {
          final ratio = scale / prev;
          if (ratio.isFinite && ratio > 0 && (ratio - 1.0).abs() > 0.0015) {
            if (ctrl.shapePlacementKind != null ||
                ctrl.glyphPlacementChar != null) {
              ctrl.adjustShapeOutlineSize((ratio - 1.0) * 2.8);
            } else if (ctrl.selectedTool != Tool.stamps) {
              // Pinch out → larger brush; pinch in → smaller (matches +/- buttons).
              ctrl.adjustBrushSize((ratio - 1.0) * 2.8);
            }
          }
        }
      }
      return;
    }
    final ctrl = context.read<DrawingController>();

    if (ctrl.selectedTool == Tool.fill) {
      final pending = _pendingFillPoint;
      if (pending != null &&
          (d.localFocalPoint - pending).distance > _fillMoveCancelThreshold) {
        _pendingFillPoint = null;
      }
      return;
    }

    if (ctrl.selectedTool == Tool.bin) {
      return;
    }

    if (ctrl.shapePlacementKind != null || ctrl.glyphPlacementChar != null) {
      final down = _shapePointerDown;
      if (down != null) {
        final moved = (d.localFocalPoint - down).distance;
        if (moved > _shapeMaxMove) {
          _shapeMaxMove = moved;
        }
        if (!_shapeHoldSizing && moved > UIConfig.shapePlacementDragSlop) {
          _shapeHoldTimer?.cancel();
          _shapeHoldTimer = null;
          setState(() {
            _shapeDragA = down;
            _shapeDragB = d.localFocalPoint;
            _cursorPos = d.localFocalPoint;
            _isDrawing = true;
          });
        } else if (_shapeHoldSizing && _shapeDragA != null) {
          setState(() {
            _shapeDragB = d.localFocalPoint;
            _cursorPos = d.localFocalPoint;
            _isDrawing = true;
          });
        } else {
          setState(() {
            _cursorPos = d.localFocalPoint;
            _isDrawing = true;
          });
        }
      }
      return;
    }

    // Patterns: movement past threshold starts a stroke from the original touch.
    if (ctrl.selectedTool == Tool.patterns) {
      final pending = _pendingFillPoint;
      if (pending != null) {
        if ((d.localFocalPoint - pending).distance < _patternDragThreshold) {
          return;
        }
        _pendingFillPoint = null;
        _trailLastEmit = null;
        final canvasStart = _toCanvasPos(pending);
        final stroke = ctrl.createStroke()..points.add(canvasStart);
        if (_patternImages.isNotEmpty) {
          stroke.patternImage =
              _patternImages[ctrl.selectedPatternIndex % _patternImages.length];
        }
        _currentStroke = stroke;
        ctrl.addAction(stroke);
        _fireDrawingSfx(ctrl, patternRegionFill: false);
        stroke.points.add(_toCanvasPos(d.localFocalPoint));
        ctrl.notifyStrokeUpdate();
        setState(() {
          _cursorPos = d.localFocalPoint;
          _isDrawing = true;
        });
        _emitStarTrail(d.localFocalPoint, ctrl);
        return;
      }
      _currentStroke?.points.add(_toCanvasPos(d.localFocalPoint));
      ctrl.notifyStrokeUpdate();
      setState(() => _cursorPos = d.localFocalPoint);
      _emitStarTrail(d.localFocalPoint, ctrl);
      return;
    }

    if (ctrl.selectedTool == Tool.stamps) {
      return;
    }

    if (ctrl.selectedTool == Tool.rainbowTrail && _currentStroke != null) {
      final raw = _toCanvasPos(d.localFocalPoint);
      for (final p in _rainbowSampler.extend(_currentStroke!.points, raw)) {
        _currentStroke!.points.add(p);
      }
      ctrl.notifyStrokeUpdate();
      setState(() => _cursorPos = d.localFocalPoint);
      _emitStarTrail(d.localFocalPoint, ctrl);
      return;
    }

    _currentStroke?.points.add(_toCanvasPos(d.localFocalPoint));
    ctrl.notifyStrokeUpdate();
    setState(() => _cursorPos = d.localFocalPoint);
    _emitStarTrail(d.localFocalPoint, ctrl);
  }

  void _onScaleEnd(ScaleEndDetails d) {
    final ctrlStrip = context.read<DrawingController>();
    if (ctrlStrip.shapeGlyphStripPickingOnly) {
      _isPinchSizing = false;
      _pinchPrevScale = null;
      return;
    }

    _isPinchSizing = false;
    _pinchPrevScale = null;
    _shapeHoldTimer?.cancel();
    _shapeHoldTimer = null;

    final shapeDown = _shapePointerDown;
    final shapeWatch = _shapeDownWatch;
    final shapeMaxMove = _shapeMaxMove;
    final da = _shapeDragA;
    final db = _shapeDragB;

    _shapePointerDown = null;
    _shapeDownWatch = null;
    _shapeMaxMove = 0;
    _shapeHoldSizing = false;
    _shapeDragA = null;
    _shapeDragB = null;

    final stroke = _currentStroke;
    final burstAt = _cursorPos;
    _currentStroke = null;

    if (stroke != null && burstAt != null) {
      final ctrl = context.read<DrawingController>();
      if (!stroke.isStampStroke &&
          ctrl.selectedTool != Tool.fill &&
          ctrl.selectedTool != Tool.bin) {
        if (stroke.isRainbowTrail && stroke.points.isNotEmpty) {
          final dEnd = totalPathDistance(stroke.points);
          StarTrailPainter.burstDistanceColored(
            _trailParticles,
            burstAt,
            dEnd,
            RainbowTrailPaint.colorAtPathDistance,
            _trailRandom,
            _trailConfig,
          );
        } else {
          StarTrailPainter.burst(
            _trailParticles,
            burstAt,
            _starStrokeColor(ctrl),
            _trailRandom,
            _trailConfig,
          );
        }
        if (!_trailTick.isAnimating) {
          _trailTick.repeat();
        }
      }
    }

    _trailLastEmit = null;
    setState(() {
      _cursorPos = null;
      _isDrawing = false;
      _pinchBrushPreviewCenter = null;
    });

    final ctrlShape = context.read<DrawingController>();
    final shapeKind = ctrlShape.shapePlacementKind;
    final glyphCh = ctrlShape.glyphPlacementChar;
    if ((shapeKind != null || glyphCh != null) && shapeDown != null) {
      ctrlShape.rollRandomColorIfMode();
      final elapsed = shapeWatch?.elapsedMilliseconds ?? 9999;
      final quickTap = da == null &&
          db == null &&
          elapsed <= UIConfig.shapePlacementTapMaxMs &&
          shapeMaxMove <= UIConfig.shapePlacementTapMoveSlop;
      if (quickTap) {
        final s = UIConfig.defaultTapShapeSize;
        final rect = Rect.fromCenter(
          center: _toCanvasPos(shapeDown),
          width: s,
          height: s,
        );
        if (glyphCh != null) {
          ctrlShape.addAction(ctrlShape.createGlyphStroke(rect, glyphCh));
        } else {
          ctrlShape.addAction(ctrlShape.createShapeStroke(rect, shapeKind!));
        }
        unawaited(
            context.read<AudioService>().playSfx(AssetPaths.sfxPencilAction));
      } else if (da != null && db != null) {
        var rect = _normalizeRect(
          _toCanvasPos(da),
          _toCanvasPos(db),
        );
        if (rect.width < _minShapeRectPixels ||
            rect.height < _minShapeRectPixels) {
          final c = rect.center;
          final s = UIConfig.defaultTapShapeSize;
          rect = Rect.fromCenter(
            center:
                (c.dx.isFinite && c.dy.isFinite) ? c : _toCanvasPos(shapeDown),
            width: s,
            height: s,
          );
        }
        if (glyphCh != null) {
          ctrlShape.addAction(ctrlShape.createGlyphStroke(rect, glyphCh));
        } else {
          ctrlShape.addAction(ctrlShape.createShapeStroke(rect, shapeKind!));
        }
        unawaited(
            context.read<AudioService>().playSfx(AssetPaths.sfxPencilAction));
      }
    }

    // If a fill/pattern tap was pending and the pointer didn't drag, do fill.
    final fillPoint = _pendingFillPoint;
    _pendingFillPoint = null;
    if (fillPoint != null) {
      _doFill(fillPoint);
      return;
    }

    // Bake the completed stroke into a static FillAction image so the painter
    // never has to re-run drawPath + MaskFilter.blur for it again.
    if (stroke != null) _bakeStrokeAsync(stroke);
  }

  /// Renders [stroke] into a single [FillAction] image and replaces the stroke
  /// in the actions list (performance baking — no region masking).
  Future<void> _bakeStrokeAsync(Stroke stroke) async {
    if (stroke.simpleShape != null) return;
    final boundary = widget.canvasKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return;

    final size = boundary.size;
    final recorder = ui.PictureRecorder();
    final offCanvas = Canvas(recorder);

    DrawingPainter(
      actions: [stroke],
      svgOverlay: null,
    ).paint(offCanvas, size);

    final bakedImage = await recorder
        .endRecording()
        .toImage(size.width.round(), size.height.round());

    if (mounted) {
      context
          .read<DrawingController>()
          .replaceAction(stroke, FillAction(snapshot: bakedImage));
    }
  }

  /// Line art image for flood-fill barriers. Parent may lag one frame; capture
  /// from [svgBgKey] so themed bucket fill always sees SVG outlines (not only
  /// shape-tool strokes).
  Future<ui.Image?> _lineArtRasterForFill() async {
    if (widget.imagePath == null) return null;
    if (widget.svgRaster != null) return widget.svgRaster;
    final boundary = widget.svgBgKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    try {
      return await boundary.toImage(pixelRatio: dpr);
    } catch (e, st) {
      appLog('Line-art capture for fill failed', error: e, stackTrace: st);
      return null;
    }
  }

  /// Skips redundant solid-colour bucket taps only ([Tool.fill], palette colour).
  Future<bool> _shouldSkipFillAlreadyMatching(
    ui.Image userLayer,
    Offset pixelPoint,
    DrawingController ctrl,
    bool isPatternFill,
  ) async {
    if (isPatternFill || ctrl.selectedTool != Tool.fill) return false;

    final raw = await userLayer.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (raw == null) return false;

    final w = userLayer.width;
    final h = userLayer.height;
    final x = pixelPoint.dx.round().clamp(0, w - 1);
    final y = pixelPoint.dy.round().clamp(0, h - 1);
    final idx = (y * w + x) * 4;
    final px = raw.buffer.asUint8List();
    final r = px[idx], g = px[idx + 1], b = px[idx + 2], a = px[idx + 3];

    // Empty / paper — always allow fill.
    if (a < 14) return false;

    // Spectrum bucket fill: allow repeat taps (no single target RGB).
    if (ctrl.isRainbow) return false;

    const tol = 15;

    final c = ctrl.selectedColor;
    final er = (c.r * 255.0).round();
    final eg = (c.g * 255.0).round();
    final eb = (c.b * 255.0).round();
    final ea = (c.a * 255.0).round();
    final match = (r - er).abs() <= tol &&
        (g - eg).abs() <= tol &&
        (b - eb).abs() <= tol &&
        (a - ea).abs() <= tol;
    return match;
  }

  Future<void> _doFill(Offset screenPos) async {
    final ctrl = context.read<DrawingController>();
    if (ctrl.isFilling) return;
    final isPatternFill = ctrl.selectedTool == Tool.patterns;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 4.0);

    ctrl.setFilling(true);
    final revision = ctrl.revision;
    bool current() => mounted && ctrl.isRevisionCurrent(revision);
    ui.Image? userLayer;
    ui.Image? bfsSource;
    ui.Image? ownedLineArt;
    try {
      ctrl.rollRandomColorIfMode();

      final vectorTry = FillController.tryApplyVectorPlacedShapeFill(
        controller: ctrl,
        canvasPoint: _toCanvasPos(screenPos),
        fillColor: ctrl.selectedColor,
        isPatternFill: isPatternFill,
      );
      if (vectorTry == VectorFillAttempt.applied) {
        _fireDrawingSfx(ctrl, patternRegionFill: false);
        return;
      }
      if (vectorTry == VectorFillAttempt.unchanged) {
        return;
      }

      final capturesLineArt = widget.svgRaster == null;
      final lineArt = await _lineArtRasterForFill();
      if (capturesLineArt) ownedLineArt = lineArt;
      if (!current()) return;
      if (widget.imagePath != null && lineArt == null) {
        appLog('Bucket fill skipped: line art not ready yet.');
        return;
      }

      userLayer = await CanvasRenderService.renderOffscreen(
        canvasKey: widget.canvasKey,
        actions: ctrl.actions,
        svgRaster: lineArt,
        withSvg: false,
        freeBaseColor: widget.freeBaseColor,
        fillTargetOpaquePaper: widget.isFree,
        pixelRatio: dpr,
      );
      if (userLayer == null || !current()) return;

      final canvasPx = _toCanvasPos(screenPos) * dpr;
      if (await _shouldSkipFillAlreadyMatching(
        userLayer,
        canvasPx,
        ctrl,
        isPatternFill,
      )) {
        return;
      }

      if (!current()) return;
      final patternTile = isPatternFill && _patternImages.isNotEmpty
          ? _patternImages[ctrl.selectedPatternIndex % _patternImages.length]
          : null;

      // BFS: white paper + ink-only SVG overlay (sharp barriers) + user strokes.
      bfsSource = await CanvasRenderService.renderOffscreen(
        canvasKey: widget.canvasKey,
        actions: List<dynamic>.from(ctrl.actions),
        svgRaster: lineArt,
        svgInkOverlay: widget.svgInkOverlay,
        withSvg: true,
        freeBaseColor: widget.freeBaseColor,
        floodFillBarrier: true,
        pixelRatio: dpr,
      );
      if (bfsSource == null || !current()) return;

      final filled = await FloodFillService.fill(
        bfsSource: bfsSource,
        fillTarget: userLayer,
        point: _toCanvasPos(screenPos) * dpr,
        fillColor: ctrl.selectedColor,
        rainbow: ctrl.isRainbow,
        patternTile: patternTile,
      );
      if (!current()) {
        filled?.dispose();
        return;
      }
      if (filled != null) {
        // Bucket fills must stay sharp: a post blur on neon fills bleeds past SVG edges.
        final action = FillAction(snapshot: filled, isGlow: false);
        final useReveal =
            !isPatternFill && UIConfig.bucketFillRevealDurationMs > 0;
        // Set reveal before [addAction] so the first repaint clips at t=0 (no full-frame flash).
        if (mounted && useReveal) {
          setState(() {
            _revealingFill = action;
            _verticalRevealOrigin = screenPos;
          });
        }
        ctrl.addAction(action);
        _fireDrawingSfx(
          ctrl,
          patternRegionFill: isPatternFill,
        );
        if (mounted && useReveal) {
          _fillRevealCtrl.duration =
              Duration(milliseconds: UIConfig.bucketFillRevealDurationMs);
          _fillRevealCtrl.forward(from: 0);
        }
      }
    } catch (e, st) {
      if (current()) appLog('Bucket fill failed', error: e, stackTrace: st);
    } finally {
      userLayer?.dispose();
      bfsSource?.dispose();
      ownedLineArt?.dispose();
      if (!ctrl.isDisposed) ctrl.setFilling(false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  /// Free-drawing: thin frame so the paper uses almost all of the expanded area.
  Widget _freeFramedDrawing(Widget drawingChild) {
    const r = 14.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r + 1.5),
        border: Border.all(
          color: widget.frameColor.withValues(alpha: 0.95),
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.frameColor.withValues(alpha: 0.2),
            blurRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: drawingChild,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseLayer = widget.isFree
        ? RepaintBoundary(
            key: widget.svgBgKey,
            child: ColoredBox(color: widget.freeBaseColor!),
          )
        : RepaintBoundary(
            key: widget.svgBgKey,
            child: (widget.svgInkOverlay != null || widget.svgRaster != null)
                ? const ColoredBox(color: Color(0xFFFFFFFF))
                : SvgPicture.asset(
                    widget.imagePath!,
                    fit: BoxFit.contain,
                  ),
          );
    final drawable = RepaintBoundary(
      key: widget.canvasKey,
      child: Stack(
        children: [
          Positioned.fill(child: baseLayer),
          Positioned.fill(
            child: Consumer<DrawingController>(
              builder: (_, ctrl, __) => AnimatedBuilder(
                animation: _fillRevealCtrl,
                builder: (_, __) {
                  final reveal = _revealingFill;
                  final t =
                      Curves.easeOutCubic.transform(_fillRevealCtrl.value);
                  return SizedBox.expand(
                    child: CustomPaint(
                      painter: DrawingPainter(
                        actions: List.from(ctrl.actions),
                        // Line art above user ink. Prefer ink-only bitmap; until
                        // [_svgInkOverlay] is ready fall back to [svgRaster] with
                        // darken-only compositing (never white saveLayer on live canvas).
                        svgOverlay: widget.svgInkOverlay ?? widget.svgRaster,
                        svgOverlayInkOnly: true,
                        verticalRevealFill: reveal,
                        verticalRevealProgress: reveal != null ? t : 1.0,
                        verticalRevealOrigin: _verticalRevealOrigin,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );

    final innerStack = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: GestureDetector(
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            child: drawable,
          ),
        ),
        if (_trailParticles.isNotEmpty || (_cursorPos != null && _isDrawing))
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: StarTrailPainter(
                  particles: _trailParticles,
                  baseTint: Colors.white,
                  config: _trailConfig,
                  repaint: _trailTick,
                ),
              ),
            ),
          ),
        if (_cursorPos != null) _buildCursorOverlay(context),
        _buildShapeDragPreview(),
        if (_pinchBrushPreviewCenter != null)
          Positioned.fill(
            child: IgnorePointer(
              child: _buildPinchBrushSizeOverlay(),
            ),
          ),
      ],
    );

    const outerRadius = 20.0;
    const innerClipRadius = 12.0;

    Widget framedDrawing(Widget drawingChild) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(outerRadius),
          border: Border.all(color: widget.frameColor, width: 10.0),
          boxShadow: [
            BoxShadow(
              color: widget.frameColor.withValues(alpha: 0.35),
              blurRadius: 8,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(outerRadius - 3),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.55),
                width: 3.0,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(1.5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(innerClipRadius + 1),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.18),
                    width: 2.0,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(innerClipRadius),
                  child: drawingChild,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final Widget drawRegion;
    if (widget.isFree) {
      drawRegion = _freeFramedDrawing(innerStack);
    } else {
      final ar = _effectiveAspectRatio;
      if (ar == null || ar <= 0) {
        // Wait for aspect ratio — skip full-bleed flash on first open.
        drawRegion = const SizedBox.shrink();
      } else {
        drawRegion = Center(
          child: AspectRatio(
            aspectRatio: ar,
            child: framedDrawing(innerStack),
          ),
        );
      }
    }

    // Themed mode: [DrawingScreen] paints the wood under [SafeArea] (free: plain).
    return drawRegion;
  }

  Widget _buildShapeDragPreview() {
    return Consumer<DrawingController>(
      builder: (_, c, __) {
        if ((c.shapePlacementKind == null && c.glyphPlacementChar == null) ||
            _shapeDragA == null ||
            _shapeDragB == null) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _ShapeDragPreviewPainter(
                shapeKind: c.shapePlacementKind,
                glyphChar: c.glyphPlacementChar,
                glyphColor: c.glyphPlacementChar != null &&
                        c.glyphPlacementChar!.isNotEmpty
                    ? ShapePickerPalette.glyphTileColor(c.glyphPlacementChar!)
                    : c.selectedColor,
                outlineWidth: c.shapeOutlineWidth,
                rect: _normalizeRect(_shapeDragA!, _shapeDragB!),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCursorOverlay(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bc) {
        final side = math.min(bc.maxWidth, bc.maxHeight);
        final stickerD = UIConfig.stickerCursorRingDiameter(side);
        return Consumer<DrawingController>(
          builder: (_, ctrl, __) {
            final placeShape = ctrl.shapePlacementKind != null ||
                ctrl.glyphPlacementChar != null;
            final d = placeShape
                ? ctrl.shapeOutlineWidth
                : (ctrl.selectedTool == Tool.stamps
                    ? stickerD
                    : ctrl.brushWidth);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (ctrl.selectedTool != Tool.fill &&
                    ctrl.selectedTool != Tool.bin)
                  _brushSizeRing(
                    center: _cursorPos!,
                    diameter: d,
                    ctrl: ctrl,
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// Ring matching stroke width: used for 1-finger cursor and 2-finger pinch preview.
  Widget _brushSizeRing({
    required Offset center,
    required double diameter,
    required DrawingController ctrl,
  }) {
    if (diameter < 2) return const SizedBox.shrink();
    final isRain = ctrl.selectedTool == Tool.rainbowTrail;
    final lineC = ctrl.selectedTool == Tool.eraser
        ? Colors.grey.shade500
        : (isRain ? _rainbowStarHue(ctrl) : ctrl.selectedColor)
            .withValues(alpha: 0.85);
    final fillC = (ctrl.selectedTool == Tool.eraser
            ? Colors.grey.shade300
            : (isRain ? _rainbowStarHue(ctrl) : ctrl.selectedColor))
        .withValues(alpha: 0.22);
    if (isRain) {
      return Positioned(
        left: center.dx - diameter / 2,
        top: center.dy - diameter / 2,
        child: IgnorePointer(
          child: Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              border: Border.all(color: lineC, width: 2.5),
              color: fillC,
            ),
          ),
        ),
      );
    }
    return Positioned(
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      child: IgnorePointer(
        child: Container(
          width: diameter,
          height: diameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: lineC, width: 2.5),
            color: fillC,
          ),
        ),
      ),
    );
  }

  Widget _buildPinchBrushSizeOverlay() {
    final center = _pinchBrushPreviewCenter!;
    return Consumer<DrawingController>(
      builder: (_, ctrl, __) {
        if (ctrl.selectedTool == Tool.stamps) {
          return const SizedBox.shrink();
        }
        final d =
            (ctrl.shapePlacementKind != null || ctrl.glyphPlacementChar != null)
                ? ctrl.shapeOutlineWidth
                : ctrl.brushWidth;
        return Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            if (ctrl.selectedTool != Tool.fill && ctrl.selectedTool != Tool.bin)
              _brushSizeRing(
                center: center,
                diameter: d,
                ctrl: ctrl,
              ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    widget.clearWipeTick?.removeListener(_onClearWipeTick);
    _trailTick.dispose();
    _fillRevealCtrl.dispose();
    for (final img in _patternImages) {
      img.dispose();
    }
    for (final img in _stickerRasterCache) {
      img?.dispose();
    }
    super.dispose();
  }
}

class _ShapeDragPreviewPainter extends CustomPainter {
  final SimpleShape? shapeKind;
  final String? glyphChar;
  final Color glyphColor;
  final double outlineWidth;
  final Rect rect;

  _ShapeDragPreviewPainter({
    required this.shapeKind,
    required this.glyphChar,
    required this.glyphColor,
    required this.outlineWidth,
    required this.rect,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (rect.width < 1 || rect.height < 1) return;
    final g = glyphChar;
    if (g != null && g.isNotEmpty) {
      GlyphShapePainting.paintFill(canvas, rect, g, glyphColor);
      return;
    }
    final k = shapeKind;
    if (k == null) return;
    final p = Paint()
      ..color = const Color(0xFF8FA8BC).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(ShapePaths.pathInRect(k, rect), p);
  }

  @override
  bool shouldRepaint(covariant _ShapeDragPreviewPainter old) =>
      old.shapeKind != shapeKind ||
      old.glyphChar != glyphChar ||
      old.glyphColor != glyphColor ||
      old.outlineWidth != outlineWidth ||
      old.rect != rect;
}

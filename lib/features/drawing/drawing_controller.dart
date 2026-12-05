import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/asset_paths.dart';
import 'presentation/widgets/shape_picker_palette.dart';
import 'domain/fill_action.dart';
import 'domain/shape_interior_fill_action.dart';
import 'domain/stroke.dart';
import 'domain/tool.dart';

/// Holds all mutable drawing state and notifies listeners on every change.
///
/// UI state that belongs to specific widgets (cursor position, SVG raster)
/// lives in those widgets' State classes, not here.
class DrawingController extends ChangeNotifier {
  DrawingController({math.Random? random}) : _rand = random ?? math.Random();
  // ── Action history (Stroke | FillAction | ShapeInteriorFillAction) ─────────
  final List<dynamic> actions = [];
  int _revision = 0;
  bool _disposed = false;
  int get revision => _revision;
  bool get isDisposed => _disposed;

  /// Invalidate in-flight fills/renders when leaving or changing the canvas.
  void invalidatePendingOperations() => _revision++;
  bool isRevisionCurrent(int revision) => !_disposed && _revision == revision;

  @override
  void dispose() {
    _disposed = true;
    invalidatePendingOperations();
    super.dispose();
  }

  // ── Tool & colour selection ────────────────────────────────────────────────
  Tool _selectedTool = Tool.pencil;
  Color _selectedColor = AppColors.defaultDrawColor;
  bool _isRainbow = false;

  /// When true, each new stroke, fill, stamp, or placed shape picks a random palette colour.
  bool _randomColorMode = false;

  /// Each tool remembers its own size multiplier independently.
  final Map<Tool, double> _toolSizes = {
    Tool.pencil: 1.0,
    Tool.brush: 1.0,
    Tool.patterns: 1.0,
    Tool.stamps: 1.0,
    Tool.spray: 1.0,
    Tool.crayon: 1.0,
    Tool.rainbowTrail: 1.0,
    Tool.eraser: 1.0,
    Tool.glow: 1.0,
    Tool.fill: 1.0,
    Tool.bin: 1.0,
  };

  /// Which floating panel is open: 'brushes', 'colors', or null.
  String? _openPanel;

  /// Last panel button that was tapped — used to drive the brushes-button wiggle.
  String? _lastTappedPanel;

  // ── Pattern brush ──────────────────────────────────────────────────────────
  int _selectedPatternIndex = 0;

  /// Non-null: user is placing an outline shape (from popup); not a [Tool] stroke.
  SimpleShape? _shapePlacementKind;

  /// True only until the user taps a thumbnail on [ShapePickerStrip].
  bool _shapePickerStripVisible = false;

  /// One character to place after [GlyphPickerStrip] choice; mutually exclusive with [_shapePlacementKind].
  String? _glyphPlacementChar;

  /// True until the user picks a letter or digit on [GlyphPickerStrip].
  bool _glyphPickerStripVisible = false;

  /// Selected sticker asset index for [Tool.stamps].
  int _selectedStickerIndex = 0;

  /// Stamps tool stays selected but the bottom sticker strip is hidden (left bar tap).
  bool _stickerPickerStripCollapsed = false;

  final math.Random _rand;

  /// [DrawingScreen] sets this in free-canvas mode so the eraser paints the base
  /// colour (black or white) instead of always white.
  Color? _sessionBaseColor;

  // ── Misc UI state ──────────────────────────────────────────────────────────
  bool _isFilling = false;

  /// Toolbar note: background music off (UI only); does not silence SFX.
  bool _musicMuted = false;
  bool _glowFill = false;

  /// Last tool that received a tap — used to limit the wiggle to that button.
  Tool _lastTappedTool = Tool.pencil;

  // ── Gradient applied when rainbow brush is active ─────────────────────────
  static const _rainbowGradient = LinearGradient(
    colors: AppColors.rainbow,
    tileMode: TileMode.repeated,
  );

  // ── Getters ────────────────────────────────────────────────────────────────
  Tool get selectedTool => _selectedTool;
  Color get selectedColor => _selectedColor;
  bool get isRainbow => _isRainbow;
  bool get randomColorMode => _randomColorMode;
  double get brushSizeMultiplier => _toolSizes[_selectedTool] ?? 1.0;
  String? get openPanel => _openPanel;
  String? get lastTappedPanel => _lastTappedPanel;
  bool get isFilling => _isFilling;

  /// Background music muted (toolbar); SFX are not gated by this flag.
  bool get musicMuted => _musicMuted;
  bool get glowFill => _glowFill;
  int get selectedPatternIndex => _selectedPatternIndex;
  int get selectedStickerIndex => _selectedStickerIndex;
  Tool get lastTappedTool => _lastTappedTool;

  /// Bottom sticker strip: shown when stamps are active unless the user collapsed it.
  bool get stickerPickerStripVisible =>
      _selectedTool == Tool.stamps && !_stickerPickerStripCollapsed;

  /// Drag-to-place a [SimpleShape] outline, or `null` when not in shape mode.
  SimpleShape? get shapePlacementKind => _shapePlacementKind;

  /// Horizontal shape picker at the bottom — hidden after a shape is chosen.
  bool get shapePickerStripVisible => _shapePickerStripVisible;

  bool get glyphPickerStripVisible => _glyphPickerStripVisible;

  /// Non-null while placing a letter/digit glyph (same gesture flow as geometric shapes).
  String? get glyphPlacementChar => _glyphPlacementChar;

  /// Choosing a shape (strip open) or placing on canvas — brushes/stamps off-limits.
  bool get isShapeModeActive =>
      _shapePlacementKind != null ||
      _shapePickerStripVisible ||
      _glyphPlacementChar != null ||
      _glyphPickerStripVisible;

  /// Strip is open but user has not yet chosen a shape or letter (canvas should stay idle).
  bool get shapeGlyphStripPickingOnly =>
      (_shapePickerStripVisible || _glyphPickerStripVisible) &&
      _shapePlacementKind == null &&
      _glyphPlacementChar == null;

  double get brushWidth {
    final base = switch (_selectedTool) {
      Tool.pencil => 8.0,
      Tool.brush => 28.0,
      Tool.patterns => 28.0,
      Tool.stamps => 40.0,
      Tool.spray => 26.0,
      Tool.crayon => 28.0,
      Tool.rainbowTrail => 24.0,
      Tool.eraser => 36.0,
      // Glow starts larger so the halo is visible at every size step.
      Tool.glow => 22.0,
      Tool.fill => 0.0,
      Tool.bin => 0.0,
    };
    return base * (_toolSizes[_selectedTool] ?? 1.0);
  }

  // ── Factory helpers ────────────────────────────────────────────────────────

  Color get _eraserColor => _sessionBaseColor ?? Colors.white;

  /// Themed canvas uses a white underlay for erasing; free canvas can use black/white.
  void setSessionBaseColor(Color? base) {
    _sessionBaseColor = base;
    notifyListeners();
  }

  void setShapePlacementKind(SimpleShape? kind) {
    _shapePlacementKind = kind;
    if (kind == null) {
      _shapePickerStripVisible = false;
      _glyphPlacementChar = null;
      _glyphPickerStripVisible = false;
    } else {
      _glyphPlacementChar = null;
      _glyphPickerStripVisible = false;
      _openPanel = null;
    }
    notifyListeners();
  }

  void _clearShapeGlyphPlacementState() {
    _shapePlacementKind = null;
    _shapePickerStripVisible = false;
    _glyphPlacementChar = null;
    _glyphPickerStripVisible = false;
  }

  /// Clears geometric shapes, glyph placement, and both bottom strips.
  void exitPlacementModes() {
    _clearShapeGlyphPlacementState();
    notifyListeners();
  }

  /// Hides the shape thumbnail strip with [PickerStripEntrance] reverse animation;
  /// keeps [_shapePlacementKind] so the user can keep placing the same shape.
  void collapseShapePickerStrip() {
    if (!_shapePickerStripVisible) return;
    _shapePickerStripVisible = false;
    notifyListeners();
  }

  /// Hides the letter/digit strip; keeps [_glyphPlacementChar].
  void collapseGlyphPickerStrip() {
    if (!_glyphPickerStripVisible) return;
    _glyphPickerStripVisible = false;
    notifyListeners();
  }

  /// Opens the shape strip. When [resetPlacement] is false, keeps the current
  /// [shapePlacementKind] so the user can reopen thumbnails after collapsing.
  void openShapePickerStrip({bool resetPlacement = true}) {
    if (resetPlacement) {
      _shapePlacementKind = null;
    }
    _shapePickerStripVisible = true;
    _glyphPlacementChar = null;
    _glyphPickerStripVisible = false;
    _randomColorMode = false;
    _selectedTool = Tool.pencil;
    _lastTappedTool = Tool.pencil;
    _isRainbow = false;
    _openPanel = null;
    notifyListeners();
  }

  /// Opens the glyph strip; [resetPlacement] false keeps the current character.
  void openGlyphPickerStrip({bool resetPlacement = true}) {
    if (resetPlacement) {
      _glyphPlacementChar = null;
    }
    _glyphPickerStripVisible = true;
    _shapePlacementKind = null;
    _shapePickerStripVisible = false;
    _randomColorMode = false;
    _selectedTool = Tool.pencil;
    _lastTappedTool = Tool.pencil;
    _isRainbow = false;
    _openPanel = null;
    notifyListeners();
  }

  void collapseStickerPickerStrip() {
    if (_selectedTool != Tool.stamps || _stickerPickerStripCollapsed) return;
    _stickerPickerStripCollapsed = true;
    notifyListeners();
  }

  void expandStickerPickerStrip() {
    if (!_stickerPickerStripCollapsed) return;
    _stickerPickerStripCollapsed = false;
    notifyListeners();
  }

  /// Shape tool on the left bar: open picker strip (canvas idle until user confirms a shape).
  void enterShapePlacementPicker() {
    openShapePickerStrip(resetPlacement: true);
  }

  /// Letter/digit tool: open [GlyphPickerStrip] (A–Z, 0–9).
  void enterGlyphPlacementPicker() {
    openGlyphPickerStrip(resetPlacement: true);
  }

  /// User tapped a shape on [ShapePickerStrip]; tool stays pencil while placing outlines.
  void confirmShapeChoice(SimpleShape shape) {
    _shapePlacementKind = shape;
    _shapePickerStripVisible = false;
    _glyphPlacementChar = null;
    _glyphPickerStripVisible = false;
    _selectedTool = Tool.pencil;
    _lastTappedTool = Tool.pencil;
    _openPanel = null;
    notifyListeners();
  }

  /// User tapped a character on [GlyphPickerStrip].
  void confirmGlyphChoice(String character) {
    if (character.isEmpty) return;
    final ch = character.substring(0, 1);
    _glyphPlacementChar = ch;
    _glyphPickerStripVisible = false;
    _shapePlacementKind = null;
    _shapePickerStripVisible = false;
    _selectedTool = Tool.pencil;
    _lastTappedTool = Tool.pencil;
    _openPanel = null;
    notifyListeners();
  }

  /// Line width for outline shapes; follows pencil size (pinch when placing).
  double get shapeOutlineWidth => 3.6 * (_toolSizes[Tool.pencil] ?? 1.0);

  /// New palette colour when [_randomColorMode] is on (stroke, fill, stamp, shape).
  void rollRandomColorIfMode() {
    if (!_randomColorMode) return;
    if (_selectedTool != Tool.patterns) {
      _isRainbow = false;
    }
    _selectedColor = AppColors.palette[_rand.nextInt(AppColors.palette.length)];
    notifyListeners();
  }

  /// Toggle random palette rolls for the current tool (pencil, bucket, patterns, …).
  void setRandomColorMode(bool enabled) {
    if (_randomColorMode == enabled) return;
    _randomColorMode = enabled;
    if (enabled) {
      if (_selectedTool != Tool.patterns) {
        _isRainbow = false;
      }
      _selectedColor =
          AppColors.palette[_rand.nextInt(AppColors.palette.length)];
    }
    notifyListeners();
  }

  /// Creates a [Stroke] pre-configured for the current tool and colour.
  Stroke createStroke() {
    final isEraser = _selectedTool == Tool.eraser;
    final isPattern = _selectedTool == Tool.patterns;
    final isStamp = _selectedTool == Tool.stamps;
    final isRainbow = _selectedTool == Tool.rainbowTrail;
    final isSpray = _selectedTool == Tool.spray;
    return Stroke(
      color: isEraser ? _eraserColor : _selectedColor,
      width: brushWidth,
      isEraser: isEraser,
      isGlow: _selectedTool == Tool.glow && !isStamp && !isRainbow && !isSpray,
      // Rainbow gradient is only applied for the Patterns brush tool.
      pattern: isPattern ? _rainbowGradient : null,
      simpleShape: null,
      shapeGlyph: null,
      isStampStroke: isStamp,
      isRainbowTrail: isRainbow,
      isSprayTrail: isSpray,
      isCrayon: false,
      crayonPreset: null,
    );
  }

  // ── Mutation methods ───────────────────────────────────────────────────────

  void addAction(dynamic action) {
    actions.add(action);
    invalidatePendingOperations();
    notifyListeners();
  }

  /// Swaps [oldAction] for [newAction] in-place (used for stroke baking).
  /// Silently no-ops if [oldAction] has already been undone / removed.
  void replaceAction(dynamic oldAction, dynamic newAction) {
    final idx = actions.indexOf(oldAction);
    if (idx >= 0) {
      actions[idx] = newAction;
      invalidatePendingOperations();
      notifyListeners();
    }
  }

  void undo() {
    if (actions.isEmpty) return;
    final last = actions.last;
    if (last is ShapeInteriorFillAction) {
      last.stroke.interiorFillColor = last.previousInterior;
    }
    actions.removeLast();
    invalidatePendingOperations();
    notifyListeners();
  }

  /// Vector bucket: paint inside a placed outline; pushes undo metadata.
  void applyShapeInteriorFill(Stroke stroke, Color newInterior) {
    actions.add(
      ShapeInteriorFillAction(
        stroke: stroke,
        previousInterior: stroke.interiorFillColor,
        newInterior: newInterior,
      ),
    );
    stroke.interiorFillColor = newInterior;
    invalidatePendingOperations();
    notifyListeners();
  }

  /// Drops [stroke] if it is still the last action (e.g. interrupted by a pinch).
  void abandonStrokeIfLast(Stroke stroke) {
    if (actions.isNotEmpty && identical(actions.last, stroke)) {
      actions.removeLast();
      invalidatePendingOperations();
      notifyListeners();
    }
  }

  void clear() {
    actions.clear();
    invalidatePendingOperations();
    notifyListeners();
  }

  void selectTool(Tool tool) {
    final t = tool == Tool.crayon ? Tool.brush : tool;
    // If a shape/letter placement flow is active, selecting another tool exits
    // placement mode first so users can switch directly (e.g. to stickers).
    if (isShapeModeActive && t != Tool.pencil) {
      _clearShapeGlyphPlacementState();
    }

    _selectedTool = t;
    _lastTappedTool = t;
    _openPanel = null;
    if (t == Tool.stamps) {
      _stickerPickerStripCollapsed = false;
    }

    // Patterns brush → rainbow always on; any other tool → rainbow off.
    _isRainbow = t == Tool.patterns;

    notifyListeners();
  }

  void selectColor(Color color) {
    _selectedColor = color;
    _isRainbow = false;
    _randomColorMode = false;
    _openPanel = null;
    // Picking a solid colour while in a multi-hue or pattern mode → back to pencil.
    if (_selectedTool == Tool.patterns || _selectedTool == Tool.rainbowTrail) {
      _selectedTool = Tool.pencil;
      _lastTappedTool = Tool.pencil;
    }
    if (_selectedTool == Tool.bin) {
      _selectedTool = Tool.pencil;
      _lastTappedTool = Tool.pencil;
    }
    notifyListeners();
  }

  void setOpenPanel(String? panel) {
    // Main brushes button: cancel shape / letter–number picker and return to pencil.
    if (isShapeModeActive && panel == 'brushes') {
      _clearShapeGlyphPlacementState();
      _selectedTool = Tool.pencil;
      _lastTappedTool = Tool.pencil;
      _isRainbow = false;
      _openPanel = 'brushes';
      _lastTappedPanel = 'brushes';
      notifyListeners();
      return;
    }
    _openPanel = panel;
    if (panel != null) _lastTappedPanel = panel;
    notifyListeners();
  }

  /// Adjusts the size multiplier for the currently active tool only.
  void adjustBrushSize(double delta) {
    if (_selectedTool == Tool.stamps) return;
    final current = _toolSizes[_selectedTool] ?? 1.0;
    _toolSizes[_selectedTool] = (current + delta).clamp(0.5, 2.5);
    notifyListeners();
  }

  void adjustShapeOutlineSize(double delta) {
    final current = _toolSizes[Tool.pencil] ?? 1.0;
    _toolSizes[Tool.pencil] = (current + delta).clamp(0.5, 2.5);
    notifyListeners();
  }

  /// Outline-only shape with interior left empty for bucket fill.
  Stroke createShapeStroke(Rect bounds, SimpleShape kind) {
    return Stroke(
      color: _selectedColor,
      width: shapeOutlineWidth,
      isEraser: false,
      isGlow: false,
      simpleShape: kind,
      shapeGlyph: null,
      shapeRect: bounds,
    );
  }

  /// Drag-placed letter or digit ([SimpleShape.glyph] + [shapeGlyph]).
  Stroke createGlyphStroke(Rect bounds, String character) {
    final ch = character.isEmpty ? '?' : character.substring(0, 1);
    return Stroke(
      color: ShapePickerPalette.glyphTileColor(ch),
      width: shapeOutlineWidth,
      isEraser: false,
      isGlow: false,
      simpleShape: SimpleShape.glyph,
      shapeGlyph: ch,
      shapeRect: bounds,
    );
  }

  /// Selects which pattern tile image the patterns brush uses.
  void selectPatternIndex(int index) {
    _selectedPatternIndex = index;
    notifyListeners();
  }

  /// Selects which sticker SVG the stamp tool uses (see [AssetPaths.stickerPaths]).
  void selectStickerIndex(int index) {
    if (index < 0 || index >= AssetPaths.stickerPaths.length) return;
    _selectedStickerIndex = index;
    _stickerPickerStripCollapsed = true;
    notifyListeners();
  }

  /// Toggles whether bucket fills get a glow (neon-bloom) effect.
  void toggleGlowFill() {
    _glowFill = !_glowFill;
    notifyListeners();
  }

  void setFilling(bool value) {
    _isFilling = value;
    notifyListeners();
  }

  void setMusicMuted(bool value) {
    _musicMuted = value;
    notifyListeners();
  }

  /// Triggers a repaint after points are appended directly to a [Stroke].
  void notifyStrokeUpdate() {
    invalidatePendingOperations();
    notifyListeners();
  }

  // ── Restoration ───────────────────────────────────────────────────────────

  void restoreFromFillAction(FillAction action) {
    actions.add(action);
    invalidatePendingOperations();
    notifyListeners();
  }
}

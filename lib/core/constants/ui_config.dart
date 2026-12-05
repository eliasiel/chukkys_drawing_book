import 'dart:math' as math;
import 'dart:ui' as ui;

/// ─────────────────────────────────────────────────────────────────────────────
/// UI SIZE CONFIGURATION
///
/// All sizes that control the look of buttons, panels and icons live here.
/// Edit any value and hot-reload to see the change instantly.
/// ─────────────────────────────────────────────────────────────────────────────
abstract final class UIConfig {

  // ── Colors panel (the speech-bubble colour picker) ────────────────────────

  /// Uniform scale for the colour-picker popup (dots, panel height, tabs, arrow).
  static const colorPanelScale      = 1.2;

  /// SVG icon size (width & height) for each tab in the colour picker.
  static const colorTabIconSize     = 36.0;

  /// Number of colour columns in the normal / glow colour grids.
  static const colorDotCols         = 4;

  /// Gap between colour dots in the grid.
  static const colorDotSpacing      = 6.0;

  /// Colour dot diameter range  (responsive to screen height).
  static const colorDotMin          = 36.0;
  static const colorDotMax          = 56.0;
  static const colorDotScreenMul    = 0.105; // fraction of screen height

  /// Height of the colour-picker tab-view content area.
  static const colorPanelHeightMin  = 180.0;
  static const colorPanelHeightMax  = 380.0;
  static const colorPanelHeightMul  = 0.55;  // fraction of screen height

  // ── Pattern on canvas (flood fill + pattern strokes) ─────────────────────

  /// Flood-fill output pixels per one repeat of the pattern bitmap (was 1:1, huge dots).
  static const patternFillRepeatPx = 40.0;

  /// Floor for pattern tile size (logical px per pattern bitmap repeat on strokes).
  static const patternStrokeTileSize = 140.0;

  /// Tile is at least [stroke.width] × this so stars/stripes stay readable on the brush.
  static const patternStrokeTileMinWidthMul = 4.6;

  /// Cap for pattern tile (avoids extreme repeats when the brush is pinched very wide).
  static const patternStrokeTileMax = 280.0;

  /// Colours-toolbar pattern preview: divisor for swatch asset size vs button (higher = larger pattern motifs).
  static const patternColorSwatchScale = 0.42;

  // ── Bucket & bin (drawing canvas) ─────────────────────────────────────────

  /// Vertical wipe after a bucket tap. **0** = instant fill (no animation).
  /// Use ~120–180 for a quick wipe; previously ~520 ms felt slow on large areas.
  static const bucketFillRevealDurationMs = 0;

  /// Bin button squeeze + delay before canvas clears. **0** = instant clear
  /// (no squeeze animation; previously ~380 ms before clear ran).
  static const binClearAnimationDurationMs = 0;

  // ── Back & close (circular nav buttons) ─────────────────────────────────

  /// Pressed scale (slight shrink). Typical range 0.90–0.96.
  static const navButtonPressScale = 0.93;

  static const navButtonPressInMs = 85;
  static const navButtonPressOutMs = 105;

  /// BFS “ink” barrier: pixels darker than this avg RGB block fill expansion.
  /// Higher values treat anti-aliased stroke edges as walls (less bleed past strokes).
  static const floodFillBarrierLuminanceMax = 76;

  /// After BFS, grow fill into empty neighbors up to this many times without
  /// crossing barrier ink. **1** pulls colour into typical 1px AA fringes.
  static const floodFillEdgeExpandPasses = 1;

  /// Gap-close: fill a neighbor only if its luminance exceeds each threshold
  /// (paper-white halos). Lower / fewer entries = tighter edge, less bleed than
  /// filling mid-gray anti-alias (old defaults used 128→82 and caused bleed).
  static const List<int> floodFillGapCloseBrightnessMins = [252, 245];

  /// Max **squared** RGB distance \((RΔ)^2+(GΔ)^2+(BΔ)^2\) for paper seeds
  /// (no sqrt; kids-friendly ~35–40/channel equivalent when balanced).
  static const floodFillRgbSqTolerancePaper = 4200;

  /// Tighter cap when the seed sits on dark / ink-adjacent pixels.
  static const floodFillRgbSqToleranceDarkSeed = 900;

  /// Looser cap for tinted / mid-tone seeds (imported art, coloured regions).
  static const floodFillRgbSqToleranceOther = 9000;

  /// Max squared alpha difference \((AΔ)^2\) vs seed; large on paper so AA fringe matches.
  static const floodFillAlphaSqTolerancePaper = 14400;

  /// Alpha match when the seed is not “paper white”.
  static const floodFillAlphaSqToleranceOther = 6400;

  /// Seeds with alpha ≤ this are treated as weak/transparent for matching neighbours.
  static const floodFillAlphaWeakSeedMax = 14;

  /// When the seed is weak-alpha, neighbours with alpha ≤ this still match “empty”.
  static const floodFillAlphaWeakNeighbourMax = 28;

  /// Max edge length for the composited region-fill layer (HQ masks can be 4096+).
  static const regionFillLayerMaxSize = 2048;

  /// Outward expansion (mask px) when painting vector region bucket fills.
  static const vectorRegionFillExpandPx = 20.0;

  // ── Right toolbar (brushes / eraser+bin / colors + mini buttons) ─────────

  /// Large circular buttons (brushes, colours) and the eraser/bin capsule.
  static const toolbarLargeBtnMin   = 56.0;
  static const toolbarLargeBtnMax   = 88.0;
  static const toolbarLargeBtnMul   = 0.21;  // fraction of screen height

  /// Small circular buttons (music, back).
  static const toolbarSmallBtnMin   = 36.0;
  static const toolbarSmallBtnMax   = 52.0;
  static const toolbarSmallBtnMul   = 0.12;  // fraction of screen height

  // ── Brushes panel (pencil / brush / bucket tool picker) ───────────────────

  /// Width of the floating brushes panel.
  static const brushPanelWidthMin   = 84.0;
  static const brushPanelWidthMax   = 118.0;
  static const brushPanelWidthMul   = 0.27;  // fraction of screen height

  /// Tool circle button diameter (selected state).
  static const brushToolBtnMin      = 60.0;
  static const brushToolBtnMax      = 96.0;
  static const brushToolBtnMul      = 0.22;

  // ── Free canvas left tools column (shapes / letters / stickers) ──────────

  /// Bar entrance (slide + fade) and selection transfer: circle resize, ring,
  /// and dimmed sibling icons — one duration so motion stays in sync.
  static const leftToolbarAnimationMs = 520;

  // ── Shape placement (tap = default size, hold / drag = custom) ───────────

  /// Logical px (width & height) for a quick tap+release shape.
  static const defaultTapShapeSize       = 76.0;
  /// Press-and-hold this long before drag-to-size activates (custom rect).
  static const shapePlacementHoldMs    = 420;
  /// Movement past this cancels a “tap” and starts drag-sizing (or cancels hold).
  static const shapePlacementDragSlop    = 12.0;
  /// Tap must finish within this time and stay under [shapePlacementTapMoveSlop].
  static const shapePlacementTapMaxMs    = 320;
  static const shapePlacementTapMoveSlop = 14.0;

  // ── Intro / home screen ───────────────────────────────────────────────────

  /// Play (start) button diameter on the intro screen.
  static const introPlayBtnMin      = 120.0;
  static const introPlayBtnMax      = 200.0;
  static const introPlayBtnMul      = 0.28;  // fraction of screen height

  /// Exit (×) button diameter on the intro screen.
  static const introExitBtnMin      = 64.0;
  static const introExitBtnMax      = 88.0;
  static const introExitBtnMul      = 0.18;

  // ── Theme-select screen ───────────────────────────────────────────────────

  /// Close (×) button diameter on the theme-select screen.
  /// Matches [imageBackBtn*] so it reads like the back button on image select.
  static const themeExitBtnMin      = imageBackBtnMin;
  static const themeExitBtnMax      = imageBackBtnMax;
  static const themeExitBtnMul      = imageBackBtnMul;

  // ── Image-select screen ───────────────────────────────────────────────────

  /// Back (←) button diameter on the image-select screen.
  static const imageBackBtnMin      = 48.0;
  static const imageBackBtnMax      = 64.0;
  static const imageBackBtnMul      = 0.14;

  /// Number of columns in the image-select grid.
  static const imageGridCols        = 3;

  // ── Sticker (stamp) tool — scales to canvas, full image visible (contain) ─

  /// Max place width / height as a fraction of the **drawing view**; the sticker
  /// is [BoxFit.contain]-fitted inside this box (handles tall/wide artwork).
  static const double stickerBoxWidthFrac  = 0.32;
  static const double stickerBoxHeightFrac = 0.32;

  /// How much of that box the sticker uses (raise for larger stamps on screen).
  static const double stickerContentInsetFrac = 0.88;

  /// Logical size to paint [img] on the canvas ([BoxFit.contain] in maxW×maxH).
  static ui.Size stickerPaintSize(ui.Size canvas, ui.Image img) {
    if (!(canvas.width.isFinite && canvas.height.isFinite) ||
        canvas.width <= 0 ||
        canvas.height <= 0) {
      return ui.Size.zero;
    }
    final maxW =
        canvas.width * stickerBoxWidthFrac * stickerContentInsetFrac;
    final maxH =
        canvas.height * stickerBoxHeightFrac * stickerContentInsetFrac;
    final iw = img.width.toDouble();
    final ih = img.height.toDouble();
    if (iw < 1 || ih < 1) {
      return ui.Size(maxW * 0.4, maxH * 0.4);
    }
    final w = math.min(maxW, maxH * iw / ih);
    final h = w * ih / iw;
    return ui.Size(w, h);
  }

  /// Locator ring while the stamp tool is active (roughly encloses a sticker).
  static double stickerCursorRingDiameter(double layoutShortestSide) {
    return (layoutShortestSide *
            math.max(stickerBoxWidthFrac, stickerBoxHeightFrac) *
            stickerContentInsetFrac *
            1.12)
        .clamp(36.0, 130.0);
  }
}

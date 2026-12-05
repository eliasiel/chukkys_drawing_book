import 'dart:ui' show Color;

/// Single source of truth for every asset path used in the app.
abstract final class AssetPaths {
  /// Storage key for free-canvas auto-save — one slot per paper id (`white`, `blue`, …).
  static String freeDrawingSaveKey(String paperId) =>
      '__free_drawing_${paperId}__';

  /// Previous format (ARGB hex); kept for loading old saves. See [FreeDrawingSaveKeys].
  static String freeDrawingSaveKeyArgb(Color paperColor) =>
      '__free_drawing_${paperColor.toARGB32().toRadixString(16)}__';

  // ── Intro animation ─────────────────────────────────────────────────────────
  /// VP8 WebM with alpha (~370 KB) — transparent frames reveal the menu.
  static const introAlphaVideo = 'assets/animation/Intro_alpha_hq.webm';

  /// H.264 MP4 from Main_2 — Main/yuv420p, ~1.4 Mbps @ 24fps (hardware-decodable on Android).
  static const introHqMp4 = 'assets/animation/Intro_hq.mp4';

  /// false = WebM (alpha + lighter decode). true = MP4 first (sharper, no alpha, can stutter).
  static const useIntroMp4ForTesting = true;

  static List<String> get introVideoCandidates => useIntroMp4ForTesting
      ? [introHqMp4, introAlphaVideo]
      : [introAlphaVideo, introHqMp4];

  static const introVideoWidth = 1280.0;
  static const introVideoHeight = 720.0;
  static const introFrameCount = 149;
  static const introFrameRate = 24;

  /// Mount mode-select MP4 cards this many frames before the intro ends.
  static const introModeSelectVideoLeadFrames = 52;

  static int get introModeSelectVideoWarmupFrameIndex =>
      introFrameCount - 1 - introModeSelectVideoLeadFrames;

  // ── Sounds ───────────────────────────────────────────────────────────────────
  // On disk (your machine): …\assets\sounds\music and …\sfx under the project root
  // Pubspec must list: assets/sounds/music/ and assets/sounds/sfx/ (nested dirs).
  // [AudioService] / AssetSource use paths *without* the leading assets/ prefix.
  static const introMusic = 'sounds/music/UI_Theme.mp3';
  static const drawingMusic = 'sounds/music/Canvas_Theme.mp3';

  /// In-canvas UI: toolbars, panels, strips, dimmer to close panel.
  static const sfxCanvasUiTap = 'sounds/sfx/btn_ui_def.wav';
  /// Mode / theme / image pickers, back outside the drawing canvas, app close.
  static const sfxMenuUiTap = 'sounds/sfx/menu_ui_def.wav';

  static const sfxStickerAction = 'sounds/sfx/sticker_action.wav';
  static const sfxPencilAction = 'sounds/sfx/pencil_action.wav';
  static const sfxEraserAction = 'sounds/sfx/eraser_action.wav';
  static const sfxBrushAction = 'sounds/sfx/brush_action.wav';
  /// [Tool.crayon] — scratch / paper drag (free canvas).
  static const sfxCrayonAction = 'sounds/sfx/crayon_action.wav';
  /// [Tool.spray] — free-canvas airbrush / spray paint.
  static const sfxSprayAction = 'sounds/sfx/spraypaint_action.wav';
  static const sfxBucketAction = 'sounds/sfx/bucket action.wav';
  static const sfxRainbowAction = 'sounds/sfx/raninbow_action.wav';
  static const sfxNeonAction = 'sounds/sfx/neon_action.wav';

  /// Wood-plank SVG: drawing screen background + rasterised for canvas export.
  static const canvasBg = 'assets/UI/simple-rectangle-wodden-texture-.svg';

  // ── Theme card preview icons (CanvasMenu/) ────────────────────────────────
  static const iconDinosaur =
      'assets/icons/CanvasMenu/cute--green-dinusaor-.svg';
  static const iconAstronaut = 'assets/icons/CanvasMenu/cute-astronaut.svg';
  static const iconLion = 'assets/icons/CanvasMenu/cute--lion-.svg';
  /// Line-art lion (no fills) for mode-select “draw” animation; pairs with [iconLion].
  static const modeSelectLionOutline =
      'assets/animation/Theme/lion_just-black-outline-of-icon-no-color--.svg';
  /// Looping preview on the mode-select screen for the themed-coloring option.
  static const modeSelectThemeDrawingAnimation =
      'assets/animation/Theme/theme_drawing_animation.mp4';
  /// Looping preview on the mode-select screen for the free-drawing option.
  static const modeSelectFreeDrawingAnimation =
      'assets/animation/Theme/free_drawing.mp4';
  static const iconUnicorn = 'assets/icons/CanvasMenu/cute--unicorn-.svg';
  static const iconCrab = 'assets/icons/CanvasMenu/cute-cartoon--crab.svg';
  static const iconMonster =
      'assets/icons/CanvasMenu/cute-hairy-purple---monster-.svg';
  static const iconCar = 'assets/icons/CanvasMenu/cute-car-.svg';
  static const iconFamily =
      'assets/icons/CanvasMenu/cute-family-cartoon-style-.svg';
  static const iconHalloweenPumpkin =
      'assets/icons/CanvasMenu/cute-smalling-halloween-pumpkin-.svg';

  // ── Tool / UI icons (Buttons/ = SVG; root = PNG) ──────────────────────────
  static const playIcon = 'assets/icons/Buttons/play_button-.svg';
  static const tabColorIcon = 'assets/icons/Buttons/cute-color-pallet-tab-.svg';
  static const tabGlowIcon = 'assets/icons/Buttons/cute-glowey-tab.svg';
  static const tabPatternIcon = 'assets/icons/Buttons/cute-pattern-tab.svg';
  static const pencilIcon = 'assets/icons/Buttons/cute-coloful-pencil-.svg';
  static const brushIcon = 'assets/icons/Buttons/cute-cartoon-paint-brush-.svg';
  /// [Tool.spray] — soft spray paint (free canvas).
  static const sprayPaintIcon =
      'assets/icons/Buttons/cute-spray-paint-.svg';

  /// [Tool.crayon] — crayon icon (free canvas); stroke is textured in [DrawingPainter].
  static const crayonBrushIcon =
      'assets/icons/Buttons/cute_cartoon_crayon_vector_style_no_bg_with_face_a_019df3c9-fd7a-758b-b071-44727140c9a0.svg';

  /// [Tool.rainbowTrail] — line drawn with a spectrum of hues.
  static const rainbowTrailIcon =
      'assets/icons/Buttons/cute-rainbow-color-paint-brush-.svg';

  /// Shape / geometry picker (left bar + brushes ring when shape mode is on).
  static const shapesToolIcon =
      'assets/icons/Buttons/coloful-cute-triangle--heart-cicle-and-rectangle-o.svg';

  /// Letter A–Z / number 0–9 shape picker (left bar).
  static const glyphShapesToolIcon =
      'assets/icons/Buttons/cute_crartoon_capital_a_and_number_1_smiling_vecto_019dea3e-504b-7182-957c-4791dc86b9c7.svg';

  /// Random-colour mode — Colours panel tab + brushes-ring when active.
  static const randomColorButton =
      'assets/icons/Buttons/random_color_button.svg';
  static const bucketIcon =
      'assets/icons/Buttons/cute-cartoon-paint-bucket-.svg';
  static const eraserIcon =
      'assets/icons/Buttons/cute-cartoon-paint--eraser-.svg';
  static const undoIcon = 'assets/icons/Buttons/cute-undo-arrow-.svg';
  static const musicIcon = 'assets/icons/Buttons/cute-music-note-.svg';
  static const exitIcon = 'assets/icons/Buttons/blue_back_button.svg';
  static const binIcon = 'assets/icons/Buttons/cute-bin-icon.svg';

  /// Left-toolbar icon for the stamp / stickers tool.
  static const stickersBrushIcon =
      'assets/icons/Buttons/cute-heart-sticker-vector---silighly-peeled---.svg';

  /// Close control on theme picker (not the canvas clear bin).
  static const themeCloseXIcon =
      'assets/icons/Buttons/cute-cartton--x-sign--red-smilling-.svg';

  /// Sticker SVGs for the stamp tool (512×512 artboard; rasterized at draw time).
  static const List<String> stickerPaths = [
    'assets/icons/Stickers/a-cartoon-rocket-ship-with-stars-and-planets--cray.svg',
    'assets/icons/Stickers/a-cheerful-robot-made-of-simple-shapes--crayon-doo.svg',
    'assets/icons/Stickers/a-colorful-butterfly-with-rounded-wings-and-simple.svg',
    'assets/icons/Stickers/a-cute-dinosaur-with-tiny-arms-and-colorful-spots-.svg',
    'assets/icons/Stickers/a-cute-smiling-heart-character-with-tiny-arms-and-.svg',
    'assets/icons/Stickers/a-cupcake-with-swirly-frosting-and-sprinkles--cray.svg',
    'assets/icons/Stickers/a-fish-with-big-eyes-blowing-bubbles--crayon-doodl.svg',
    'assets/icons/Stickers/a-friendly-alien-with-antennas--crayon-doodle-styl.svg',
    'assets/icons/Stickers/a-funny-monster-with-mismatched-eyes-and-silly-tee.svg',
    'assets/icons/Stickers/a-happy-ice-cream-cone-with-sprinkles-and-googly-e.svg',
    'assets/icons/Stickers/a-happy-star-with-big-eyes-and-a-cheerful-smile--c.svg',
    'assets/icons/Stickers/a-happy-tree-with-colorful-leaves-and-a-face--cray.svg',
    'assets/icons/Stickers/a-magical-unicorn-with-a-rainbow-mane--crayon-dood.svg',
    'assets/icons/Stickers/a-playful-kitten-chasing-a-ball-of-yarn--crayon-do.svg',
    'assets/icons/Stickers/a-rainbow-with-fluffy-clouds-and-sparkles--crayon-.svg',
    'assets/icons/Stickers/a-smiling-pizza-slice-with-pepperoni--crayon-doodl.svg',
    'assets/icons/Stickers/a-superhero-kid-flying-with-a-cape--crayon-doodle-.svg',
    'assets/icons/Stickers/prince---crayon-doodle-style--thick-outlines--flat.svg',
    'assets/icons/Stickers/princess---crayon-doodle-style--thick-outlines--fl.svg',
  ];

  // ── Pattern brush tiles + stamp tool PNG ───────────────────────────
  static const patternImage0 =
      'assets/patterns/seamless-repeating-pattern-of-small--red-hearts-on.png';

  /// Same as [patternImage0]; legacy reference (patterns brush).
  static const stampBrushImage = patternImage0;

  /// All seamless-tile PNGs used by the pattern brush, in display order.
  static const List<String> patternImages = [
    patternImage0,
    'assets/patterns/seamless-repeating-pattern-of-soft-rainbow-arcs-an.png',
    'assets/patterns/seamless-repeating-pattern-of-soft-rainbow-arcs-an (1).png',
    'assets/patterns/seamless-repeating-pattern-of-small-blue-circles-o.png',
    'assets/patterns/seamless-repeating-pattern-of-small-blue-circles-o (1).png',
    'assets/patterns/seamless-repeating-pattern-of-small-blue-circles-o (2).png',
    'assets/patterns/seamless-repeating-pattern-of-small-blue-circles-o (3).png',
    'assets/patterns/seamless-repeating-pattern-of-small-blue-circles-o (4).png',
    'assets/patterns/seamless-repeating-pattern-of-vertical-pastel-blue.png',
    'assets/patterns/seamless-repeating-pattern-of-vertical-pastel-blue (1).png',
    'assets/patterns/seamless-repeating-pattern-of-vertical-pastel-blue (2).png',
    'assets/patterns/seamless-repeating-pattern-of-vertical-pastel-gree.png',
    'assets/patterns/seamless-repeating-pattern-of-vertical-pastel-purp.png',
    'assets/patterns/seamless-repeating-pattern-of-vertical-pastel-yell.png',
  ];

  // ── Theme: Animals ─────────────────────────────────────────────────────────
  static const List<String> animalsImages = [
    'assets/images/Animals/coloring-page-of-a-cute-baby-elephant-sitting-with.svg',
    'assets/images/Animals/coloring-page-of-a-cute-cat-sitting-calmly--smooth.svg',
    'assets/images/Animals/coloring-page-of-a-cute-koala-hugging-a-tree-branc.svg',
    'assets/images/Animals/coloring-page-of-a-fluffy-sheep-standing-in-a-fiel.svg',
    'assets/images/Animals/coloring-page-of-a-friendly-lion-with-a-fluffy-man.svg',
    'assets/images/Animals/coloring-page-of-a-happy-giraffe-standing-tall-wit.svg',
    'assets/images/Animals/coloring-page-of-a-playful-dolphin-jumping-over-wa.svg',
    'assets/images/Animals/cute-baby-bear-floating-in-a-flamingo-pool-float--.svg',
    'assets/images/Animals/1-coloring-page-of-a-small-turtle-walking-slowly--.svg',
    'assets/images/Animals/coloring-page-of-a-cute-panda-sitting-and-eating-b.svg',
    'assets/images/Animals/coloring-page-of-a-smiling-giraffe-standing-beside.svg',
  ];

  /// Target artboard edge for HQ animal SVGs (from assets/HQ/Animals).
  static const int animalHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Animals] via tools/install_hq.py --theme animals.
  static const List<String> animalHqSvgAssets = [
    'assets/images/Animals/coloring-page-of-a-cute-baby-elephant-sitting-with.svg',
    'assets/images/Animals/coloring-page-of-a-cute-cat-sitting-calmly--smooth.svg',
    'assets/images/Animals/coloring-page-of-a-cute-koala-hugging-a-tree-branc.svg',
    'assets/images/Animals/coloring-page-of-a-fluffy-sheep-standing-in-a-fiel.svg',
    'assets/images/Animals/coloring-page-of-a-friendly-lion-with-a-fluffy-man.svg',
    'assets/images/Animals/coloring-page-of-a-happy-giraffe-standing-tall-wit.svg',
    'assets/images/Animals/coloring-page-of-a-playful-dolphin-jumping-over-wa.svg',
    'assets/images/Animals/cute-baby-bear-floating-in-a-flamingo-pool-float--.svg',
    'assets/images/Animals/1-coloring-page-of-a-small-turtle-walking-slowly--.svg',
    'assets/images/Animals/coloring-page-of-a-cute-panda-sitting-and-eating-b.svg',
    'assets/images/Animals/coloring-page-of-a-smiling-giraffe-standing-beside.svg',
  ];

  /// Animals theme pages still on 1024 artboards until HQ exports exist.
  static const List<String> animalLegacySvgAssets = [];

  // ── Theme: Dinosaurs ───────────────────────────────────────────────────────
  static const List<String> dinosaursImages = [
    'assets/images/Dinosaurs/coloring-page-of-a-friendly-tyrannosaurus-rex-stan (1).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-friendly-tyrannosaurus-rex-stan (2).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-horned-triceratops-standing-cal (1).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-horned-triceratops-standing-cal (2).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-sail-backed-spinosaurus-standin.svg',
    'assets/images/Dinosaurs/coloring-page-of-a-sail-backed-spinosaurus-standin (1).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-small-compsognathus-walking-on-.svg',
    'assets/images/Dinosaurs/coloring-page-of-an-ankylosaurus-with-a-club-tail-.svg',
    'assets/images/Dinosaurs/coloring-page-of-a-plated-stegosaurus-walking-besi.svg',
  ];

  /// Target artboard edge for HQ dinosaur SVGs (from assets/HQ/Dinosaurs).
  static const int dinosaurHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Dinosaurs] via tools/install_hq.py --theme dinos.
  static const List<String> dinosaurHqSvgAssets = [
    'assets/images/Dinosaurs/coloring-page-of-a-friendly-tyrannosaurus-rex-stan (1).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-friendly-tyrannosaurus-rex-stan (2).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-horned-triceratops-standing-cal (1).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-horned-triceratops-standing-cal (2).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-sail-backed-spinosaurus-standin.svg',
    'assets/images/Dinosaurs/coloring-page-of-a-sail-backed-spinosaurus-standin (1).svg',
    'assets/images/Dinosaurs/coloring-page-of-a-small-compsognathus-walking-on-.svg',
    'assets/images/Dinosaurs/coloring-page-of-an-ankylosaurus-with-a-club-tail-.svg',
    'assets/images/Dinosaurs/coloring-page-of-a-plated-stegosaurus-walking-besi.svg',
  ];

  // ── Theme: Fantasy ────────────────────────────────────────────────────────
  static const List<String> fantasyImages = [
    'assets/images/Fantasy/coloring-page-of-a-magical-unicorn-standing-on-a-h.svg',
    'assets/images/Fantasy/coloring-page-of-a-magical-unicorn-standing-on-a-h (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-fairy-with-delicate-wings-flyin.svg',
    'assets/images/Fantasy/coloring-page-of-a-fairy-with-delicate-wings-flyin (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-friendly-dragon-sitting-with-fo.svg',
    'assets/images/Fantasy/coloring-page-of-a-friendly-dragon-sitting-with-fo (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-mermaid-sitting-on-a-rock-with-.svg',
    'assets/images/Fantasy/coloring-page-of-a-mermaid-sitting-on-a-rock-with- (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-princess-in-a-long-flowing-gown (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-friendly-dragon-sitting-on-a-ca.svg',
    'assets/images/Fantasy/coloring-page-of-a-unicorn-walking-through-a-magic.svg',
  ];

  /// Target artboard edge for HQ fantasy SVGs (from assets/HQ/Fantasy).
  static const int fantasyHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Fantasy] via tools/install_hq.py --theme fantasy.
  static const List<String> fantasyHqSvgAssets = [
    'assets/images/Fantasy/coloring-page-of-a-magical-unicorn-standing-on-a-h.svg',
    'assets/images/Fantasy/coloring-page-of-a-magical-unicorn-standing-on-a-h (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-fairy-with-delicate-wings-flyin.svg',
    'assets/images/Fantasy/coloring-page-of-a-fairy-with-delicate-wings-flyin (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-friendly-dragon-sitting-with-fo.svg',
    'assets/images/Fantasy/coloring-page-of-a-friendly-dragon-sitting-with-fo (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-mermaid-sitting-on-a-rock-with-.svg',
    'assets/images/Fantasy/coloring-page-of-a-mermaid-sitting-on-a-rock-with- (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-princess-in-a-long-flowing-gown (1).svg',
    'assets/images/Fantasy/coloring-page-of-a-friendly-dragon-sitting-on-a-ca.svg',
    'assets/images/Fantasy/coloring-page-of-a-unicorn-walking-through-a-magic.svg',
  ];

  // ── Theme: Space ───────────────────────────────────────────────────────────
  static const List<String> spaceImages = [
    'assets/images/Space/coloring-page-of-a-rocket-ship-launching-into-spac.svg',
    'assets/images/Space/coloring-page-of-an-astronaut-floating-in-space-wi.svg',
    'assets/images/Space/coloring-page-of-an-astronaut-inside-a-spaceship-c.svg',
    'assets/images/Space/coloring-page-of-a-man-standing-on-the-moon-surfac.svg',
    'assets/images/Space/coloring-page-of-a-cute-alien-floating-slightly-ab.svg',
    'assets/images/Space/coloring-page-of-a-cute-alien-with-three-eyes-and-.svg',
    'assets/images/Space/coloring-page-of-a-planet-with-rings-like-saturn--.svg',
    'assets/images/Space/coloring-page-of-a-satellite-with-solar-panels-flo.svg',
    'assets/images/Space/coloring-page-of-a-ufo-hovering-above-ground--smoo.svg',
    'assets/images/Space/coloring-page-of-a-futuristic-spaceship-traveling-.svg',
    'assets/images/Space/coloring-page-of-an-astronaut-floating-in-space-ne.svg',
  ];

  /// Target artboard edge for HQ space SVGs (from assets/HQ/Space).
  static const int spaceHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Space] via tools/install_hq.py --theme space.
  static const List<String> spaceHqSvgAssets = [
    'assets/images/Space/coloring-page-of-a-rocket-ship-launching-into-spac.svg',
    'assets/images/Space/coloring-page-of-an-astronaut-floating-in-space-wi.svg',
    'assets/images/Space/coloring-page-of-an-astronaut-inside-a-spaceship-c.svg',
    'assets/images/Space/coloring-page-of-a-man-standing-on-the-moon-surfac.svg',
    'assets/images/Space/coloring-page-of-a-cute-alien-floating-slightly-ab.svg',
    'assets/images/Space/coloring-page-of-a-cute-alien-with-three-eyes-and-.svg',
    'assets/images/Space/coloring-page-of-a-planet-with-rings-like-saturn--.svg',
    'assets/images/Space/coloring-page-of-a-satellite-with-solar-panels-flo.svg',
    'assets/images/Space/coloring-page-of-a-ufo-hovering-above-ground--smoo.svg',
    'assets/images/Space/coloring-page-of-a-futuristic-spaceship-traveling-.svg',
    'assets/images/Space/coloring-page-of-an-astronaut-floating-in-space-ne.svg',
  ];

  // ── Theme: The Beach ───────────────────────────────────────────────────────
  static const List<String> beachImages = [
    'assets/images/The Beach/coloring-page-of-a-beach-umbrella-and-chair-facing.svg',
    'assets/images/The Beach/coloring-page-of-a-cheerful-crab-on-the-beach-with.svg',
    'assets/images/The Beach/coloring-page-of-a-cute-seashell-lying-in-the-sand.svg',
    'assets/images/The Beach/coloring-page-of-a-friendly-beach-bucket-and-shove.svg',
    'assets/images/The Beach/coloring-page-of-a-friendly-mermaid-sitting-on-a-r.svg',
    'assets/images/The Beach/coloring-page-of-a-friendly-sea-turtle-walking-on-.svg',
    'assets/images/The Beach/coloring-page-of-a-happy-dolphin-jumping-over-ocea.svg',
    'assets/images/The Beach/coloring-page-of-a-happy-starfish-resting-on-the-s.svg',
    'assets/images/The Beach/coloring-page-of-a-simple-sandcastle-with-flags-an.svg',
    'assets/images/The Beach/coloring-page-of-a-small-boat-floating-near-the-be.svg',
    'assets/images/The Beach/coloring-page-of-a-sunny-beach-with-palm-trees--ge.svg',
  ];

  /// Target artboard edge for HQ beach SVGs (from assets/HQ/The Beach).
  static const int beachHqArtboardSize = 4096;

  /// Installed from [assets/HQ/The Beach] via tools/install_hq.py --theme beach.
  static const List<String> beachHqSvgAssets = [
    'assets/images/The Beach/coloring-page-of-a-beach-umbrella-and-chair-facing.svg',
    'assets/images/The Beach/coloring-page-of-a-cheerful-crab-on-the-beach-with.svg',
    'assets/images/The Beach/coloring-page-of-a-cute-seashell-lying-in-the-sand.svg',
    'assets/images/The Beach/coloring-page-of-a-friendly-beach-bucket-and-shove.svg',
    'assets/images/The Beach/coloring-page-of-a-friendly-mermaid-sitting-on-a-r.svg',
    'assets/images/The Beach/coloring-page-of-a-friendly-sea-turtle-walking-on-.svg',
    'assets/images/The Beach/coloring-page-of-a-happy-dolphin-jumping-over-ocea.svg',
    'assets/images/The Beach/coloring-page-of-a-happy-starfish-resting-on-the-s.svg',
    'assets/images/The Beach/coloring-page-of-a-simple-sandcastle-with-flags-an.svg',
    'assets/images/The Beach/coloring-page-of-a-small-boat-floating-near-the-be.svg',
    'assets/images/The Beach/coloring-page-of-a-sunny-beach-with-palm-trees--ge.svg',
  ];

  // ── Theme: Monsters ───────────────────────────────────────────────────────
  static const List<String> monstersImages = [
    'assets/images/Monsters/coloring-page-of-a-cute-monster-holding-a-balloon-.svg',
    'assets/images/Monsters/coloring-page-of-a-fluffy-monster-with-small-horns.svg',
    'assets/images/Monsters/coloring-page-of-a-monster-with-striped-body-and-h.svg',
    'assets/images/Monsters/coloring-page-of-a-round-monster-with-tiny-legs-an.svg',
    'assets/images/Monsters/coloring-page-of-a-sleepy-monster-lying-down-with-.svg',
    'assets/images/Monsters/coloring-page-of-a-small-monster-sitting-and-smili.svg',
    'assets/images/Monsters/coloring-page-of-a-friendly-cartoon-monster-with-b.svg',
    'assets/images/Monsters/c--users-elias-onedrive-desktop-py-app-kids-kids-d.svg',
  ];

  /// Target artboard edge for HQ monster SVGs (from assets/HQ/Monsters).
  static const int monstersHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Monsters] via tools/install_hq.py --theme monsters.
  static const List<String> monstersHqSvgAssets = [
    'assets/images/Monsters/coloring-page-of-a-cute-monster-holding-a-balloon-.svg',
    'assets/images/Monsters/coloring-page-of-a-fluffy-monster-with-small-horns.svg',
    'assets/images/Monsters/coloring-page-of-a-monster-with-striped-body-and-h.svg',
    'assets/images/Monsters/coloring-page-of-a-round-monster-with-tiny-legs-an.svg',
    'assets/images/Monsters/coloring-page-of-a-sleepy-monster-lying-down-with-.svg',
    'assets/images/Monsters/coloring-page-of-a-small-monster-sitting-and-smili.svg',
    'assets/images/Monsters/coloring-page-of-a-friendly-cartoon-monster-with-b.svg',
    'assets/images/Monsters/c--users-elias-onedrive-desktop-py-app-kids-kids-d.svg',
  ];

  // ── Theme: Transportation ─────────────────────────────────────────────────
  static const List<String> transportationImages = [
    'assets/images/Transportation/coloring-page-of-a-cheerful-train-with-rounded-wag.svg',
    'assets/images/Transportation/coloring-page-of-a-cute-airplane-flying-among-simp.svg',
    'assets/images/Transportation/coloring-page-of-a-cute-rocket-ship-blasting-into-.svg',
    'assets/images/Transportation/coloring-page-of-a-friendly-bicycle-with-a-basket-.svg',
    'assets/images/Transportation/coloring-page-of-a-friendly-bus-with-big-windows-a.svg',
    'assets/images/Transportation/coloring-page-of-a-friendly-hot-air-balloon-floati.svg',
    'assets/images/Transportation/coloring-page-of-a-happy-submarine-underwater-with.svg',
    'assets/images/Transportation/coloring-page-of-a-playful-helicopter-with-spinnin.svg',
    'assets/images/Transportation/coloring-page-of-a-small-sailboat-with-a-happy-exp.svg',
    'assets/images/Transportation/coloring-page-of-a-smiling-cartoon-car-driving-on-.svg',
    'assets/images/Transportation/coloring-page-of-a-classic-airplane-flying-above-c.svg',
  ];

  /// Target artboard edge for HQ transportation SVGs (from assets/HQ/Transportation).
  static const int transportationHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Transportation] via tools/install_hq.py --theme transportation.
  static const List<String> transportationHqSvgAssets = [
    'assets/images/Transportation/coloring-page-of-a-cheerful-train-with-rounded-wag.svg',
    'assets/images/Transportation/coloring-page-of-a-cute-airplane-flying-among-simp.svg',
    'assets/images/Transportation/coloring-page-of-a-cute-rocket-ship-blasting-into-.svg',
    'assets/images/Transportation/coloring-page-of-a-friendly-bicycle-with-a-basket-.svg',
    'assets/images/Transportation/coloring-page-of-a-friendly-bus-with-big-windows-a.svg',
    'assets/images/Transportation/coloring-page-of-a-friendly-hot-air-balloon-floati.svg',
    'assets/images/Transportation/coloring-page-of-a-happy-submarine-underwater-with.svg',
    'assets/images/Transportation/coloring-page-of-a-playful-helicopter-with-spinnin.svg',
    'assets/images/Transportation/coloring-page-of-a-small-sailboat-with-a-happy-exp.svg',
    'assets/images/Transportation/coloring-page-of-a-smiling-cartoon-car-driving-on-.svg',
    'assets/images/Transportation/coloring-page-of-a-classic-airplane-flying-above-c.svg',
  ];

  // ── Theme: Holidays ───────────────────────────────────────────────────────
  static const List<String> holidaysImages = [
    'assets/images/Holidays/coloring-page-of-a-family-decorating-a-christmas-t.svg',
    'assets/images/Holidays/coloring-page-of-a-family-decorating-stockings-by-.svg',
    'assets/images/Holidays/coloring-page-of-a-family-having-a-festive-new-yea.svg',
    'assets/images/Holidays/coloring-page-of-children-celebrating-a-birthday-w.svg',
    'assets/images/Holidays/coloring-page-of-children-in-halloween-costumes-st.svg',
    'assets/images/Holidays/coloring-page-of-children-lighting-candles-for-han.svg',
    'assets/images/Holidays/coloring-page-of-kids-building-a-snowman-during-wi.svg',
    'assets/images/Holidays/coloring-page-of-kids-in-costumes-trick-or-treatin.svg',
    'assets/images/Holidays/coloring-page-of-a-christmas-tree-decorated-with-o.svg',
    'assets/images/Holidays/coloring-page-of-halloween-pumpkins-with-smiling-f.svg',
  ];

  /// Target artboard edge for HQ holiday SVGs (from assets/HQ/Hollyday).
  static const int holidaysHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Hollyday] via tools/install_hq.py --theme holidays.
  static const List<String> holidaysHqSvgAssets = [
    'assets/images/Holidays/coloring-page-of-a-family-decorating-a-christmas-t.svg',
    'assets/images/Holidays/coloring-page-of-a-family-decorating-stockings-by-.svg',
    'assets/images/Holidays/coloring-page-of-a-family-having-a-festive-new-yea.svg',
    'assets/images/Holidays/coloring-page-of-children-celebrating-a-birthday-w.svg',
    'assets/images/Holidays/coloring-page-of-children-in-halloween-costumes-st.svg',
    'assets/images/Holidays/coloring-page-of-children-lighting-candles-for-han.svg',
    'assets/images/Holidays/coloring-page-of-kids-building-a-snowman-during-wi.svg',
    'assets/images/Holidays/coloring-page-of-kids-in-costumes-trick-or-treatin.svg',
    'assets/images/Holidays/coloring-page-of-a-christmas-tree-decorated-with-o.svg',
    'assets/images/Holidays/coloring-page-of-halloween-pumpkins-with-smiling-f.svg',
  ];

  // ── Theme: Family ─────────────────────────────────────────────────────────
  static const List<String> familyImages = [
    'assets/images/Family/coloring-page-of-a-family-baking-cookies-in-a-kitc.svg',
    'assets/images/Family/coloring-page-of-a-family-celebrating-a-birthday-w.svg',
    'assets/images/Family/coloring-page-of-a-family-having-a-picnic-on-a-bla.svg',
    'assets/images/Family/coloring-page-of-a-family-playing-with-a-ball-outd.svg',
    'assets/images/Family/coloring-page-of-a-family-reading-a-book-together-.svg',
    'assets/images/Family/coloring-page-of-a-family-riding-bikes-together-on.svg',
    'assets/images/Family/coloring-page-of-a-family-walking-a-dog-in-a-simpl.svg',
    'assets/images/Family/coloring-page-of-a-happy-family-holding-hands-in-a.svg',
    'assets/images/Family/coloring-page-of-a-parent-and-child-hugging-with-b.svg',
    'assets/images/Family/coloring-page-of-a-happy-family-sitting-together-o.svg',
    'assets/images/Family/coloring-page-of-a-parent-and-child-holding-hands-.svg',
  ];

  /// Target artboard edge for HQ family SVGs (from assets/HQ/Family).
  static const int familyHqArtboardSize = 4096;

  /// Installed from [assets/HQ/Family] via tools/install_hq.py --theme family.
  static const List<String> familyHqSvgAssets = [
    'assets/images/Family/coloring-page-of-a-family-baking-cookies-in-a-kitc.svg',
    'assets/images/Family/coloring-page-of-a-family-celebrating-a-birthday-w.svg',
    'assets/images/Family/coloring-page-of-a-family-having-a-picnic-on-a-bla.svg',
    'assets/images/Family/coloring-page-of-a-family-playing-with-a-ball-outd.svg',
    'assets/images/Family/coloring-page-of-a-family-reading-a-book-together-.svg',
    'assets/images/Family/coloring-page-of-a-family-riding-bikes-together-on.svg',
    'assets/images/Family/coloring-page-of-a-family-walking-a-dog-in-a-simpl.svg',
    'assets/images/Family/coloring-page-of-a-happy-family-holding-hands-in-a.svg',
    'assets/images/Family/coloring-page-of-a-parent-and-child-hugging-with-b.svg',
    'assets/images/Family/coloring-page-of-a-happy-family-sitting-together-o.svg',
    'assets/images/Family/coloring-page-of-a-parent-and-child-holding-hands-.svg',
  ];

  /// Every themed coloring-page SVG across all theme folders.
  static List<String> get allColoringPageSvgs => [
        ...animalsImages,
        ...dinosaursImages,
        ...fantasyImages,
        ...spaceImages,
        ...beachImages,
        ...monstersImages,
        ...transportationImages,
        ...holidaysImages,
        ...familyImages,
      ];

  /// Bucket-fill region mask PNG paired with a coloring-page [svgPath].
  ///
  static String regionMaskPathForSvg(String svgPath) =>
      svgPath.replaceAll(RegExp(r'\.svg$'), '_mask.png');

  /// Region metadata JSON paired with a coloring-page [svgPath].
  static String regionMaskJsonPathForSvg(String svgPath) =>
      svgPath.replaceAll(RegExp(r'\.svg$'), '_regions.json');

  /// Precomputed region pixel-index binary paired with [regionMaskPathForSvg].
  static String regionMaskIndexPathForSvg(String svgPath) =>
      svgPath.replaceAll(RegExp(r'\.svg$'), '_mask.idx');

  /// Vector bucket-fill polygons traced from mask regions (experimental).
  static String vectorRegionsPathForSvg(String svgPath) =>
      svgPath.replaceAll(RegExp(r'\.svg$'), '_vector_regions.json');
}

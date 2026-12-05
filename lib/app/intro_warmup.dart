import 'package:video_player/video_player.dart';

import '../core/constants/asset_paths.dart';

/// Preloads startup videos off-screen (loading phase) so intro playback does
/// not compete with [ModeSelectScreen] building underneath.
abstract final class IntroWarmup {
  IntroWarmup._();

  static VideoPlayerController? _intro;
  static VideoPlayerController? _themedCard;
  static VideoPlayerController? _freeCard;

  static VideoPlayerController? get introController => _intro;

  /// Parallel: intro file + both mode-select card MP4s.
  static Future<bool> loadAll() async {
    await disposeAll();

    var introOk = false;
    await Future.wait([
      _loadIntro().then((ok) => introOk = ok),
      _loadCard(AssetPaths.modeSelectThemeDrawingAnimation, isThemed: true),
      _loadCard(AssetPaths.modeSelectFreeDrawingAnimation, isThemed: false),
    ]);

    return introOk;
  }

  static Future<bool> _loadIntro() async {
    for (final path in AssetPaths.introVideoCandidates) {
      final controller = VideoPlayerController.asset(
        path,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      )..setVolume(0);

      try {
        await controller.initialize();
        _intro = controller;
        return true;
      } catch (_) {
        await controller.dispose();
      }
    }
    return false;
  }

  static Future<void> _loadCard(String path, {required bool isThemed}) async {
    final controller = VideoPlayerController.asset(
      path,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    )
      ..setLooping(true)
      ..setVolume(0);

    try {
      await controller.initialize();
      if (isThemed) {
        _themedCard = controller;
      } else {
        _freeCard = controller;
      }
    } catch (_) {
      await controller.dispose();
    }
  }

  /// Hands a preloaded card controller to [ThemeModeLoopVideo] (one-shot).
  static VideoPlayerController? takeCardController(String assetPath) {
    if (assetPath == AssetPaths.modeSelectThemeDrawingAnimation) {
      final c = _themedCard;
      _themedCard = null;
      return c;
    }
    if (assetPath == AssetPaths.modeSelectFreeDrawingAnimation) {
      final c = _freeCard;
      _freeCard = null;
      return c;
    }
    return null;
  }

  static Future<void> disposeIntro() async {
    final c = _intro;
    _intro = null;
    if (c != null) {
      try {
        await c.dispose();
      } catch (_) {}
    }
  }

  static Future<void> disposeAll() async {
    await disposeIntro();
    for (final holder in [_themedCard, _freeCard]) {
      if (holder != null) {
        try {
          await holder.dispose();
        } catch (_) {}
      }
    }
    _themedCard = null;
    _freeCard = null;
  }
}

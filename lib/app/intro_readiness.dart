import 'package:flutter/foundation.dart';

/// Fires after the startup intro is removed (or immediately if intro was skipped).
/// [ThemeSelectScreen] cards use this so scale animation starts on the final layout.
class IntroReadiness {
  IntroReadiness._();

  static final ValueNotifier<bool> themeCards = ValueNotifier(false);

  /// When true, mode-select card MP4 widgets may mount (timed before intro ends).
  static final ValueNotifier<bool> modeSelectVideos = ValueNotifier(false);

  static void allowModeSelectVideos() {
    if (modeSelectVideos.value) return;
    modeSelectVideos.value = true;
  }

  static void allowThemeEntrance() {
    if (themeCards.value) return;
    themeCards.value = true;
  }
}

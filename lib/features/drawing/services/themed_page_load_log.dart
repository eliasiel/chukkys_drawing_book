import '../../../core/utils/app_log.dart';

/// Debug-only timings for themed drawing screen startup (stripped in release).
abstract final class ThemedPageLoadLog {
  static final Map<String, Stopwatch> _active = {};

  static void start(String step, {String? path}) {
    final label = _label(step, path);
    _active[label] = Stopwatch()..start();
    appLog('[page load] ▶ $label');
  }

  static void end(String step, {String? path, String? detail}) {
    final label = _label(step, path);
    final sw = _active.remove(label);
    final ms = sw?.elapsedMilliseconds ?? -1;
    final suffix = detail == null ? '' : ' — $detail';
    appLog('[page load] ✓ $label ${ms}ms$suffix');
  }

  /// Sub-step inside a longer phase (no matching start/end pair).
  static void mark(String message) {
    appLog('[page load] · $message');
  }

  static String _label(String step, String? path) =>
      path == null ? step : '$step ($path)';
}

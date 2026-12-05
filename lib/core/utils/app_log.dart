import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

Logger? _logger;

Logger get _l {
  _logger ??= Logger(
    level: Level.debug,
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 8,
      lineLength: 100,
      colors: true,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
  );
  return _logger!;
}

/// Logs only in debug/profile builds; stripped from release binaries.
///
/// Uses the [logger](https://pub.dev/packages/logger) package for formatting.
void appLog(String message, {Object? error, StackTrace? stackTrace}) {
  if (kReleaseMode) return;
  if (error != null) {
    _l.e(message, error: error, stackTrace: stackTrace);
  } else {
    _l.d(message);
  }
}

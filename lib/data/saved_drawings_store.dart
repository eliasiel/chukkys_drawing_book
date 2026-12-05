import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/app_log.dart';

/// Persists drawing snapshots both in-memory (fast reads during the session)
/// and on the device filesystem so they survive the app being killed.
///
/// Layout inside app documents from [getApplicationDocumentsDirectory]:
///   `drawings_index.json` — maps asset paths → filenames
///   `{id}_thumb.png` — thumbnail with SVG baked in
///   `{id}_state.png` — user strokes only (restored on re-open)
class SavedDrawingsStore {
  SavedDrawingsStore._();

  static final Map<String, Uint8List> _thumb = {};
  static final Map<String, Uint8List> _state = {};
  static String? _basePath;
  static Future<void> _pending = Future<void>.value();
  static int _generation = 0;

  /// Wait for all saves and deletes already submitted to the disk queue.
  static Future<void> flush() => _pending;

  static Future<bool> _enqueue(Future<void> Function() operation) {
    final result = _pending.then((_) async {
      try {
        await operation();
        return true;
      } catch (e, st) {
        appLog('Saved drawing disk operation failed', error: e, stackTrace: st);
        return false;
      }
    });
    _pending = result.then((_) {});
    return result;
  }

  static bool has(String path) => _thumb.containsKey(path);
  static Uint8List? getThumb(String path) => _thumb[path];
  static Uint8List? getState(String path) => _state[path];

  /// Removes a drawing from both the in-memory cache and the device filesystem.
  /// Called when the user clears the canvas with the bin button so the blank
  /// state is reflected on the next app launch.
  static Future<bool> delete(String path) {
    _thumb.remove(path);
    _state.remove(path);
    if (_basePath == null) return Future<bool>.value(true);
    return _enqueue(() => _deleteFromDisk(path));
  }

  // ── Startup ───────────────────────────────────────────────────────────────

  /// Call once in [main] before [runApp]. Reads all previously saved drawings
  /// from disk into the in-memory cache so the rest of the app stays sync.
  static Future<void> initialize({String? directoryPath}) async {
    await flush();
    _thumb.clear();
    _state.clear();
    try {
      final dir = directoryPath == null
          ? await getApplicationDocumentsDirectory()
          : Directory(directoryPath);
      _basePath = dir.path;

      final indexFile = File('$_basePath/$_kIndex');
      if (!await indexFile.exists()) return;

      final Map<String, dynamic> index =
          jsonDecode(await indexFile.readAsString()) as Map<String, dynamic>;

      for (final entry in index.entries) {
        final assetPath = entry.key;
        final meta = entry.value as Map<String, dynamic>;

        final tf = File('$_basePath/${meta['thumb']}');
        final sf = File('$_basePath/${meta['state']}');
        if (await tf.exists()) _thumb[assetPath] = await tf.readAsBytes();
        if (await sf.exists()) _state[assetPath] = await sf.readAsBytes();
      }
    } catch (e) {
      appLog('SavedDrawingsStore.initialize error', error: e);
    }
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  /// Updates in-memory cache immediately (so the thumbnail grid refreshes
  /// instantly) and writes to disk asynchronously in the background.
  static Future<bool> save(
    String path, {
    required Uint8List thumb,
    required Uint8List state,
  }) {
    _thumb[path] = thumb;
    _state[path] = state;
    if (_basePath == null) return Future<bool>.value(true);
    return _enqueue(() => _persistAsync(path, thumb, state));
  }

  // ── Internal ──────────────────────────────────────────────────────────────

  static const _kIndex = 'drawings_index.json';

  static Future<Map<String, dynamic>> _readIndex() async {
    final file = File('$_basePath/$_kIndex');
    if (!await file.exists()) return {};
    // Never replace a malformed index with an empty one during a save.
    return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  }

  static Future<void> _writeIndex(Map<String, dynamic> index) async {
    final temporary = File('$_basePath/$_kIndex.tmp');
    await temporary.writeAsString(jsonEncode(index), flush: true);
    await temporary.rename('$_basePath/$_kIndex');
  }

  static Future<void> _removeFiles(dynamic metadata) async {
    if (metadata is! Map) return;
    for (final key in ['thumb', 'state']) {
      final file = File('$_basePath/${metadata[key]}');
      try {
        if (await file.exists()) await file.delete();
      } catch (e) {
        // Unreferenced files are harmless; never roll back a committed index.
        appLog('Saved drawing cleanup failed', error: e);
      }
    }
  }

  static Future<void> _persistAsync(
      String path, Uint8List thumb, Uint8List state) async {
    if (_basePath == null) return;
    final index = await _readIndex();
    final previous = index[path];
    // New filenames keep the previous complete pair intact until commit.
    final id =
        '${_fileId(path)}_${DateTime.now().microsecondsSinceEpoch}_${_generation++}';
    final thumbName = '${id}_thumb.png';
    final stateName = '${id}_state.png';
    await Future.wait([
      File('$_basePath/$thumbName').writeAsBytes(thumb, flush: true),
      File('$_basePath/$stateName').writeAsBytes(state, flush: true),
    ]);
    index[path] = {'thumb': thumbName, 'state': stateName};
    await _writeIndex(index);
    await _removeFiles(previous);
  }

  static Future<void> _deleteFromDisk(String path) async {
    if (_basePath == null) return;
    final index = await _readIndex();
    final previous = index.remove(path);
    if (previous == null) return;
    // Commit deletion before removing files used by the previous index.
    await _writeIndex(index);
    await _removeFiles(previous);
  }

  /// Clears in-memory cache between tests (does not touch disk).
  @visibleForTesting
  static void resetForTest() {
    _thumb.clear();
    _state.clear();
    _basePath = null;
  }

  /// Exposed for unit tests (storage key / filename id derivation).
  @visibleForTesting
  static String storageIdForPath(String path) => _fileId(path);

  /// Converts an asset path to a short, filesystem-safe identifier.
  /// Uses the first 40 sanitised characters + the path's hash so different
  /// SVGs with similar names never collide.
  static String _fileId(String path) {
    final sanitized = path.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final hash = path.hashCode.abs();
    final prefix =
        sanitized.length > 40 ? sanitized.substring(0, 40) : sanitized;
    return '${prefix}_$hash';
  }
}

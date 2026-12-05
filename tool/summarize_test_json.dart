// Parses newline-delimited JSON from `flutter test --file-reporter=json:<path>`.
// Prints one line per completed non-hidden test: "<name> passed" or "<name> failed".

import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/summarize_test_json.dart <events.json>',
    );
    exitCode = 64;
    return;
  }
  final file = File(args.first);
  if (!file.existsSync()) {
    stderr.writeln('File not found: ${file.path}');
    exitCode = 2;
    return;
  }

  final idToName = <int, String>{};
  final passed = <String>[];
  final failed = <String>[];

  for (final raw in file.readAsLinesSync()) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final Object? decoded = jsonDecode(line);
    if (decoded is! Map<String, dynamic>) continue;
    final obj = decoded;
    switch (obj['type']) {
      case 'testStart':
        final test = obj['test'];
        if (test is Map<String, dynamic>) {
          final id = test['id'];
          final name = test['name'];
          if (id is int && name is String) {
            idToName[id] = name;
          }
        }
        break;
      case 'testDone':
        final id = obj['testID'];
        if (id is! int) break;
        final hidden = obj['hidden'] as bool? ?? false;
        if (hidden) break;
        final result = obj['result'] as String?;
        final name = idToName[id] ?? 'test#$id';
        if (result == 'success') {
          passed.add(name);
        } else if (result != null) {
          failed.add(name);
        }
        break;
      default:
        break;
    }
  }

  stdout.writeln('');
  for (final n in passed) {
    stdout.writeln('$n passed');
  }
  for (final n in failed) {
    stdout.writeln('$n failed');
  }
  stdout.writeln(
    '${passed.length} passed${failed.isEmpty ? '' : ', ${failed.length} failed'}.',
  );
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/data/saved_drawings_store.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';

void main() {
  late Directory directory;
  Future<bool> save(String key, int value) => SavedDrawingsStore.save(key,
      thumb: Uint8List.fromList([value]),
      state: Uint8List.fromList([value + 1]));
  Future<void> reload() async {
    await SavedDrawingsStore.flush();
    SavedDrawingsStore.resetForTest();
    await SavedDrawingsStore.initialize(directoryPath: directory.path);
  }

  setUp(() async {
    SavedDrawingsStore.resetForTest();
    directory = await Directory.systemTemp.createTemp('drawing-store-test-');
    await SavedDrawingsStore.initialize(directoryPath: directory.path);
  });
  tearDown(() async {
    await SavedDrawingsStore.flush();
    SavedDrawingsStore.resetForTest();
    await directory.delete(recursive: true);
  });

  test('concurrent saves retain every drawing after restart', () async {
    expect(await Future.wait(List.generate(20, (i) => save('page-$i', i))),
        everyElement(isTrue));
    await reload();
    for (var i = 0; i < 20; i++) {
      expect(SavedDrawingsStore.getState('page-$i'), [i + 1]);
    }
  });

  test('save delete save commits in submission order', () async {
    await Future.wait([
      save('a', 1),
      SavedDrawingsStore.delete('a'),
      save('a', 8),
      save('b', 3)
    ]);
    await reload();
    expect(SavedDrawingsStore.getState('a'), [9]);
    expect(SavedDrawingsStore.getState('b'), [4]);
    expect(
        directory
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.png')),
        hasLength(4));
  });

  test('delete queued behind a save cannot resurrect that drawing', () async {
    await Future.wait([save('a', 1), SavedDrawingsStore.delete('a')]);
    await reload();
    expect(SavedDrawingsStore.has('a'), isFalse);
  });

  test(
      'clearing a legacy paper deletes every key without affecting another paper',
      () async {
    const paper = FreeDrawingPapers.pink;
    await Future.wait([
      save(FreeDrawingSaveKeys.primary(paper.id), 1),
      save(FreeDrawingSaveKeys.legacyKeys(paper).single, 2),
      save(FreeDrawingSaveKeys.primary('blue'), 3),
    ]);
    await FreeDrawingSaveKeys.deleteAll(paper);
    await reload();
    expect(FreeDrawingSaveKeys.loadState(paper), isNull);
    expect(FreeDrawingSaveKeys.loadState(FreeDrawingPapers.blue), [4]);
  });

  test('failed index commit preserves the previous committed pair', () async {
    await save('a', 1);
    final indexFile = File('${directory.path}/drawings_index.json');
    final previous = await indexFile.readAsString();
    // A directory at the temporary index path forces the next commit to fail.
    await Directory('${directory.path}/drawings_index.json.tmp').create();
    expect(await save('a', 8), isFalse);
    expect(await indexFile.readAsString(), previous);
    await reload();
    expect(SavedDrawingsStore.getState('a'), [2]);
  });

  test('malformed index is not silently overwritten by the next save',
      () async {
    final indexFile = File('${directory.path}/drawings_index.json');
    await indexFile.writeAsString('{broken');
    expect(await save('a', 1), isFalse);
    expect(await indexFile.readAsString(), '{broken');
    // The queue remains usable after failure.
    await indexFile.writeAsString(jsonEncode({}));
    expect(await save('b', 2), isTrue);
  });
}

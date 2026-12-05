import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:chukkys_drawing_book/data/saved_drawings_store.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';

void main() {
  setUp(SavedDrawingsStore.resetForTest);

  group('FreeDrawingSaveKeys', () {
    test('loadState prefers canonical id key', () {
      final thumb = Uint8List.fromList([1]);
      final state = Uint8List.fromList([2]);
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKey('pink'),
        thumb: thumb,
        state: state,
      );
      expect(
        FreeDrawingSaveKeys.loadState(FreeDrawingPapers.pink),
        state,
      );
    });

    test('loadState falls back to legacy ARGB key', () {
      final state = Uint8List.fromList([9]);
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKeyArgb(FreeDrawingPapers.yellow.color),
        thumb: Uint8List.fromList([1]),
        state: state,
      );
      expect(
        FreeDrawingSaveKeys.loadState(FreeDrawingPapers.yellow),
        state,
      );
    });

    test('loadState reads white via canonical id key', () {
      final state = Uint8List.fromList([7]);
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKey('white'),
        thumb: Uint8List.fromList([1]),
        state: state,
      );
      expect(
        FreeDrawingSaveKeys.loadState(FreeDrawingPapers.white),
        state,
      );
    });

    test('papers do not share state', () {
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKey('green'),
        thumb: Uint8List.fromList([1]),
        state: Uint8List.fromList([10]),
      );
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKey('blue'),
        thumb: Uint8List.fromList([2]),
        state: Uint8List.fromList([20]),
      );
      expect(
        FreeDrawingSaveKeys.loadState(FreeDrawingPapers.green),
        Uint8List.fromList([10]),
      );
      expect(
        FreeDrawingSaveKeys.loadState(FreeDrawingPapers.blue),
        Uint8List.fromList([20]),
      );
    });

    test('dropLegacySlots removes ARGB key only for that paper', () {
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKey('black'),
        thumb: Uint8List.fromList([1]),
        state: Uint8List.fromList([99]),
      );
      final argbBlack = AssetPaths.freeDrawingSaveKeyArgb(
        FreeDrawingPapers.black.color,
      );
      SavedDrawingsStore.save(
        argbBlack,
        thumb: Uint8List.fromList([2]),
        state: Uint8List.fromList([88]),
      );
      SavedDrawingsStore.save(
        AssetPaths.freeDrawingSaveKey('white'),
        thumb: Uint8List.fromList([3]),
        state: Uint8List.fromList([77]),
      );
      FreeDrawingSaveKeys.dropLegacySlots(FreeDrawingPapers.black);
      expect(SavedDrawingsStore.has(argbBlack), isFalse);
      expect(SavedDrawingsStore.has(AssetPaths.freeDrawingSaveKey('black')), isTrue);
      expect(SavedDrawingsStore.has(AssetPaths.freeDrawingSaveKey('white')), isTrue);
    });
  });
}

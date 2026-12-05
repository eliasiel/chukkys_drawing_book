import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/data/saved_drawings_store.dart';

void main() {
  setUp(SavedDrawingsStore.resetForTest);

  group('SavedDrawingsStore in-memory', () {
    test('save, has, getThumb, getState, delete', () {
      const path = 'assets/themes/lion.svg';
      final thumb = Uint8List.fromList([1, 2, 3]);
      final state = Uint8List.fromList([4, 5, 6]);

      expect(SavedDrawingsStore.has(path), isFalse);
      SavedDrawingsStore.save(path, thumb: thumb, state: state);

      expect(SavedDrawingsStore.has(path), isTrue);
      expect(SavedDrawingsStore.getThumb(path), thumb);
      expect(SavedDrawingsStore.getState(path), state);

      SavedDrawingsStore.delete(path);
      expect(SavedDrawingsStore.has(path), isFalse);
      expect(SavedDrawingsStore.getThumb(path), isNull);
    });

    test('paths are isolated', () {
      SavedDrawingsStore.save(
        'a.svg',
        thumb: Uint8List.fromList([1]),
        state: Uint8List.fromList([2]),
      );
      SavedDrawingsStore.save(
        'b.svg',
        thumb: Uint8List.fromList([3]),
        state: Uint8List.fromList([4]),
      );
      expect(SavedDrawingsStore.has('a.svg'), isTrue);
      expect(SavedDrawingsStore.has('b.svg'), isTrue);
      SavedDrawingsStore.delete('a.svg');
      expect(SavedDrawingsStore.has('a.svg'), isFalse);
      expect(SavedDrawingsStore.has('b.svg'), isTrue);
    });
  });

  group('SavedDrawingsStore.storageIdForPath', () {
    test('stable for same path', () {
      const p = 'assets/icons/cute-lion.svg';
      expect(
        SavedDrawingsStore.storageIdForPath(p),
        SavedDrawingsStore.storageIdForPath(p),
      );
    });

    test('different paths usually differ', () {
      final a = SavedDrawingsStore.storageIdForPath('assets/a.svg');
      final b = SavedDrawingsStore.storageIdForPath('assets/b.svg');
      expect(a, isNot(equals(b)));
    });

    test('sanitises special characters', () {
      final id = SavedDrawingsStore.storageIdForPath('assets/foo bar!.svg');
      expect(id, isNot(contains(' ')));
      expect(id, isNot(contains('!')));
    });
  });
}

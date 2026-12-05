import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:chukkys_drawing_book/features/free_drawing/free_drawing_papers.dart';

void main() {
  group('AssetPaths.freeDrawingSaveKey', () {
    test('uses stable paper id', () {
      expect(
        AssetPaths.freeDrawingSaveKey('blue'),
        '__free_drawing_blue__',
      );
    });

    test('distinct ids get distinct keys', () {
      final keys = FreeDrawingPapers.all
          .map((p) => AssetPaths.freeDrawingSaveKey(p.id))
          .toSet();
      expect(keys, hasLength(FreeDrawingPapers.all.length));
    });
  });

  group('AssetPaths.freeDrawingSaveKeyArgb', () {
    test('legacy ARGB format is separate from id key', () {
      const paper = Color(0xFFB3E5FC);
      expect(
        AssetPaths.freeDrawingSaveKeyArgb(paper),
        isNot(AssetPaths.freeDrawingSaveKey('blue')),
      );
      expect(
        AssetPaths.freeDrawingSaveKeyArgb(paper),
        contains(paper.toARGB32().toRadixString(16)),
      );
    });
  });
}

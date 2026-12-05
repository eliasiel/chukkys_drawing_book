import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';

void main() {
  test('clear and undo invalidate pending fill revisions', () {
    final controller = DrawingController();
    controller.addAction(controller.createStroke());
    final beforeUndo = controller.revision;
    controller.undo();
    expect(controller.isRevisionCurrent(beforeUndo), isFalse);
    final beforeClear = controller.revision;
    controller.clear();
    expect(controller.isRevisionCurrent(beforeClear), isFalse);
    controller.dispose();
  });

  test('stroke changes and disposal invalidate results; tool settings do not',
      () {
    final controller = DrawingController();
    final beforeSettings = controller.revision;
    controller.adjustBrushSize(0.2);
    expect(controller.isRevisionCurrent(beforeSettings), isTrue);
    controller.notifyStrokeUpdate();
    expect(controller.isRevisionCurrent(beforeSettings), isFalse);
    final beforeDispose = controller.revision;
    controller.dispose();
    expect(controller.isRevisionCurrent(beforeDispose), isFalse);
    expect(controller.isDisposed, isTrue);
  });
}

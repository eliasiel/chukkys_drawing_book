import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:chukkys_drawing_book/core/constants/app_colors.dart';
import 'package:chukkys_drawing_book/features/drawing/drawing_controller.dart';
import 'package:chukkys_drawing_book/features/drawing/domain/tool.dart';

void main() {
  testWidgets('Provider exposes DrawingController for color and tool taps',
      (tester) async {
    final ctrl = DrawingController();

    await tester.pumpWidget(
      ChangeNotifierProvider<DrawingController>.value(
        value: ctrl,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              final c = context.watch<DrawingController>();
              return Column(
                children: [
                  Text('color:${c.selectedColor.toARGB32()}'),
                  Text('tool:${c.selectedTool.name}'),
                  TextButton(
                    onPressed: () => c.selectColor(Colors.green),
                    child: const Text('pickGreen'),
                  ),
                  TextButton(
                    onPressed: () => c.selectTool(Tool.brush),
                    child: const Text('pickBrush'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    expect(find.textContaining('color:'), findsOneWidget);
    expect(
      find.text('color:${AppColors.defaultDrawColor.toARGB32()}'),
      findsOneWidget,
    );

    await tester.tap(find.text('pickGreen'));
    await tester.pump();
    expect(find.text('color:${Colors.green.toARGB32()}'), findsOneWidget);

    await tester.tap(find.text('pickBrush'));
    await tester.pump();
    expect(find.text('tool:brush'), findsOneWidget);
  });
}

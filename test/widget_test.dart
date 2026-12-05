import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/app/app.dart';

void main() {
  testWidgets('app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const ChukkysDrawingBookApp());
    await tester.pump();
    expect(find.byType(ChukkysDrawingBookApp), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chukkys_drawing_book/core/constants/app_strings.dart';
import 'package:chukkys_drawing_book/core/theme/app_theme.dart';

void main() {
  testWidgets('MaterialApp + AppTheme builds', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          appBar: AppBar(title: Text(AppStrings.appName)),
          body: const DecoratedBox(
            decoration: BoxDecoration(gradient: AppTheme.introGradient),
            child: Center(child: Text('smoke')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.appName), findsOneWidget);
    expect(find.text('smoke'), findsOneWidget);
  });
}

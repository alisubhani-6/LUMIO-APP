import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/theme/app_theme.dart';

void main() {
  testWidgets('Lumio theme builds without errors', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: const Scaffold(body: Center(child: Text('Lumio'))),
      ),
    );

    expect(find.text('Lumio'), findsOneWidget);
    expect(
      AppTheme.light.textTheme.displayMedium?.fontFamily?.startsWith('Inter'),
      isTrue,
    );
  });
}

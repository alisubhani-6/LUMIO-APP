import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/widgets/lumio_splash_screen.dart';

void main() {
  testWidgets('shows Lumio branding and completes its opening transition', (
    tester,
  ) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(home: LumioSplashScreen(onComplete: () => completed = true)),
    );

    expect(find.text('Lumio'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
    final strips = find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox &&
          (widget.color == const Color(0xFFCFA8F0) ||
              widget.color == const Color(0xFFEE5A20) ||
              widget.color == const Color(0xFF6EC6A8)),
    );
    expect(strips, findsNWidgets(3));
    final splashHeight = tester.getSize(find.byType(LumioSplashScreen)).height;
    for (var index = 0; index < 3; index++) {
      expect(tester.getSize(strips.at(index)).height, splashHeight);
    }
    expect(completed, isFalse);

    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump(const Duration(milliseconds: 600));

    expect(completed, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

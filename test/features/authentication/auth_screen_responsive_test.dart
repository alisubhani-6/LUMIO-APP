import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/features/authentication/presentation/auth_screen.dart';

void main() {
  Future<void> pumpAuthScreen(WidgetTester tester, {required Size size}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: AppTheme.light, home: const AuthScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows editorial welcome panel on wide screens', (tester) async {
    await pumpAuthScreen(tester, size: const Size(1280, 900));

    expect(find.text('Learning is brighter together.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the sign-in form focused on compact screens', (
    tester,
  ) async {
    await pumpAuthScreen(tester, size: const Size(320, 568));

    expect(find.text('Sign in to your Lumio workspace'), findsOneWidget);
    expect(find.text('Learning is brighter together.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

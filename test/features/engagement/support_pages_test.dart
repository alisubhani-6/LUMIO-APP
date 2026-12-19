import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/features/engagement/data/engagement_repository.dart';
import 'package:lumio/features/engagement/presentation/contact_support_view.dart';
import 'package:lumio/features/engagement/presentation/rules_protocols_view.dart';
import 'package:lumio/shared/models/user_profile.dart';

void main() {
  const student = UserProfile(
    id: 'student-id',
    role: AppUserRole.student,
    fullName: 'Lumio Student',
    email: 'student@example.com',
  );

  testWidgets('rules page is separate from contact support', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          platformRulesProvider.overrideWith(
            (ref) async => <PlatformRuleItem>[],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: RulesProtocolsView(currentUser: student)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rules & Protocols'), findsOneWidget);
    expect(find.text('Contact support'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('contact support page is separate from rules', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supportTicketsProvider((
            userId: student.id,
            isAdmin: false,
          )).overrideWith((ref) async => <SupportTicketItem>[]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ContactSupportView(currentUser: student)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Contact support'), findsAtLeastNWidgets(1));
    expect(find.text('Rules & Protocols'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/features/dashboard/data/dashboard_repository.dart';
import 'package:lumio/features/dashboard/presentation/admin_student_assignments_view.dart';
import 'package:lumio/shared/models/user_profile.dart';

void main() {
  const admin = UserProfile(
    id: 'admin-id',
    role: AppUserRole.admin,
    fullName: 'Admin',
    email: 'admin@example.test',
  );
  const student = StudentSummary(
    profile: UserProfile(
      id: 'student-id',
      role: AppUserRole.student,
      fullName: 'Current Student',
      email: 'student@example.test',
    ),
    grade: 'Grade 8',
    curriculum: 'IB',
    subjects: [],
    hourBankBalance: 0,
  );

  testWidgets('dropping a student requires confirmation', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminStudentAssignmentsProvider(admin.id).overrideWith((ref) async {
            return const AdminStudentAssignments(
              waiting: [],
              assigned: [student],
            );
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: AdminStudentAssignmentsView(admin: admin)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Drop'));
    await tester.pumpAndSettle();

    expect(find.text('Drop this student?'), findsOneWidget);
    expect(
      find.textContaining(
        'Existing teacher allocations and class history will remain unchanged.',
      ),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Drop student'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

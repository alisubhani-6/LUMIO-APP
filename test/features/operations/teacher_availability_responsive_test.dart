import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/features/operations/data/operations_repository.dart';
import 'package:lumio/features/operations/presentation/teacher_availability_view.dart';

void main() {
  testWidgets('availability heading and add button fit a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teacherAvailabilityProvider(
            'teacher-id',
          ).overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: TeacherAvailabilityView(teacherId: 'teacher-id'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final title = tester.getRect(find.text('Weekly Teaching Availability'));
    final addButton = tester.getRect(find.text('Add Slot'));
    expect(addButton.top, greaterThan(title.bottom));
    expect(addButton.right, lessThanOrEqualTo(296));
    expect(tester.takeException(), isNull);
  });
}

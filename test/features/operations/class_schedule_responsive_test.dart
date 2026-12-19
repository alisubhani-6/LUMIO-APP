import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:lumio/core/theme/app_colors.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/features/operations/data/operations_repository.dart';
import 'package:lumio/features/operations/presentation/admin_allocations_view.dart';
import 'package:lumio/features/operations/presentation/class_schedule_view.dart';
import 'package:lumio/shared/models/user_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeOperationsRepository extends OperationsRepository {
  _FakeOperationsRepository()
    : this._(
        SupabaseClient(
          'http://localhost:54321',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  _FakeOperationsRepository._(this.client) : super(client);

  final SupabaseClient client;
  String? requestedStudentId;

  @override
  Future<List<AllocationItem>> fetchAllocations({
    String? teacherId,
    String? studentId,
    String? adminId,
  }) async {
    requestedStudentId = studentId;
    return [
      AllocationItem(
        id: 'allocation-id',
        teacherId: 'teacher-id',
        teacherName: 'An Exceptionally Long Teacher Name',
        studentId: 'student-id',
        studentName: 'An Exceptionally Long Student Name',
        subject: 'Advanced Mathematics and Science',
        isActive: true,
        createdAt: DateTime(2026),
      ),
    ];
  }

  @override
  Future<List<AvailabilitySlot>> fetchTeacherAvailability(
    String teacherId,
  ) async => [
    for (var day = 1; day <= 7; day++)
      AvailabilitySlot(
        id: 'slot-$day',
        teacherId: teacherId,
        dayOfWeek: day,
        startTime: '08:00:00',
        endTime: '17:00:00',
        isAvailable: true,
      ),
  ];
}

void main() {
  const teacher = UserProfile(
    id: 'teacher-id',
    role: AppUserRole.teacher,
    fullName: 'Lumio Teacher',
    email: 'teacher@example.com',
  );
  const student = UserProfile(
    id: 'student-id',
    role: AppUserRole.student,
    fullName: 'Lumio Student',
    email: 'student@example.com',
  );
  const admin = UserProfile(
    id: 'admin-id',
    role: AppUserRole.admin,
    fullName: 'Lumio Admin',
    email: 'admin@example.com',
  );
  const classFilter = (
    teacherId: 'teacher-id',
    studentId: null,
    parentId: null,
    adminId: null,
  );
  const adminClassFilter = (
    teacherId: null,
    studentId: null,
    parentId: null,
    adminId: 'admin-id',
  );
  const studentClassFilter = (
    teacherId: null,
    studentId: 'student-id',
    parentId: null,
    adminId: null,
  );
  final today = DateUtils.dateOnly(DateTime.now());
  final session = ManagedClassSession(
    id: 'class-id',
    teacherId: teacher.id,
    teacherName: teacher.fullName,
    studentId: 'student-id',
    studentName: 'A Very Long Student Name',
    subject: 'Advanced Mathematics and Science',
    scheduledStart: today,
    scheduledEnd: today,
    durationHours: 1,
    status: 'scheduled',
    zoomLink: 'https://example.com/meeting',
  );

  testWidgets('schedule page header fits a narrow Android viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managedClassesProvider(
            classFilter,
          ).overrideWith((ref) async => [session]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ClassScheduleView(currentUser: teacher)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Class Schedule & Sessions'), findsOneWidget);
    expect(find.text('Schedule Class'), findsOneWidget);
    expect(find.text('Complete & Deduct'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule page displays all 19 default days when empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managedClassesProvider(classFilter).overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ClassScheduleView(currentUser: teacher)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No class till now'), findsNWidgets(19));
    expect(find.textContaining('From'), findsOneWidget);
    expect(find.textContaining('To'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark schedule filters use readable foreground colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managedClassesProvider(classFilter).overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: ClassScheduleView(currentUser: teacher)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filterTitle = tester.widget<Text>(find.text('Filters'));
    final dateText = tester.widget<Text>(
      find.text(DateFormat('MMM d, yy').format(today)),
    );
    expect(filterTitle.style?.color, AppColors.darkTextPrimary);
    expect(dateText.style?.color, AppColors.darkTextPrimary);
    expect(tester.takeException(), isNull);
  });

  testWidgets('embedded admin schedule shows only today sessions', (
    tester,
  ) async {
    final tomorrow = today.add(const Duration(days: 1));
    final tomorrowSession = ManagedClassSession(
      id: 'tomorrow-class-id',
      teacherId: teacher.id,
      teacherName: teacher.fullName,
      studentId: student.id,
      studentName: student.fullName,
      subject: 'Tomorrow class',
      scheduledStart: tomorrow,
      scheduledEnd: tomorrow.add(const Duration(hours: 1)),
      durationHours: 1,
      status: 'scheduled',
    );
    final todaysSession = ManagedClassSession(
      id: 'today-class-id',
      teacherId: teacher.id,
      teacherName: teacher.fullName,
      studentId: student.id,
      studentName: student.fullName,
      subject: 'Today class',
      scheduledStart: today,
      scheduledEnd: today.add(const Duration(hours: 1)),
      durationHours: 1,
      status: 'scheduled',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managedClassesProvider(
            adminClassFilter,
          ).overrideWith((ref) async => [tomorrowSession, todaysSession]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ClassScheduleView(currentUser: admin, embedded: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today class'), findsOneWidget);
    expect(find.text('Tomorrow class'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('allocation action fits below the title on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allocationsProvider(admin.id).overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: AdminAllocationsView(admin: admin),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final titleRect = tester.getRect(find.text('Student–Teacher Allocations'));
    final buttonRect = tester.getRect(find.text('New Allocation'));
    expect(buttonRect.top, greaterThan(titleRect.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('status filters combine and student filter narrows results', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    ManagedClassSession makeSession({
      required String id,
      required String studentId,
      required String studentName,
      required String subject,
      required String status,
      required int dayOffset,
      DateTime? rescheduledFrom,
    }) {
      final start = today.add(Duration(days: dayOffset, hours: 10));
      return ManagedClassSession(
        id: id,
        teacherId: teacher.id,
        teacherName: teacher.fullName,
        studentId: studentId,
        studentName: studentName,
        subject: subject,
        scheduledStart: start,
        scheduledEnd: start.add(const Duration(hours: 1)),
        durationHours: 1,
        status: status,
        rescheduledFrom: rescheduledFrom,
      );
    }

    final sessions = [
      makeSession(
        id: 'completed',
        studentId: 'student-one',
        studentName: 'First Student',
        subject: 'Completed session',
        status: 'completed',
        dayOffset: 0,
      ),
      makeSession(
        id: 'updated',
        studentId: 'student-two',
        studentName: 'Second Student',
        subject: 'Updated session',
        status: 'scheduled',
        dayOffset: 1,
        rescheduledFrom: today.add(const Duration(days: 1, hours: 9)),
      ),
      makeSession(
        id: 'cancelled',
        studentId: 'student-one',
        studentName: 'First Student',
        subject: 'Cancelled session',
        status: 'cancelled',
        dayOffset: 2,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managedClassesProvider(
            classFilter,
          ).overrideWith((ref) async => sessions),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ClassScheduleView(currentUser: teacher)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('Completed session'), findsOneWidget);
    expect(find.text('Updated session'), findsNothing);
    expect(find.text('Cancelled session'), findsNothing);
    expect(find.text('No class till now'), findsNothing);

    await tester.tap(find.text('Updated'));
    await tester.pumpAndSettle();
    expect(find.text('Completed session'), findsOneWidget);
    expect(find.text('Updated session'), findsOneWidget);
    expect(find.text('Cancelled session'), findsNothing);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second Student').last);
    await tester.pumpAndSettle();
    expect(find.text('Completed session'), findsNothing);
    expect(find.text('Updated session'), findsOneWidget);
    expect(find.text('Cancelled session'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('future classes can only be rescheduled or cancelled', (
    tester,
  ) async {
    final start = DateTime.now().add(const Duration(hours: 2));
    final upcomingSession = ManagedClassSession(
      id: 'upcoming-class',
      teacherId: teacher.id,
      teacherName: teacher.fullName,
      studentId: student.id,
      studentName: student.fullName,
      subject: 'Mathematics',
      scheduledStart: start,
      scheduledEnd: start.add(const Duration(hours: 1)),
      durationHours: 1,
      status: 'scheduled',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          managedClassesProvider(
            classFilter,
          ).overrideWith((ref) async => [upcomingSession]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ClassScheduleView(currentUser: teacher)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Complete & Deduct'), findsNothing);
    expect(find.text('Reschedule'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule dialog fits a narrow Android viewport', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _FakeOperationsRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          operationsRepositoryProvider.overrideWith((ref) => repository),
          managedClassesProvider(
            classFilter,
          ).overrideWith((ref) async => [session]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ClassScheduleView(currentUser: teacher)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schedule Class'));
    await tester.pumpAndSettle();

    expect(find.text('Schedule Class Session'), findsOneWidget);
    expect(find.text('Allocation (Teacher → Student)'), findsOneWidget);
    expect(find.text('In schedule'), findsOneWidget);
    expect(find.text('Ad hoc'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Ad hoc'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(DropdownButtonFormField<String>),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule popup opens filtered to the selected student', (
    tester,
  ) async {
    final repository = _FakeOperationsRepository();
    final studentSchedule = ClassScheduleView(
      currentUser: teacher,
      filterTeacherId: teacher.id,
      filterStudentId: student.id,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          operationsRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    studentSchedule.showScheduleDialog(context, ref),
                child: const Text('Open schedule'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open schedule'));
    await tester.pumpAndSettle();

    expect(repository.requestedStudentId, student.id);
    expect(find.text('Schedule Class Session'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'students can access scheduling without class-management actions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            managedClassesProvider(
              studentClassFilter,
            ).overrideWith((ref) async => []),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: ClassScheduleView(currentUser: student)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Schedule Class'), findsOneWidget);
      expect(find.text('Complete & Deduct'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

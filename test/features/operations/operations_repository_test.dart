import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Request, Response;
import 'package:http/testing.dart';
import 'package:lumio/features/operations/data/operations_repository.dart';
import 'package:lumio/shared/models/user_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'students can schedule classes within assigned teacher working slots',
    () async {
      final date = DateTime.now().add(const Duration(days: 2));
      final startLocal = DateTime(date.year, date.month, date.day, 10);
      var allocationRequestSeen = false;
      Map<String, dynamic>? scheduledClass;

      final httpClient = MockClient((request) async {
        final table = request.url.pathSegments.last;
        if (table == 'teacher_student_allocations' && request.method == 'GET') {
          allocationRequestSeen = true;
          final requiresAllocationConsent = request.url.queryParameters
              .containsKey('consent_confirmed');
          return _jsonResponse(
            request,
            requiresAllocationConsent
                ? []
                : [
                    {'id': 'allocation-id'},
                  ],
          );
        }
        if (table == 'teacher_availability') {
          return _jsonResponse(request, [
            {
              'day_of_week': startLocal.weekday,
              'start_time': '00:00:00',
              'end_time': '23:59:59',
              'is_available': true,
            },
          ]);
        }
        if (table == 'student_profiles') {
          return _jsonResponse(request, [
            {'hour_bank_balance': 10},
          ]);
        }
        if (table == 'class_sessions' && request.method == 'GET') {
          return _jsonResponse(request, []);
        }
        if (table == 'class_sessions' && request.method == 'POST') {
          scheduledClass = jsonDecode(request.body) as Map<String, dynamic>;
          return _jsonResponse(request, []);
        }
        return _jsonResponse(request, []);
      });

      final client = SupabaseClient(
        'http://localhost:54321',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: httpClient,
      );
      final repository = OperationsRepository(client);

      await repository.scheduleClass(
        teacherId: 'teacher-id',
        studentId: 'student-id',
        subject: 'Mathematics',
        actorId: 'student-id',
        actorRole: AppUserRole.student,
        schedulingMode: ClassSchedulingMode.inSchedule,
        startLocal: startLocal,
        durationHours: 1,
        zoomLink: '',
        studentConsentConfirmed: true,
      );

      expect(allocationRequestSeen, isTrue);
      expect(
        scheduledClass?['scheduled_start'],
        startLocal.toUtc().toIso8601String(),
      );
      expect(
        scheduledClass?['scheduled_end'],
        startLocal.add(const Duration(hours: 1)).toUtc().toIso8601String(),
      );
      await client.dispose();
    },
  );

  test('student allocation lookup filters to that student', () async {
    String? allocationStudentFilter;
    final client = _testClient((request) async {
      final table = request.url.pathSegments.last;
      if (table == 'teacher_student_allocations') {
        allocationStudentFilter = request.url.queryParameters['student_id'];
        return _jsonResponse(request, [
          {
            'id': 'allocation-id',
            'teacher_id': 'teacher-id',
            'student_id': 'student-id',
            'subject': 'Mathematics',
            'is_active': true,
            'created_at': '2026-01-01T00:00:00Z',
          },
        ]);
      }
      if (table == 'profiles') {
        return _jsonResponse(request, [
          {'id': 'teacher-id', 'full_name': 'Teacher'},
          {'id': 'student-id', 'full_name': 'Student'},
        ]);
      }
      return _jsonResponse(request, []);
    });

    final allocations = await OperationsRepository(
      client,
    ).fetchAllocations(studentId: 'student-id');

    expect(allocationStudentFilter, 'eq.student-id');
    expect(allocations.single.studentId, 'student-id');
    await client.dispose();
  });

  test('teacher ad-hoc classes can be outside working slots', () async {
    final date = DateTime.now().add(const Duration(days: 2));
    final startLocal = DateTime(date.year, date.month, date.day, 10);
    var availabilityRequested = false;
    final client = _testClient((request) async {
      final table = request.url.pathSegments.last;
      if (table == 'teacher_student_allocations') {
        return _jsonResponse(request, [
          {'id': 'allocation-id'},
        ]);
      }
      if (table == 'teacher_availability') {
        availabilityRequested = true;
        return _jsonResponse(request, []);
      }
      if (table == 'student_profiles') {
        return _jsonResponse(request, [
          {'hour_bank_balance': 10},
        ]);
      }
      return _jsonResponse(request, []);
    });

    await OperationsRepository(client).scheduleClass(
      teacherId: 'teacher-id',
      studentId: 'student-id',
      subject: 'Mathematics',
      actorId: 'teacher-id',
      actorRole: AppUserRole.teacher,
      schedulingMode: ClassSchedulingMode.adHoc,
      startLocal: startLocal,
      durationHours: 1,
      zoomLink: '',
      studentConsentConfirmed: true,
    );

    expect(availabilityRequested, isFalse);
    await client.dispose();
  });

  test('admins cannot create ad-hoc classes', () async {
    var requests = 0;
    final client = _testClient((request) async {
      requests++;
      return _jsonResponse(request, []);
    });

    await expectLater(
      OperationsRepository(client).scheduleClass(
        teacherId: 'teacher-id',
        studentId: 'student-id',
        subject: 'Mathematics',
        actorId: 'admin-id',
        actorRole: AppUserRole.admin,
        schedulingMode: ClassSchedulingMode.adHoc,
        startLocal: DateTime.now().add(const Duration(days: 2)),
        durationHours: 1,
        zoomLink: '',
        studentConsentConfirmed: true,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Only the assigned teacher can schedule an ad-hoc class.',
        ),
      ),
    );

    expect(requests, 0);
    await client.dispose();
  });

  test('admin cannot allocate a student owned by another admin', () async {
    Map<String, dynamic>? allocationInsert;
    final client = _testClient((request) async {
      final table = request.url.pathSegments.last;
      if (table == 'student_profiles') {
        return _jsonResponse(request, [
          {'primary_admin_id': 'another-admin'},
        ]);
      }
      if (table == 'teacher_student_allocations') {
        if (request.method == 'POST') {
          allocationInsert = jsonDecode(request.body) as Map<String, dynamic>;
        }
        return _jsonResponse(request, []);
      }
      return _jsonResponse(request, []);
    });

    await expectLater(
      OperationsRepository(client).createAllocation(
        teacherId: 'teacher-id',
        studentId: 'student-id',
        subject: 'Mathematics',
        adminId: 'admin-id',
        consentConfirmed: true,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Accept this student into your admin roster before allocating a teacher.',
        ),
      ),
    );

    expect(allocationInsert, isNull);
    await client.dispose();
  });

  test('admin can allocate a student after accepting them', () async {
    Map<String, dynamic>? allocationInsert;
    final client = _testClient((request) async {
      final table = request.url.pathSegments.last;
      if (table == 'student_profiles') {
        return _jsonResponse(request, [
          {'primary_admin_id': 'admin-id'},
        ]);
      }
      if (table == 'teacher_student_allocations') {
        if (request.method == 'POST') {
          allocationInsert = jsonDecode(request.body) as Map<String, dynamic>;
        }
        return _jsonResponse(request, []);
      }
      return _jsonResponse(request, []);
    });

    await OperationsRepository(client).createAllocation(
      teacherId: 'teacher-id',
      studentId: 'student-id',
      subject: 'Mathematics',
      adminId: 'admin-id',
      consentConfirmed: true,
    );

    expect(allocationInsert?['student_id'], 'student-id');
    expect(allocationInsert?['allocated_by_admin_id'], 'admin-id');
    await client.dispose();
  });
}

SupabaseClient _testClient(Future<Response> Function(Request request) handler) {
  return SupabaseClient(
    'http://localhost:54321',
    'test-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient(handler),
  );
}

Response _jsonResponse(Request request, Object body) => Response(
  jsonEncode(body),
  200,
  request: request,
  headers: const {'content-type': 'application/json'},
);

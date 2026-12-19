import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Request, Response;
import 'package:http/testing.dart';
import 'package:lumio/features/dashboard/data/dashboard_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'admin dashboard only includes students assigned to that admin',
    () async {
      final client = _testClient((request) async {
        final table = request.url.pathSegments.last;
        if (table == 'student_profiles') {
          return _jsonResponse(request, [
            {
              'user_id': 'owned-student',
              'primary_admin_id': 'admin-id',
              'grade': 'Grade 10',
              'curriculum': 'IGCSE',
              'hour_bank_balance': 4,
            },
          ]);
        }
        if (table == 'profiles') {
          if (request.url.queryParameters['role'] == 'eq.teacher') {
            return _jsonResponse(request, [
              {'id': 'teacher-id', 'role': 'teacher', 'full_name': 'Teacher'},
            ]);
          }
          return _jsonResponse(request, [
            {
              'id': 'owned-student',
              'role': 'student',
              'full_name': 'Owned Student',
            },
          ]);
        }
        return _jsonResponse(request, []);
      });

      final dashboard = await DashboardRepository(
        client,
      ).fetchAdminDashboard('admin-id');

      expect(dashboard.students.map((student) => student.profile.id), [
        'owned-student',
      ]);
      expect(dashboard.teachers.map((teacher) => teacher.id), ['teacher-id']);
      await client.dispose();
    },
  );

  test(
    'admin dashboard still loads teachers when no students are assigned',
    () async {
      final client = _testClient((request) async {
        if (request.url.pathSegments.last == 'profiles') {
          return _jsonResponse(request, [
            {'id': 'teacher-id', 'role': 'teacher', 'full_name': 'Teacher'},
          ]);
        }
        return _jsonResponse(request, []);
      });

      final dashboard = await DashboardRepository(
        client,
      ).fetchAdminDashboard('admin-id');

      expect(dashboard.students, isEmpty);
      expect(dashboard.teachers.single.id, 'teacher-id');
      await client.dispose();
    },
  );

  test(
    'student assignment lists separate waiting and owned students',
    () async {
      final client = _testClient((request) async {
        final table = request.url.pathSegments.last;
        if (table == 'student_profiles') {
          if (request.url.queryParameters['primary_admin_id'] == 'is.null') {
            return _jsonResponse(request, [
              {
                'user_id': 'waiting-student',
                'primary_admin_id': null,
                'grade': 'Grade 7',
                'curriculum': 'IB',
                'subjects': ['Math'],
                'hour_bank_balance': 0,
              },
              {
                'user_id': 'teacher-id',
                'primary_admin_id': null,
                'grade': null,
                'curriculum': null,
                'subjects': [],
                'hour_bank_balance': 0,
              },
            ]);
          }
          return _jsonResponse(request, [
            {
              'user_id': 'owned-student',
              'primary_admin_id': 'admin-id',
              'grade': 'Grade 10',
              'curriculum': 'IGCSE',
              'subjects': ['English'],
              'hour_bank_balance': 3,
            },
          ]);
        }
        if (table == 'profiles') {
          return _jsonResponse(request, [
            {
              'id': 'waiting-student',
              'role': 'student',
              'full_name': 'Waiting Student',
            },
            {
              'id': 'owned-student',
              'role': 'student',
              'full_name': 'Owned Student',
            },
            {'id': 'teacher-id', 'role': 'teacher', 'full_name': 'Teacher'},
          ]);
        }
        return _jsonResponse(request, []);
      });

      final assignments = await DashboardRepository(
        client,
      ).fetchAdminStudentAssignments('admin-id');

      expect(assignments.waiting.single.profile.id, 'waiting-student');
      expect(assignments.assigned.single.profile.id, 'owned-student');
      expect(assignments.skippedInvalidProfiles, 1);
      await client.dispose();
    },
  );

  test('accepting a student only claims an unassigned profile', () async {
    Request? updateRequest;
    final client = _testClient((request) async {
      if (request.url.pathSegments.last == 'student_profiles' &&
          request.method == 'PATCH') {
        updateRequest = request;
        return _jsonResponse(request, [
          {'user_id': 'student-id'},
        ]);
      }
      return _jsonResponse(request, []);
    });

    await DashboardRepository(
      client,
    ).acceptStudent(studentId: 'student-id', adminId: 'admin-id');

    expect(updateRequest, isNotNull);
    expect(jsonDecode(updateRequest!.body), {'primary_admin_id': 'admin-id'});
    expect(updateRequest!.url.queryParameters['primary_admin_id'], 'is.null');
    await client.dispose();
  });

  test('dropping a student clears only this admin assignment', () async {
    Request? updateRequest;
    final client = _testClient((request) async {
      if (request.url.pathSegments.last == 'student_profiles' &&
          request.method == 'PATCH') {
        updateRequest = request;
        return _jsonResponse(request, [
          {'user_id': 'student-id'},
        ]);
      }
      return _jsonResponse(request, []);
    });

    await DashboardRepository(
      client,
    ).dropStudent(studentId: 'student-id', adminId: 'admin-id');

    expect(updateRequest, isNotNull);
    expect(jsonDecode(updateRequest!.body), {'primary_admin_id': null});
    expect(
      updateRequest!.url.queryParameters['primary_admin_id'],
      'eq.admin-id',
    );
    await client.dispose();
  });

  test('accept cannot overwrite a claim made by another admin', () async {
    final client = _testClient((request) async {
      if (request.url.pathSegments.last == 'student_profiles') {
        return _jsonResponse(
          request,
          request.method == 'PATCH'
              ? []
              : [
                  {'primary_admin_id': 'another-admin'},
                ],
        );
      }
      return _jsonResponse(request, []);
    });

    await expectLater(
      DashboardRepository(
        client,
      ).acceptStudent(studentId: 'student-id', adminId: 'admin-id'),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Another administrator has already accepted this student.',
        ),
      ),
    );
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

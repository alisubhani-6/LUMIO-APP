import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../authentication/data/auth_repository.dart';
import '../../../shared/models/user_profile.dart';

class StudentSummary {
  final UserProfile profile;
  final String grade;
  final String curriculum;
  final List<String> subjects;
  final double hourBankBalance;
  final String? primaryAdminName;
  final String? timezone;
  final int upcomingClassesCount;

  const StudentSummary({
    required this.profile,
    required this.grade,
    required this.curriculum,
    required this.subjects,
    required this.hourBankBalance,
    this.primaryAdminName,
    this.timezone,
    this.upcomingClassesCount = 0,
  });
}

class ClassSessionSummary {
  final String id;
  final String subject;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final double durationHours;
  final String status;
  final String? zoomLink;
  final String counterpartName;

  const ClassSessionSummary({
    required this.id,
    required this.subject,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.durationHours,
    required this.status,
    this.zoomLink,
    required this.counterpartName,
  });
}

class StudentDashboardData {
  final StudentSummary summary;
  final UserProfile? linkedParent;
  final List<UserProfile> assignedTeachers;
  final List<ClassSessionSummary> upcomingClasses;

  const StudentDashboardData({
    required this.summary,
    this.linkedParent,
    required this.assignedTeachers,
    required this.upcomingClasses,
  });
}

class ParentDashboardData {
  final List<StudentSummary> children;
  final List<ClassSessionSummary> upcomingClasses;

  const ParentDashboardData({
    required this.children,
    required this.upcomingClasses,
  });

  double get totalRemainingHours =>
      children.fold(0.0, (sum, c) => sum + c.hourBankBalance);
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(supabaseClientProvider));
});

final parentDashboardProvider =
    FutureProvider.family<ParentDashboardData, String>((ref, parentId) {
      return ref
          .watch(dashboardRepositoryProvider)
          .fetchParentDashboard(parentId);
    });

final studentDashboardProvider =
    FutureProvider.family<StudentDashboardData, String>((ref, studentId) {
      return ref
          .watch(dashboardRepositoryProvider)
          .fetchStudentDashboard(studentId);
    });

class DashboardRepository {
  final SupabaseClient _client;
  DashboardRepository(this._client);

  Future<ParentDashboardData> fetchParentDashboard(String parentId) async {
    final links = await _client
        .from('parent_student_links')
        .select('student_id')
        .eq('parent_id', parentId);

    final studentIds = (links as List)
        .map((e) => e['student_id'] as String)
        .toList();

    if (studentIds.isEmpty) {
      return const ParentDashboardData(children: [], upcomingClasses: []);
    }

    final profilesRaw = await _client
        .from('profiles')
        .select()
        .inFilter('id', studentIds);
    final studentDetailsRaw = await _client
        .from('student_profiles')
        .select()
        .inFilter('user_id', studentIds);

    final detailsById = <String, Map<String, dynamic>>{
      for (final row in (studentDetailsRaw as List))
        row['user_id'] as String: Map<String, dynamic>.from(row),
    };

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final classesRaw = await _client
        .from('class_sessions')
        .select()
        .inFilter('student_id', studentIds)
        .eq('status', 'scheduled')
        .gte('scheduled_start', nowIso)
        .order('scheduled_start', ascending: true);

    final children = <StudentSummary>[];
    final nameById = <String, String>{};

    for (final raw in (profilesRaw as List)) {
      final profile = UserProfile.fromMap(Map<String, dynamic>.from(raw));
      nameById[profile.id] = profile.fullName;
      final detail = detailsById[profile.id] ?? {};
      final classCount = (classesRaw as List)
          .where((c) => c['student_id'] == profile.id)
          .length;

      children.add(
        StudentSummary(
          profile: profile,
          grade: (detail['grade'] as String?) ?? 'Not set',
          curriculum: (detail['curriculum'] as String?) ?? 'Not set',
          subjects: List<String>.from(detail['subjects'] ?? const []),
          hourBankBalance: ((detail['hour_bank_balance'] as num?) ?? 0)
              .toDouble(),
          upcomingClassesCount: classCount,
        ),
      );
    }

    final upcoming = (classesRaw as List).map((c) {
      return ClassSessionSummary(
        id: c['id'] as String,
        subject: c['subject'] as String,
        scheduledStart: DateTime.parse(
          c['scheduled_start'] as String,
        ).toLocal(),
        scheduledEnd: DateTime.parse(c['scheduled_end'] as String).toLocal(),
        durationHours: ((c['duration_hours'] as num?) ?? 1).toDouble(),
        status: c['status'] as String,
        zoomLink: c['zoom_link'] as String?,
        counterpartName: nameById[c['student_id']] ?? 'Student',
      );
    }).toList();

    return ParentDashboardData(children: children, upcomingClasses: upcoming);
  }

  Future<StudentDashboardData> fetchStudentDashboard(String studentId) async {
    final profileRaw = await _client
        .from('profiles')
        .select()
        .eq('id', studentId)
        .single();
    final detailRaw = await _client
        .from('student_profiles')
        .select()
        .eq('user_id', studentId)
        .maybeSingle();

    String? adminName;
    final adminId = detailRaw?['primary_admin_id'] as String?;
    if (adminId != null) {
      final adminRow = await _client
          .from('profiles')
          .select('full_name')
          .eq('id', adminId)
          .maybeSingle();
      adminName = adminRow?['full_name'] as String?;
    }

    // Check if a parent is already linked (max 1 parent rule)
    UserProfile? linkedParent;
    final linkRow = await _client
        .from('parent_student_links')
        .select('parent_id')
        .eq('student_id', studentId)
        .maybeSingle();
    if (linkRow != null) {
      final parentRow = await _client
          .from('profiles')
          .select()
          .eq('id', linkRow['parent_id'] as String)
          .maybeSingle();
      if (parentRow != null) {
        linkedParent = UserProfile.fromMap(
          Map<String, dynamic>.from(parentRow),
        );
      }
    }

    // Assigned teachers
    final allocRows = await _client
        .from('teacher_student_allocations')
        .select('teacher_id')
        .eq('student_id', studentId)
        .eq('is_active', true);

    final teacherIds = (allocRows as List)
        .map((e) => e['teacher_id'] as String)
        .toList();
    final teachers = <UserProfile>[];
    final teacherNames = <String, String>{};
    if (teacherIds.isNotEmpty) {
      final tRows = await _client
          .from('profiles')
          .select()
          .inFilter('id', teacherIds);
      for (final row in (tRows as List)) {
        final t = UserProfile.fromMap(Map<String, dynamic>.from(row));
        teachers.add(t);
        teacherNames[t.id] = t.fullName;
      }
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final classesRaw = await _client
        .from('class_sessions')
        .select()
        .eq('student_id', studentId)
        .eq('status', 'scheduled')
        .gte('scheduled_start', nowIso)
        .order('scheduled_start', ascending: true);

    final upcoming = (classesRaw as List).map((c) {
      return ClassSessionSummary(
        id: c['id'] as String,
        subject: c['subject'] as String,
        scheduledStart: DateTime.parse(
          c['scheduled_start'] as String,
        ).toLocal(),
        scheduledEnd: DateTime.parse(c['scheduled_end'] as String).toLocal(),
        durationHours: ((c['duration_hours'] as num?) ?? 1).toDouble(),
        status: c['status'] as String,
        zoomLink: c['zoom_link'] as String?,
        counterpartName: teacherNames[c['teacher_id']] ?? 'Assigned Teacher',
      );
    }).toList();

    return StudentDashboardData(
      summary: StudentSummary(
        profile: UserProfile.fromMap(Map<String, dynamic>.from(profileRaw)),
        grade: (detailRaw?['grade'] as String?) ?? 'Not set',
        curriculum: (detailRaw?['curriculum'] as String?) ?? 'Not set',
        subjects: List<String>.from(detailRaw?['subjects'] ?? const []),
        hourBankBalance: ((detailRaw?['hour_bank_balance'] as num?) ?? 0)
            .toDouble(),
        primaryAdminName: adminName,
        upcomingClassesCount: upcoming.length,
      ),
      linkedParent: linkedParent,
      assignedTeachers: teachers,
      upcomingClasses: upcoming,
    );
  }
}

class ProfileChangeRequestItem {
  final String id;
  final String teacherId;
  final String teacherName;
  final String? requestedFullName;
  final String? requestedPhone;
  final String? requestedQualifications;
  final List<String> requestedSubjects;
  final List<String> requestedCurricula;
  final String status;
  final DateTime createdAt;

  const ProfileChangeRequestItem({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    this.requestedFullName,
    this.requestedPhone,
    this.requestedQualifications,
    this.requestedSubjects = const [],
    this.requestedCurricula = const [],
    required this.status,
    required this.createdAt,
  });
}

class TeacherDashboardData {
  final UserProfile profile;
  final String qualifications;
  final List<String> subjects;
  final List<String> curricula;
  final double ratingAvg;
  final int ratingCount;
  final double totalCompletedHours;
  final double monthlyCompletedHours;
  final List<StudentSummary> assignedStudents;
  final List<ClassSessionSummary> todaysClasses;
  final List<ProfileChangeRequestItem> changeRequests;

  const TeacherDashboardData({
    required this.profile,
    required this.qualifications,
    required this.subjects,
    required this.curricula,
    required this.ratingAvg,
    required this.ratingCount,
    required this.totalCompletedHours,
    required this.monthlyCompletedHours,
    required this.assignedStudents,
    required this.todaysClasses,
    required this.changeRequests,
  });
}

class AdminDashboardData {
  final List<StudentSummary> students;
  final List<UserProfile> teachers;
  final int unassignedStudentsCount;
  final double totalCompletedHours;
  final double monthlyCompletedHours;
  final List<ProfileChangeRequestItem> pendingProfileRequests;

  const AdminDashboardData({
    required this.students,
    required this.teachers,
    required this.unassignedStudentsCount,
    required this.totalCompletedHours,
    required this.monthlyCompletedHours,
    required this.pendingProfileRequests,
  });
}

class AdminStudentAssignments {
  final List<StudentSummary> waiting;
  final List<StudentSummary> assigned;
  final int skippedInvalidProfiles;

  const AdminStudentAssignments({
    required this.waiting,
    required this.assigned,
    this.skippedInvalidProfiles = 0,
  });
}

final teacherDashboardProvider =
    FutureProvider.family<TeacherDashboardData, String>((ref, teacherId) {
      return ref
          .watch(dashboardRepositoryProvider)
          .fetchTeacherDashboard(teacherId);
    });

final adminDashboardProvider =
    FutureProvider.family<AdminDashboardData, String>((ref, adminId) {
      return ref
          .watch(dashboardRepositoryProvider)
          .fetchAdminDashboard(adminId);
    });

final adminStudentAssignmentsProvider =
    FutureProvider.family<AdminStudentAssignments, String>((ref, adminId) {
      return ref
          .watch(dashboardRepositoryProvider)
          .fetchAdminStudentAssignments(adminId);
    });

extension TeacherAndAdminDashboardExt on DashboardRepository {
  Future<TeacherDashboardData> fetchTeacherDashboard(String teacherId) async {
    final profileRaw = await _client
        .from('profiles')
        .select()
        .eq('id', teacherId)
        .single();
    final tDetail = await _client
        .from('teacher_profiles')
        .select()
        .eq('user_id', teacherId)
        .maybeSingle();

    final allocRows = await _client
        .from('teacher_student_allocations')
        .select('student_id')
        .eq('teacher_id', teacherId)
        .eq('is_active', true);

    final studentIds = (allocRows as List)
        .map((e) => e['student_id'] as String)
        .toList();

    final assignedStudents = <StudentSummary>[];
    final studentNames = <String, String>{};

    if (studentIds.isNotEmpty) {
      final sProfiles = await _client
          .from('profiles')
          .select()
          .inFilter('id', studentIds);
      final sDetails = await _client
          .from('student_profiles')
          .select()
          .inFilter('user_id', studentIds);

      final detailMap = <String, Map<String, dynamic>>{
        for (final row in (sDetails as List))
          row['user_id'] as String: Map<String, dynamic>.from(row),
      };

      final adminIds = detailMap.values
          .map((detail) => detail['primary_admin_id'] as String?)
          .whereType<String>()
          .toSet();
      final adminNames = <String, String>{};
      if (adminIds.isNotEmpty) {
        final adminRows = await _client
            .from('profiles')
            .select('id, full_name')
            .inFilter('id', adminIds.toList());
        for (final row in (adminRows as List)) {
          adminNames[row['id'] as String] =
              (row['full_name'] as String?) ?? 'Administrator';
        }
      }

      for (final raw in (sProfiles as List)) {
        final sp = UserProfile.fromMap(Map<String, dynamic>.from(raw));
        studentNames[sp.id] = sp.fullName;
        final d = detailMap[sp.id] ?? {};
        final adminId = d['primary_admin_id'] as String?;
        assignedStudents.add(
          StudentSummary(
            profile: sp,
            grade: (d['grade'] as String?) ?? 'Not set',
            curriculum: (d['curriculum'] as String?) ?? 'Not set',
            subjects: List<String>.from(d['subjects'] ?? const []),
            hourBankBalance: ((d['hour_bank_balance'] as num?) ?? 0).toDouble(),
            primaryAdminName: adminId == null ? null : adminNames[adminId],
            timezone:
                sp.timezone ??
                d['timezone'] as String? ??
                d['time_zone'] as String?,
          ),
        );
      }
    }

    final sessionsRaw = await _client
        .from('class_sessions')
        .select()
        .eq('teacher_id', teacherId)
        .order('scheduled_start', ascending: true);

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final monthStart = DateTime(now.year, now.month, 1);

    double totalHours = 0;
    double monthHours = 0;
    final todaysClasses = <ClassSessionSummary>[];

    for (final c in (sessionsRaw as List)) {
      final start = DateTime.parse(c['scheduled_start'] as String).toLocal();
      final end = DateTime.parse(c['scheduled_end'] as String).toLocal();
      final dur = ((c['duration_hours'] as num?) ?? 1).toDouble();
      final status = c['status'] as String;

      if (status == 'completed') {
        totalHours += dur;
        if (!start.isBefore(monthStart)) {
          monthHours += dur;
        }
      }

      if (!start.isBefore(todayStart) && start.isBefore(tomorrowStart)) {
        todaysClasses.add(
          ClassSessionSummary(
            id: c['id'] as String,
            subject: c['subject'] as String,
            scheduledStart: start,
            scheduledEnd: end,
            durationHours: dur,
            status: status,
            zoomLink: c['zoom_link'] as String?,
            counterpartName: studentNames[c['student_id']] ?? 'Student',
          ),
        );
      }
    }

    final reqRows = await _client
        .from('profile_change_requests')
        .select()
        .eq('teacher_id', teacherId)
        .order('created_at', ascending: false);

    final teacherProfile = UserProfile.fromMap(
      Map<String, dynamic>.from(profileRaw),
    );
    final requests = (reqRows as List).map((r) {
      return ProfileChangeRequestItem(
        id: r['id'] as String,
        teacherId: teacherId,
        teacherName: teacherProfile.fullName,
        requestedFullName: r['requested_full_name'] as String?,
        requestedPhone: r['requested_phone'] as String?,
        requestedQualifications: r['requested_qualifications'] as String?,
        requestedSubjects: List<String>.from(
          r['requested_subjects'] ?? const [],
        ),
        requestedCurricula: List<String>.from(
          r['requested_curricula'] ?? const [],
        ),
        status: r['status'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();

    return TeacherDashboardData(
      profile: teacherProfile,
      qualifications:
          (tDetail?['qualifications'] as String?) ?? 'Not specified',
      subjects: List<String>.from(tDetail?['subjects'] ?? const []),
      curricula: List<String>.from(tDetail?['curricula'] ?? const []),
      ratingAvg: ((tDetail?['rating_avg'] as num?) ?? 5.0).toDouble(),
      ratingCount: (tDetail?['rating_count'] as int?) ?? 0,
      totalCompletedHours: totalHours,
      monthlyCompletedHours: monthHours,
      assignedStudents: assignedStudents,
      todaysClasses: todaysClasses,
      changeRequests: requests,
    );
  }

  Future<void> submitTeacherProfileChangeRequest({
    required String teacherId,
    required String fullName,
    required String phone,
    required String qualifications,
    required List<String> subjects,
    required List<String> curricula,
  }) async {
    await _client.from('profile_change_requests').insert({
      'teacher_id': teacherId,
      'requested_full_name': fullName.trim(),
      'requested_phone': phone.trim(),
      'requested_qualifications': qualifications.trim(),
      'requested_subjects': subjects,
      'requested_curricula': curricula,
      'status': 'pending',
    });
  }

  Future<AdminDashboardData> fetchAdminDashboard(String adminId) async {
    final studentDetailsRaw = await _client
        .from('student_profiles')
        .select()
        .eq('primary_admin_id', adminId);
    final studentDetails = List<Map<String, dynamic>>.from(
      studentDetailsRaw as List,
    );
    final studentIds = studentDetails
        .map((row) => row['user_id'] as String)
        .toSet();
    final studentProfilesRaw = studentIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client
              .from('profiles')
              .select()
              .inFilter('id', studentIds.toList())
              .order('created_at', ascending: false);
    final studentProfiles = List<Map<String, dynamic>>.from(
      studentProfilesRaw as List,
    );
    final studentDetailsById = <String, Map<String, dynamic>>{
      for (final row in studentDetails) row['user_id'] as String: row,
    };
    final activeAllocsRaw = studentIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client
              .from('teacher_student_allocations')
              .select('student_id, teacher_id')
              .eq('is_active', true)
              .inFilter('student_id', studentIds.toList());

    final assignedStudentIds = (activeAllocsRaw as List)
        .map((e) => e['student_id'] as String)
        .toSet();
    final teacherIds = (activeAllocsRaw as List)
        .map((e) => e['teacher_id'] as String)
        .toSet();

    final teacherRows = await _client
        .from('profiles')
        .select()
        .eq('role', 'teacher')
        .order('created_at', ascending: false);
    final eligibleTeachers = List<Map<String, dynamic>>.from(teacherRows);

    final students = <StudentSummary>[];
    final teachers = <UserProfile>[];
    final nameById = <String, String>{};
    int unassignedCount = 0;

    final profileRows = <Map<String, dynamic>>[
      ...studentProfiles,
      ...eligibleTeachers,
    ];

    for (final raw in profileRows) {
      final p = UserProfile.fromMap(Map<String, dynamic>.from(raw));
      nameById[p.id] = p.fullName;

      if (p.role == AppUserRole.student) {
        final d = studentDetailsById[p.id] ?? {};
        if (!assignedStudentIds.contains(p.id)) {
          unassignedCount++;
        }
        students.add(
          StudentSummary(
            profile: p,
            grade: (d['grade'] as String?) ?? 'Not set',
            curriculum: (d['curriculum'] as String?) ?? 'Not set',
            subjects: List<String>.from(d['subjects'] ?? const []),
            hourBankBalance: ((d['hour_bank_balance'] as num?) ?? 0).toDouble(),
          ),
        );
      } else if (p.role == AppUserRole.teacher) {
        teachers.add(p);
      }
    }

    final completedSessions = studentIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client
              .from('class_sessions')
              .select('duration_hours, scheduled_start')
              .eq('status', 'completed')
              .inFilter('student_id', studentIds.toList());

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    double totalHours = 0;
    double monthHours = 0;

    for (final s in (completedSessions as List)) {
      final dur = ((s['duration_hours'] as num?) ?? 0).toDouble();
      final start = DateTime.parse(s['scheduled_start'] as String).toLocal();
      totalHours += dur;
      if (!start.isBefore(monthStart)) {
        monthHours += dur;
      }
    }

    final pendingReqsRaw = teacherIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client
              .from('profile_change_requests')
              .select()
              .eq('status', 'pending')
              .inFilter('teacher_id', teacherIds.toList())
              .order('created_at', ascending: true);

    final pendingRequests = (pendingReqsRaw as List).map((r) {
      final tid = r['teacher_id'] as String;
      return ProfileChangeRequestItem(
        id: r['id'] as String,
        teacherId: tid,
        teacherName: nameById[tid] ?? 'Teacher',
        requestedFullName: r['requested_full_name'] as String?,
        requestedPhone: r['requested_phone'] as String?,
        requestedQualifications: r['requested_qualifications'] as String?,
        requestedSubjects: List<String>.from(
          r['requested_subjects'] ?? const [],
        ),
        requestedCurricula: List<String>.from(
          r['requested_curricula'] ?? const [],
        ),
        status: r['status'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();

    return AdminDashboardData(
      students: students,
      teachers: teachers,
      unassignedStudentsCount: unassignedCount,
      totalCompletedHours: totalHours,
      monthlyCompletedHours: monthHours,
      pendingProfileRequests: pendingRequests,
    );
  }

  Future<AdminStudentAssignments> fetchAdminStudentAssignments(
    String adminId,
  ) async {
    final waitingRowsRaw = await _client
        .from('student_profiles')
        .select(
          'user_id, primary_admin_id, grade, curriculum, subjects, hour_bank_balance',
        )
        .isFilter('primary_admin_id', null);
    final assignedRowsRaw = await _client
        .from('student_profiles')
        .select(
          'user_id, primary_admin_id, grade, curriculum, subjects, hour_bank_balance',
        )
        .eq('primary_admin_id', adminId);
    final waitingRows = List<Map<String, dynamic>>.from(waitingRowsRaw as List);
    final assignedRows = List<Map<String, dynamic>>.from(
      assignedRowsRaw as List,
    );
    final studentIds = {
      ...waitingRows.map((row) => row['user_id'] as String),
      ...assignedRows.map((row) => row['user_id'] as String),
    };
    final profilesRaw = studentIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _client
              .from('profiles')
              .select()
              .inFilter('id', studentIds.toList());
    final profilesById = {
      for (final row in (profilesRaw as List))
        row['id'] as String: Map<String, dynamic>.from(row),
    };

    StudentSummary toSummary(Map<String, dynamic> details) {
      final studentId = details['user_id'] as String;
      final profileRow = profilesById[studentId];
      if (profileRow == null) {
        throw StateError(
          'Student profile $studentId is missing or is not visible to this administrator.',
        );
      }
      final profile = UserProfile.fromMap(profileRow);
      return StudentSummary(
        profile: profile,
        grade: details['grade'] as String? ?? 'Not set',
        curriculum: details['curriculum'] as String? ?? 'Not set',
        subjects: List<String>.from(details['subjects'] ?? const []),
        hourBankBalance: ((details['hour_bank_balance'] as num?) ?? 0)
            .toDouble(),
      );
    }

    final waiting = <StudentSummary>[];
    final assigned = <StudentSummary>[];
    var skippedInvalidProfiles = 0;
    for (final row in waitingRows) {
      final profile = profilesById[row['user_id']];
      if (profile == null ||
          profile['role'] is! String ||
          (profile['role'] as String).toLowerCase() !=
              AppUserRole.student.name) {
        skippedInvalidProfiles++;
        continue;
      }
      waiting.add(toSummary(row));
    }
    for (final row in assignedRows) {
      final profile = profilesById[row['user_id']];
      if (profile == null ||
          profile['role'] is! String ||
          (profile['role'] as String).toLowerCase() !=
              AppUserRole.student.name) {
        skippedInvalidProfiles++;
        continue;
      }
      assigned.add(toSummary(row));
    }
    waiting.sort((a, b) => a.profile.fullName.compareTo(b.profile.fullName));
    assigned.sort((a, b) => a.profile.fullName.compareTo(b.profile.fullName));

    return AdminStudentAssignments(
      waiting: waiting,
      assigned: assigned,
      skippedInvalidProfiles: skippedInvalidProfiles,
    );
  }

  Future<void> acceptStudent({
    required String studentId,
    required String adminId,
  }) async {
    final claimedRows = await _client
        .from('student_profiles')
        .update({'primary_admin_id': adminId})
        .eq('user_id', studentId)
        .isFilter('primary_admin_id', null)
        .select('user_id');
    if ((claimedRows as List).isNotEmpty) return;

    final current = await _client
        .from('student_profiles')
        .select('primary_admin_id')
        .eq('user_id', studentId)
        .maybeSingle();
    if (current?['primary_admin_id'] == adminId) return;
    if (current == null) {
      throw StateError('This student is no longer available.');
    }
    throw StateError(
      'Another administrator has already accepted this student.',
    );
  }

  Future<void> dropStudent({
    required String studentId,
    required String adminId,
  }) async {
    final releasedRows = await _client
        .from('student_profiles')
        .update({'primary_admin_id': null})
        .eq('user_id', studentId)
        .eq('primary_admin_id', adminId)
        .select('user_id');
    if ((releasedRows as List).isNotEmpty) return;

    final current = await _client
        .from('student_profiles')
        .select('primary_admin_id')
        .eq('user_id', studentId)
        .maybeSingle();
    if (current == null) {
      throw StateError('This student profile could not be found.');
    }
    if (current['primary_admin_id'] == null) return;
    throw StateError('This student is no longer assigned to your account.');
  }

  Future<void> reviewProfileChangeRequest({
    required ProfileChangeRequestItem request,
    required String adminId,
    required bool approve,
  }) async {
    final newStatus = approve ? 'approved' : 'rejected';

    await _client
        .from('profile_change_requests')
        .update({
          'status': newStatus,
          'reviewed_by': adminId,
          'reviewed_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', request.id);

    if (approve) {
      if (request.requestedFullName != null &&
          request.requestedFullName!.isNotEmpty) {
        await _client
            .from('profiles')
            .update({
              'full_name': request.requestedFullName,
              if (request.requestedPhone != null)
                'phone': request.requestedPhone,
            })
            .eq('id', request.teacherId);
      }

      await _client.from('teacher_profiles').upsert({
        'user_id': request.teacherId,
        if (request.requestedQualifications != null)
          'qualifications': request.requestedQualifications,
        'subjects': request.requestedSubjects,
        'curricula': request.requestedCurricula,
      });
    }

    await _client.from('notifications').insert({
      'user_id': request.teacherId,
      'category': 'profile_approval',
      'title': approve ? 'Profile Update Approved' : 'Profile Update Rejected',
      'body': approve
          ? 'Your requested profile changes are now live on your official teacher profile.'
          : 'Your requested profile changes were rejected by administration.',
    });

    await _client.from('audit_logs').insert({
      'actor_id': adminId,
      'action': 'profile_change_$newStatus',
      'target_table': 'profile_change_requests',
      'target_id': request.id,
      'details': {'teacher_id': request.teacherId},
    });
  }
}

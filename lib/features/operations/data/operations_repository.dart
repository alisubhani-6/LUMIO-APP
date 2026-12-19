import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../authentication/data/auth_repository.dart';
import '../../../shared/models/user_profile.dart';

class AllocationItem {
  final String id;
  final String teacherId;
  final String teacherName;
  final String studentId;
  final String studentName;
  final String subject;
  final bool isActive;
  final DateTime createdAt;

  const AllocationItem({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    required this.studentId,
    required this.studentName,
    required this.subject,
    required this.isActive,
    required this.createdAt,
  });
}

enum ClassSchedulingMode { inSchedule, adHoc }

class AvailabilitySlot {
  final String id;
  final String teacherId;
  final int dayOfWeek; // 1 = Monday .. 7 = Sunday
  final String startTime;
  final String endTime;
  final bool isAvailable;

  const AvailabilitySlot({
    required this.id,
    required this.teacherId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.isAvailable,
  });

  String get dayLabel {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return days[(dayOfWeek - 1).clamp(0, 6)];
  }

  bool contains(DateTime start, double durationHours) {
    if (!isAvailable ||
        start.weekday != dayOfWeek ||
        !durationHours.isFinite ||
        durationHours <= 0) {
      return false;
    }
    final startMinute = start.hour * 60 + start.minute;
    final endMinute = startMinute + (durationHours * 60).round();
    return startMinute >= _minutesFromTime(startTime) &&
        endMinute <= _minutesFromTime(endTime);
  }

  int _minutesFromTime(String value) {
    final parts = value.split(':');
    if (parts.length < 2 || parts.length > 3) {
      throw FormatException('Invalid availability time: $value');
    }
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    final second = parts.length == 3 ? int.tryParse(parts[2]) : 0;
    if (hour == null ||
        minute == null ||
        second == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        second < 0 ||
        second > 59) {
      throw FormatException('Invalid availability time: $value');
    }
    return hour * 60 + minute;
  }
}

class HourBankTransactionItem {
  final String id;
  final String studentId;
  final String studentName;
  final double amountHours;
  final String transactionType;
  final String? note;
  final DateTime createdAt;

  const HourBankTransactionItem({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.amountHours,
    required this.transactionType,
    this.note,
    required this.createdAt,
  });
}

class ManagedClassSession {
  final String id;
  final String teacherId;
  final String teacherName;
  final String studentId;
  final String studentName;
  final String subject;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final double durationHours;
  final String status;
  final String? zoomLink;
  final String? cancelReason;
  final DateTime? rescheduledFrom;

  const ManagedClassSession({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    required this.studentId,
    required this.studentName,
    required this.subject,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.durationHours,
    required this.status,
    this.zoomLink,
    this.cancelReason,
    this.rescheduledFrom,
  });
}

final operationsRepositoryProvider = Provider<OperationsRepository>((ref) {
  return OperationsRepository(ref.watch(supabaseClientProvider));
});

final allocationsProvider = FutureProvider.family<List<AllocationItem>, String>(
  (ref, adminId) {
    return ref
        .watch(operationsRepositoryProvider)
        .fetchAllocations(adminId: adminId);
  },
);

final teacherAvailabilityProvider =
    FutureProvider.family<List<AvailabilitySlot>, String>((ref, teacherId) {
      return ref
          .watch(operationsRepositoryProvider)
          .fetchTeacherAvailability(teacherId);
    });

final hourBankLedgerProvider =
    FutureProvider.family<
      List<HourBankTransactionItem>,
      ({String? studentId, String? adminId})
    >((ref, filter) {
      return ref
          .watch(operationsRepositoryProvider)
          .fetchHourBankLedger(
            studentId: filter.studentId,
            adminId: filter.adminId,
          );
    });

final managedClassesProvider =
    FutureProvider.family<
      List<ManagedClassSession>,
      ({
        String? teacherId,
        String? studentId,
        String? parentId,
        String? adminId,
      })
    >((ref, filter) {
      return ref
          .watch(operationsRepositoryProvider)
          .fetchClasses(
            teacherId: filter.teacherId,
            studentId: filter.studentId,
            parentId: filter.parentId,
            adminId: filter.adminId,
          );
    });

class OperationsRepository {
  final SupabaseClient _client;
  OperationsRepository(this._client);

  Future<Map<String, String>> _fetchNameMap(Set<String> userIds) async {
    if (userIds.isEmpty) return {};
    final rows = await _client
        .from('profiles')
        .select('id, full_name')
        .inFilter('id', userIds.toList());
    return {
      for (final r in (rows as List))
        r['id'] as String: (r['full_name'] as String?) ?? 'Unknown',
    };
  }

  // -------------------- ALLOCATIONS --------------------

  Future<List<AllocationItem>> fetchAllocations({
    String? teacherId,
    String? studentId,
    String? adminId,
  }) async {
    var query = _client
        .from('teacher_student_allocations')
        .select()
        .eq('is_active', true);

    if (teacherId != null) {
      query = query.eq('teacher_id', teacherId);
    }
    if (studentId != null) {
      query = query.eq('student_id', studentId);
    }
    if (adminId != null) {
      final students = await _client
          .from('student_profiles')
          .select('user_id')
          .eq('primary_admin_id', adminId);
      final studentIds = (students as List)
          .map((row) => row['user_id'] as String)
          .toList();
      if (studentIds.isEmpty) return [];
      query = query.inFilter('student_id', studentIds);
    }
    final rows = await query.order('created_at', ascending: false);
    final list = List<Map<String, dynamic>>.from(rows as List);

    final ids = <String>{};
    for (final r in list) {
      ids.add(r['teacher_id'] as String);
      ids.add(r['student_id'] as String);
    }
    final names = await _fetchNameMap(ids);

    return list.map((r) {
      final tid = r['teacher_id'] as String;
      final sid = r['student_id'] as String;
      return AllocationItem(
        id: r['id'] as String,
        teacherId: tid,
        teacherName: names[tid] ?? 'Teacher',
        studentId: sid,
        studentName: names[sid] ?? 'Student',
        subject: (r['subject'] as String?) ?? 'General',
        isActive: (r['is_active'] as bool?) ?? true,
        createdAt: DateTime.parse(
          (r['created_at'] as String?) ?? DateTime.now().toIso8601String(),
        ).toLocal(),
      );
    }).toList();
  }

  Future<void> createAllocation({
    required String teacherId,
    required String studentId,
    required String subject,
    required String adminId,
    required bool consentConfirmed,
  }) async {
    if (!consentConfirmed) {
      throw ArgumentError.value(
        consentConfirmed,
        'consentConfirmed',
        'Required allocation consent must be confirmed.',
      );
    }
    final normalizedSubject = subject.trim();
    if (normalizedSubject.isEmpty) {
      throw ArgumentError.value(subject, 'subject', 'Subject is required.');
    }

    final studentDetails = await _client
        .from('student_profiles')
        .select('primary_admin_id')
        .eq('user_id', studentId)
        .maybeSingle();
    if (studentDetails == null) {
      throw StateError('The selected student profile could not be found.');
    }
    if (studentDetails['primary_admin_id'] != adminId) {
      throw StateError(
        'Accept this student into your admin roster before allocating a teacher.',
      );
    }

    final existing = await _client
        .from('teacher_student_allocations')
        .select('id, subject, is_active')
        .eq('teacher_id', teacherId)
        .eq('student_id', studentId)
        .maybeSingle();

    if (existing != null) {
      final existingSubject = existing['subject'] as String?;
      if (existing['is_active'] == true) {
        throw StateError('This teacher is already allocated to this student.');
      }
      if (existingSubject != normalizedSubject) {
        throw StateError(
          'This inactive allocation has a different subject. Preserve its history before changing the assignment.',
        );
      }
      await _client
          .from('teacher_student_allocations')
          .update({
            'is_active': true,
            'consent_confirmed': true,
            'allocated_by_admin_id': adminId,
            'assigned_by': adminId,
          })
          .eq('id', existing['id'] as String);
    } else {
      await _client.from('teacher_student_allocations').insert({
        'teacher_id': teacherId,
        'student_id': studentId,
        'subject': normalizedSubject,
        'is_active': true,
        'consent_confirmed': true,
        'allocated_by_admin_id': adminId,
        'assigned_by': adminId,
      });
    }

    await _client.from('notifications').insert([
      {
        'user_id': teacherId,
        'category': 'allocation',
        'title': 'New Student Allocated',
        'body': 'You have been assigned a new student for ${subject.trim()}.',
      },
      {
        'user_id': studentId,
        'category': 'allocation',
        'title': 'Teacher Assigned',
        'body': 'A teacher has been assigned to you for ${subject.trim()}.',
      },
    ]);
  }

  Future<void> deactivateAllocation(String allocationId) async {
    await _client
        .from('teacher_student_allocations')
        .update({'is_active': false})
        .eq('id', allocationId);
  }

  // -------------------- TEACHER AVAILABILITY --------------------

  Future<List<AvailabilitySlot>> fetchTeacherAvailability(
    String teacherId,
  ) async {
    final rows = await _client
        .from('teacher_availability')
        .select()
        .eq('teacher_id', teacherId)
        .order('day_of_week', ascending: true)
        .order('start_time', ascending: true);

    return (rows as List).map((r) {
      return AvailabilitySlot(
        id: r['id'] as String,
        teacherId: r['teacher_id'] as String,
        dayOfWeek: r['day_of_week'] as int,
        startTime: r['start_time'] as String,
        endTime: r['end_time'] as String,
        isAvailable: (r['is_available'] as bool?) ?? true,
      );
    }).toList();
  }

  Future<void> addAvailabilitySlot({
    required String teacherId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
  }) async {
    if (startTime.compareTo(endTime) >= 0) {
      throw Exception('End time must be after start time.');
    }
    await _client.from('teacher_availability').insert({
      'teacher_id': teacherId,
      'day_of_week': dayOfWeek,
      'start_time': startTime,
      'end_time': endTime,
      'is_available': true,
    });
  }

  Future<void> deleteAvailabilitySlot(String slotId) async {
    await _client.from('teacher_availability').delete().eq('id', slotId);
  }

  // -------------------- HOUR-BANK LEDGER --------------------

  Future<List<HourBankTransactionItem>> fetchHourBankLedger({
    String? studentId,
    String? adminId,
  }) async {
    var query = _client.from('hour_bank_transactions').select();
    if (studentId != null) {
      query = query.eq('student_id', studentId);
    } else if (adminId != null) {
      final students = await _client
          .from('student_profiles')
          .select('user_id')
          .eq('primary_admin_id', adminId);
      final studentIds = (students as List)
          .map((row) => row['user_id'] as String)
          .toList();
      if (studentIds.isEmpty) return [];
      query = query.inFilter('student_id', studentIds);
    }
    final rows = await query.order('created_at', ascending: false).limit(100);
    final list = List<Map<String, dynamic>>.from(rows as List);

    final ids = list.map((r) => r['student_id'] as String).toSet();
    final names = await _fetchNameMap(ids);

    return list.map((r) {
      final sid = r['student_id'] as String;
      return HourBankTransactionItem(
        id: r['id'] as String,
        studentId: sid,
        studentName: names[sid] ?? 'Student',
        amountHours: ((r['amount_hours'] as num?) ?? 0).toDouble(),
        transactionType: r['transaction_type'] as String,
        note: r['note'] as String?,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  Future<void> topUpStudentHours({
    required String studentId,
    required double hours,
    required String note,
    required String adminId,
  }) async {
    await _client.rpc(
      'admin_top_up_hour_bank',
      params: {
        'p_student_id': studentId,
        'p_hours': hours,
        'p_note': note,
        'p_admin_id': adminId,
      },
    );
  }

  // -------------------- CLASS SCHEDULING --------------------

  Future<List<ManagedClassSession>> fetchClasses({
    String? teacherId,
    String? studentId,
    String? parentId,
    String? adminId,
  }) async {
    var query = _client.from('class_sessions').select();
    if (teacherId != null) {
      query = query.eq('teacher_id', teacherId);
    }
    if (studentId != null) {
      query = query.eq('student_id', studentId);
    } else if (parentId != null) {
      final links = await _client
          .from('parent_student_links')
          .select('student_id')
          .eq('parent_id', parentId);
      final studentIds = (links as List)
          .map((row) => row['student_id'] as String)
          .toList();
      if (studentIds.isEmpty) return [];
      query = query.inFilter('student_id', studentIds);
    } else if (adminId != null) {
      final profiles = await _client
          .from('student_profiles')
          .select('user_id')
          .eq('primary_admin_id', adminId);
      final studentIds = (profiles as List)
          .map((row) => row['user_id'] as String)
          .toList();
      if (studentIds.isEmpty) return [];
      query = query.inFilter('student_id', studentIds);
    }

    final rows = await query.order('scheduled_start', ascending: false);
    final list = List<Map<String, dynamic>>.from(rows as List);

    final ids = <String>{};
    for (final r in list) {
      ids.add(r['teacher_id'] as String);
      ids.add(r['student_id'] as String);
    }
    final names = await _fetchNameMap(ids);

    return list.map((r) {
      final tid = r['teacher_id'] as String;
      final sid = r['student_id'] as String;
      return ManagedClassSession(
        id: r['id'] as String,
        teacherId: tid,
        teacherName: names[tid] ?? 'Teacher',
        studentId: sid,
        studentName: names[sid] ?? 'Student',
        subject: r['subject'] as String,
        scheduledStart: DateTime.parse(
          r['scheduled_start'] as String,
        ).toLocal(),
        scheduledEnd: DateTime.parse(r['scheduled_end'] as String).toLocal(),
        durationHours: ((r['duration_hours'] as num?) ?? 1).toDouble(),
        status: r['status'] as String,
        zoomLink: r['zoom_link'] as String?,
        cancelReason: r['cancel_reason'] as String?,
        rescheduledFrom: r['rescheduled_from'] != null
            ? DateTime.parse(r['rescheduled_from'] as String).toLocal()
            : null,
      );
    }).toList();
  }

  Future<void> scheduleClass({
    required String teacherId,
    required String studentId,
    required String subject,
    required String actorId,
    required AppUserRole actorRole,
    required ClassSchedulingMode schedulingMode,
    required DateTime startLocal,
    required double durationHours,
    required String zoomLink,
    required bool studentConsentConfirmed,
  }) async {
    if (!studentConsentConfirmed) {
      throw ArgumentError.value(
        studentConsentConfirmed,
        'studentConsentConfirmed',
        'Confirm that the student has consented before scheduling.',
      );
    }
    if (schedulingMode == ClassSchedulingMode.adHoc &&
        (actorRole != AppUserRole.teacher || actorId != teacherId)) {
      throw StateError(
        'Only the assigned teacher can schedule an ad-hoc class.',
      );
    }
    await _validateSchedule(
      teacherId: teacherId,
      studentId: studentId,
      subject: subject,
      startLocal: startLocal,
      durationHours: durationHours,
      enforceAvailability: schedulingMode == ClassSchedulingMode.inSchedule,
    );

    final endLocal = startLocal.add(
      Duration(minutes: (durationHours * 60).round()),
    );

    await _client.from('class_sessions').insert({
      'teacher_id': teacherId,
      'student_id': studentId,
      'subject': subject.trim(),
      'scheduled_start': startLocal.toUtc().toIso8601String(),
      'scheduled_end': endLocal.toUtc().toIso8601String(),
      'duration_hours': durationHours,
      'status': 'scheduled',
      'student_consent_confirmed': true,
      'zoom_link': zoomLink.trim(),
    });

    await _client.from('notifications').insert([
      {
        'user_id': studentId,
        'category': 'class_scheduled',
        'title': 'New Class Scheduled',
        'body': '${subject.trim()} class scheduled (${durationHours}h).',
      },
      {
        'user_id': teacherId,
        'category': 'class_scheduled',
        'title': 'New Class Scheduled',
        'body': '${subject.trim()} class scheduled (${durationHours}h).',
      },
    ]);
  }

  Future<void> rescheduleClass({
    required ManagedClassSession session,
    required DateTime newStartLocal,
    required double newDurationHours,
    required String zoomLink,
    required bool studentConsentConfirmed,
  }) async {
    if (!studentConsentConfirmed) {
      throw ArgumentError.value(
        studentConsentConfirmed,
        'studentConsentConfirmed',
        'Confirm that the student has consented before rescheduling.',
      );
    }
    await _validateSchedule(
      teacherId: session.teacherId,
      studentId: session.studentId,
      subject: session.subject,
      startLocal: newStartLocal,
      durationHours: newDurationHours,
      excludeSessionId: session.id,
    );

    final newEndLocal = newStartLocal.add(
      Duration(minutes: (newDurationHours * 60).round()),
    );

    await _client
        .from('class_sessions')
        .update({
          'rescheduled_from': session.scheduledStart.toUtc().toIso8601String(),
          'scheduled_start': newStartLocal.toUtc().toIso8601String(),
          'scheduled_end': newEndLocal.toUtc().toIso8601String(),
          'duration_hours': newDurationHours,
          'zoom_link': zoomLink.trim(),
          'status': 'scheduled',
          'student_consent_confirmed': true,
        })
        .eq('id', session.id);

    await _client.from('notifications').insert([
      {
        'user_id': session.studentId,
        'category': 'class_rescheduled',
        'title': 'Class Rescheduled',
        'body': 'Your ${session.subject} class has been moved to a new time.',
      },
      {
        'user_id': session.teacherId,
        'category': 'class_rescheduled',
        'title': 'Class Rescheduled',
        'body':
            '${session.subject} with ${session.studentName} was rescheduled.',
      },
    ]);
  }

  Future<void> cancelClass({
    required ManagedClassSession session,
    required String reason,
  }) async {
    await _client
        .from('class_sessions')
        .update({'status': 'cancelled', 'cancel_reason': reason.trim()})
        .eq('id', session.id);

    await _client.from('notifications').insert([
      {
        'user_id': session.studentId,
        'category': 'class_cancelled',
        'title': 'Class Cancelled',
        'body':
            'Your ${session.subject} class was cancelled. Reason: ${reason.trim()}',
      },
      {
        'user_id': session.teacherId,
        'category': 'class_cancelled',
        'title': 'Class Cancelled',
        'body': '${session.subject} with ${session.studentName} was cancelled.',
      },
    ]);
  }

  Future<void> completeClass({
    required String sessionId,
    required String actorId,
  }) async {
    await _client.rpc(
      'complete_class_and_deduct_hours',
      params: {'p_session_id': sessionId, 'p_actor_id': actorId},
    );
  }

  Future<void> _validateSchedule({
    required String teacherId,
    required String studentId,
    required String subject,
    required DateTime startLocal,
    required double durationHours,
    bool enforceAvailability = true,
    String? excludeSessionId,
  }) async {
    if (!durationHours.isFinite || durationHours <= 0) {
      throw ArgumentError.value(
        durationHours,
        'durationHours',
        'Class duration must be greater than zero.',
      );
    }
    if (!startLocal.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        startLocal,
        'startLocal',
        'A class must be scheduled in the future.',
      );
    }

    final allocation = await _client
        .from('teacher_student_allocations')
        .select('id')
        .eq('teacher_id', teacherId)
        .eq('student_id', studentId)
        .eq('subject', subject.trim())
        .eq('is_active', true)
        .maybeSingle();
    if (allocation == null) {
      throw StateError(
        'An active teacher–student allocation is required to schedule this class.',
      );
    }

    if (enforceAvailability) {
      final availabilityRows = await _client
          .from('teacher_availability')
          .select('day_of_week, start_time, end_time, is_available')
          .eq('teacher_id', teacherId)
          .eq('day_of_week', startLocal.weekday)
          .eq('is_available', true);
      final slots = (availabilityRows as List).map((row) {
        return AvailabilitySlot(
          id: '',
          teacherId: teacherId,
          dayOfWeek: row['day_of_week'] as int,
          startTime: row['start_time'] as String,
          endTime: row['end_time'] as String,
          isAvailable: row['is_available'] as bool,
        );
      });
      if (!slots.any((slot) => slot.contains(startLocal, durationHours))) {
        throw StateError(
          'The class must fit within the teacher’s available hours.',
        );
      }
    }

    final endLocal = startLocal.add(
      Duration(minutes: (durationHours * 60).round()),
    );
    final startIso = startLocal.toUtc().toIso8601String();
    final endIso = endLocal.toUtc().toIso8601String();
    var teacherConflicts = _client
        .from('class_sessions')
        .select('id')
        .eq('teacher_id', teacherId)
        .eq('status', 'scheduled')
        .lt('scheduled_start', endIso)
        .gt('scheduled_end', startIso);
    var studentConflicts = _client
        .from('class_sessions')
        .select('id')
        .eq('student_id', studentId)
        .eq('status', 'scheduled')
        .lt('scheduled_start', endIso)
        .gt('scheduled_end', startIso);
    if (excludeSessionId != null) {
      teacherConflicts = teacherConflicts.neq('id', excludeSessionId);
      studentConflicts = studentConflicts.neq('id', excludeSessionId);
    }
    final conflicts = await Future.wait([teacherConflicts, studentConflicts]);
    if ((conflicts[0] as List).isNotEmpty) {
      throw StateError('The teacher already has a class at that time.');
    }
    if ((conflicts[1] as List).isNotEmpty) {
      throw StateError('The student already has a class at that time.');
    }

    final studentProfile = await _client
        .from('student_profiles')
        .select('hour_bank_balance')
        .eq('user_id', studentId)
        .maybeSingle();
    final balance = ((studentProfile?['hour_bank_balance'] as num?) ?? 0)
        .toDouble();
    var reservedQuery = _client
        .from('class_sessions')
        .select('duration_hours')
        .eq('student_id', studentId)
        .eq('status', 'scheduled')
        .gte('scheduled_end', DateTime.now().toUtc().toIso8601String());
    if (excludeSessionId != null) {
      reservedQuery = reservedQuery.neq('id', excludeSessionId);
    }
    final reservations = await reservedQuery;
    final reservedHours = (reservations as List).fold<double>(
      0,
      (total, row) => total + ((row['duration_hours'] as num?) ?? 0).toDouble(),
    );
    final availableHours = balance - reservedHours;
    if (availableHours < durationHours) {
      throw StateError(
        'Insufficient unreserved hours (${availableHours.toStringAsFixed(1)}h available; ${durationHours.toStringAsFixed(1)}h needed).',
      );
    }
  }
}

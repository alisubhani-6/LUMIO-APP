import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../authentication/data/auth_repository.dart';

const chatAttachmentsBucket = 'chat-attachments';
const _chatAttachmentMarker = 'lumio_chat_attachment_v1';

class ChatContact {
  final String id;
  final String fullName;
  final String role;

  const ChatContact({
    required this.id,
    required this.fullName,
    required this.role,
  });
}

class ChatMessageItem {
  final String id;
  final String conversationKey;
  final String senderId;
  final String receiverId;
  final String body;
  final bool isRead;
  final DateTime createdAt;
  final String? attachmentType;
  final String? attachmentPath;
  final String? attachmentName;
  final String? attachmentMimeType;
  final String? attachmentCaption;

  const ChatMessageItem({
    required this.id,
    required this.conversationKey,
    required this.senderId,
    required this.receiverId,
    required this.body,
    required this.isRead,
    required this.createdAt,
    this.attachmentType,
    this.attachmentPath,
    this.attachmentName,
    this.attachmentMimeType,
    this.attachmentCaption,
  });

  factory ChatMessageItem.fromMap(Map<String, dynamic> map) {
    final body = map['body'] as String;
    Map<String, dynamic>? attachment;
    if (body.startsWith('{"marker":"$_chatAttachmentMarker"')) {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> &&
          decoded['marker'] == _chatAttachmentMarker) {
        attachment = decoded;
      }
    }

    return ChatMessageItem(
      id: map['id'] as String,
      conversationKey: map['conversation_key'] as String,
      senderId: map['sender_id'] as String,
      receiverId: map['receiver_id'] as String,
      body: body,
      isRead: (map['is_read'] as bool?) ?? false,
      createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
      attachmentType: attachment?['type'] as String?,
      attachmentPath: attachment?['path'] as String?,
      attachmentName: attachment?['name'] as String?,
      attachmentMimeType: attachment?['mime_type'] as String?,
      attachmentCaption: attachment?['caption'] as String?,
    );
  }

  bool get isAttachment => attachmentPath != null;

  String get searchableText => isAttachment
      ? [
          attachmentCaption ?? '',
          attachmentName ?? '',
          attachmentType ?? '',
        ].join(' ')
      : body;
}

class AppNotificationItem {
  final String id;
  final String userId;
  final String category;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  const AppNotificationItem({
    required this.id,
    required this.userId,
    required this.category,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotificationItem.fromMap(Map<String, dynamic> map) {
    return AppNotificationItem(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      category: (map['category'] as String?) ?? 'general',
      title: (map['title'] as String?) ?? 'Notification',
      body: (map['body'] as String?) ?? '',
      isRead: (map['is_read'] as bool?) ?? false,
      createdAt: DateTime.parse(
        (map['created_at'] as String?) ?? DateTime.now().toIso8601String(),
      ).toLocal(),
    );
  }
}

class PlatformRuleItem {
  final String id;
  final String title;
  final String category;
  final String body;
  final DateTime createdAt;

  const PlatformRuleItem({
    required this.id,
    required this.title,
    required this.category,
    required this.body,
    required this.createdAt,
  });
}

class SupportTicketItem {
  final String id;
  final String userId;
  final String userName;
  final String category;
  final String subject;
  final String description;
  final String status;
  final String? adminResponse;
  final DateTime createdAt;

  const SupportTicketItem({
    required this.id,
    required this.userId,
    required this.userName,
    required this.category,
    required this.subject,
    required this.description,
    required this.status,
    this.adminResponse,
    required this.createdAt,
  });
}

class ClassReviewItem {
  final String id;
  final String classSessionId;
  final String subject;
  final String teacherId;
  final String teacherName;
  final String studentId;
  final String studentName;
  final int rating;
  final String? comment;
  final DateTime createdAt;

  const ClassReviewItem({
    required this.id,
    required this.classSessionId,
    required this.subject,
    required this.teacherId,
    required this.teacherName,
    required this.studentId,
    required this.studentName,
    required this.rating,
    this.comment,
    required this.createdAt,
  });
}

class ReviewableSessionItem {
  final String sessionId;
  final String teacherId;
  final String teacherName;
  final String studentId;
  final String subject;
  final DateTime completedDate;

  const ReviewableSessionItem({
    required this.sessionId,
    required this.teacherId,
    required this.teacherName,
    required this.studentId,
    required this.subject,
    required this.completedDate,
  });
}

final engagementRepositoryProvider = Provider<EngagementRepository>((ref) {
  return EngagementRepository(ref.watch(supabaseClientProvider));
});

final chatContactsProvider =
    FutureProvider.family<List<ChatContact>, ({String userId, String role})>((
      ref,
      params,
    ) {
      return ref
          .watch(engagementRepositoryProvider)
          .fetchContacts(userId: params.userId, role: params.role);
    });

final conversationStreamProvider =
    StreamProvider.family<List<ChatMessageItem>, String>((ref, convKey) {
      return ref.watch(engagementRepositoryProvider).watchConversation(convKey);
    });

final chatAttachmentUrlProvider = FutureProvider.autoDispose
    .family<String, String>((ref, path) {
      return ref.watch(engagementRepositoryProvider).createAttachmentUrl(path);
    });

final notificationsStreamProvider =
    StreamProvider.family<List<AppNotificationItem>, String>((ref, userId) {
      return ref.watch(engagementRepositoryProvider).watchNotifications(userId);
    });

final unreadNotificationsCountProvider = Provider.family<int, String>((
  ref,
  userId,
) {
  final notifications = ref.watch(notificationsStreamProvider(userId));
  return notifications.valueOrNull
          ?.where((notification) => !notification.isRead)
          .length ??
      0;
});

final platformRulesProvider = FutureProvider<List<PlatformRuleItem>>((ref) {
  return ref.watch(engagementRepositoryProvider).fetchRules();
});

final supportTicketsProvider =
    FutureProvider.family<
      List<SupportTicketItem>,
      ({String? userId, bool isAdmin})
    >((ref, filter) {
      return ref
          .watch(engagementRepositoryProvider)
          .fetchTickets(userId: filter.isAdmin ? null : filter.userId);
    });

final classReviewsProvider =
    FutureProvider.family<
      List<ClassReviewItem>,
      ({String? teacherId, String? studentId})
    >((ref, filter) {
      return ref
          .watch(engagementRepositoryProvider)
          .fetchReviews(
            teacherId: filter.teacherId,
            studentId: filter.studentId,
          );
    });

final reviewableSessionsProvider =
    FutureProvider.family<List<ReviewableSessionItem>, String>((
      ref,
      studentId,
    ) {
      return ref
          .watch(engagementRepositoryProvider)
          .fetchReviewableSessions(studentId);
    });

class EngagementRepository {
  final SupabaseClient _client;
  EngagementRepository(this._client);

  static String buildConversationKey(String userA, String userB) {
    final pair = [userA, userB]..sort();
    return '${pair[0]}_${pair[1]}';
  }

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

  // -------------------- MESSAGING --------------------

  Future<List<ChatContact>> fetchContacts({
    required String userId,
    required String role,
  }) async {
    if (role == 'admin') {
      final rows = await _client
          .from('profiles')
          .select('id, full_name, role')
          .neq('id', userId)
          .order('full_name', ascending: true);
      return (rows as List)
          .map(
            (r) => ChatContact(
              id: r['id'] as String,
              fullName: (r['full_name'] as String?) ?? 'User',
              role: (r['role'] as String?) ?? 'user',
            ),
          )
          .toList();
    }

    final contactIds = <String>{};

    // Include admins so any user can message support/admin
    final admins = await _client
        .from('profiles')
        .select('id')
        .eq('role', 'admin')
        .neq('id', userId);
    for (final a in (admins as List)) {
      contactIds.add(a['id'] as String);
    }

    // Include allocated counterparts
    if (role == 'teacher') {
      final allocs = await _client
          .from('teacher_student_allocations')
          .select('student_id')
          .eq('teacher_id', userId)
          .eq('is_active', true);
      for (final a in (allocs as List)) {
        contactIds.add(a['student_id'] as String);
      }
    } else {
      final allocs = await _client
          .from('teacher_student_allocations')
          .select('teacher_id')
          .eq('student_id', userId)
          .eq('is_active', true);
      for (final a in (allocs as List)) {
        contactIds.add(a['teacher_id'] as String);
      }
    }

    if (contactIds.isEmpty) return [];

    final rows = await _client
        .from('profiles')
        .select('id, full_name, role')
        .inFilter('id', contactIds.toList())
        .order('full_name', ascending: true);

    return (rows as List)
        .map(
          (r) => ChatContact(
            id: r['id'] as String,
            fullName: (r['full_name'] as String?) ?? 'User',
            role: (r['role'] as String?) ?? 'user',
          ),
        )
        .toList();
  }

  Stream<List<ChatMessageItem>> watchConversation(String conversationKey) {
    return _client
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_key', conversationKey)
        .order('created_at', ascending: true)
        .map((rows) => rows.map(ChatMessageItem.fromMap).toList());
  }

  Future<void> sendMessage({
    required String senderId,
    required String senderName,
    required String receiverId,
    required String body,
  }) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return;

    await _insertMessage(
      senderId: senderId,
      senderName: senderName,
      receiverId: receiverId,
      body: trimmed,
      notificationPreview: trimmed,
    );
  }

  Future<void> sendAttachment({
    required String senderId,
    required String senderName,
    required String receiverId,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String type,
    String caption = '',
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'The selected file is empty.');
    }
    if (!const {'image', 'video', 'audio', 'document'}.contains(type)) {
      throw ArgumentError.value(type, 'type', 'Unsupported attachment type.');
    }

    final conversationKey = buildConversationKey(senderId, receiverId);
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$conversationKey/$senderId/${const Uuid().v4()}_$safeName';
    await _client.storage
        .from(chatAttachmentsBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: mimeType),
        );

    final trimmedCaption = caption.trim();
    final body = jsonEncode({
      'marker': _chatAttachmentMarker,
      'type': type,
      'path': path,
      'name': fileName,
      'mime_type': mimeType,
      'size': bytes.length,
      'caption': trimmedCaption,
    });
    final label = switch (type) {
      'image' => 'Photo',
      'video' => 'Video',
      'audio' => 'Voice message',
      _ => 'File',
    };
    await _insertMessage(
      senderId: senderId,
      senderName: senderName,
      receiverId: receiverId,
      body: body,
      notificationPreview: trimmedCaption.isNotEmpty
          ? '$label: $trimmedCaption'
          : '$label: $fileName',
    );
  }

  Future<String> createAttachmentUrl(String path) {
    return _client.storage
        .from(chatAttachmentsBucket)
        .createSignedUrl(path, 604800);
  }

  Future<void> _insertMessage({
    required String senderId,
    required String senderName,
    required String receiverId,
    required String body,
    required String notificationPreview,
  }) async {
    final conversationKey = buildConversationKey(senderId, receiverId);
    await _client.from('chat_messages').insert({
      'conversation_key': conversationKey,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'body': body,
    });

    await _client.from('notifications').insert({
      'user_id': receiverId,
      'category': 'message',
      'title': 'New Message from $senderName',
      'body': notificationPreview.length > 80
          ? '${notificationPreview.substring(0, 80)}...'
          : notificationPreview,
    });
  }

  // -------------------- NOTIFICATIONS --------------------

  Stream<List<AppNotificationItem>> watchNotifications(String userId) {
    return _client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .map((rows) => rows.map(AppNotificationItem.fromMap).toList());
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  Future<void> markAllNotificationsRead(String userId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<void> markConversationRead({
    required String conversationKey,
    required String userId,
  }) async {
    await _client
        .from('chat_messages')
        .update({'is_read': true})
        .eq('conversation_key', conversationKey)
        .eq('receiver_id', userId)
        .eq('is_read', false);
  }

  // -------------------- RULES & SUPPORT TICKETS --------------------

  Future<List<PlatformRuleItem>> fetchRules() async {
    final rows = await _client
        .from('platform_rules')
        .select()
        .order('created_at', ascending: true);

    return (rows as List).map((r) {
      return PlatformRuleItem(
        id: r['id'] as String,
        title: r['title'] as String,
        category: (r['category'] as String?) ?? 'General',
        body: r['body'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  Future<void> addRule({
    required String title,
    required String category,
    required String body,
    required String adminId,
  }) async {
    await _client.from('platform_rules').insert({
      'title': title.trim(),
      'category': category.trim(),
      'body': body.trim(),
      'created_by': adminId,
    });
  }

  Future<void> deleteRule(String ruleId) async {
    await _client.from('platform_rules').delete().eq('id', ruleId);
  }

  Future<List<SupportTicketItem>> fetchTickets({String? userId}) async {
    var query = _client.from('support_tickets').select();
    if (userId != null) {
      query = query.eq('user_id', userId);
    }
    final rows = await query.order('created_at', ascending: false);
    final list = List<Map<String, dynamic>>.from(rows as List);

    final ids = list.map((r) => r['user_id'] as String).toSet();
    final names = await _fetchNameMap(ids);

    return list.map((r) {
      final uid = r['user_id'] as String;
      return SupportTicketItem(
        id: r['id'] as String,
        userId: uid,
        userName: names[uid] ?? 'User',
        category: (r['category'] as String?) ?? 'General',
        subject: r['subject'] as String,
        description: r['description'] as String,
        status: r['status'] as String,
        adminResponse: r['admin_response'] as String?,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  Future<void> createTicket({
    required String userId,
    required String category,
    required String subject,
    required String description,
  }) async {
    await _client.from('support_tickets').insert({
      'user_id': userId,
      'category': category.trim(),
      'subject': subject.trim(),
      'description': description.trim(),
      'status': 'open',
    });

    // Notify all admins
    final admins = await _client
        .from('profiles')
        .select('id')
        .eq('role', 'admin');
    final adminNotifs = (admins as List)
        .map(
          (a) => {
            'user_id': a['id'] as String,
            'category': 'support',
            'title': 'New Support Ticket',
            'body': '${subject.trim()} ($category)',
          },
        )
        .toList();
    if (adminNotifs.isNotEmpty) {
      await _client.from('notifications').insert(adminNotifs);
    }
  }

  Future<void> updateTicket({
    required SupportTicketItem ticket,
    required String status,
    required String adminResponse,
    required String adminId,
  }) async {
    await _client
        .from('support_tickets')
        .update({
          'status': status,
          'admin_response': adminResponse.trim(),
          'resolved_by': adminId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', ticket.id);

    await _client.from('notifications').insert({
      'user_id': ticket.userId,
      'category': 'support',
      'title': 'Support Ticket Updated',
      'body':
          'Your ticket "${ticket.subject}" is now ${status.replaceAll('_', ' ')}.',
    });
  }

  // -------------------- CLASS REVIEWS & RATINGS --------------------

  Future<List<ClassReviewItem>> fetchReviews({
    String? teacherId,
    String? studentId,
  }) async {
    var query = _client.from('class_reviews').select();
    if (teacherId != null) {
      query = query.eq('teacher_id', teacherId);
    }
    if (studentId != null) {
      query = query.eq('student_id', studentId);
    }
    final rows = await query.order('created_at', ascending: false);
    final list = List<Map<String, dynamic>>.from(rows as List);

    final userIds = <String>{};
    final sessionIds = <String>{};
    for (final r in list) {
      userIds.add(r['teacher_id'] as String);
      userIds.add(r['student_id'] as String);
      sessionIds.add(r['class_session_id'] as String);
    }
    final names = await _fetchNameMap(userIds);

    final subjectMap = <String, String>{};
    if (sessionIds.isNotEmpty) {
      final sessions = await _client
          .from('class_sessions')
          .select('id, subject')
          .inFilter('id', sessionIds.toList());
      for (final s in (sessions as List)) {
        subjectMap[s['id'] as String] = (s['subject'] as String?) ?? 'Class';
      }
    }

    return list.map((r) {
      final tid = r['teacher_id'] as String;
      final sid = r['student_id'] as String;
      final csid = r['class_session_id'] as String;
      return ClassReviewItem(
        id: r['id'] as String,
        classSessionId: csid,
        subject: subjectMap[csid] ?? 'Class',
        teacherId: tid,
        teacherName: names[tid] ?? 'Teacher',
        studentId: sid,
        studentName: names[sid] ?? 'Student',
        rating: r['rating'] as int,
        comment: r['comment'] as String?,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  Future<List<ReviewableSessionItem>> fetchReviewableSessions(
    String studentId,
  ) async {
    final completed = await _client
        .from('class_sessions')
        .select(
          'id, teacher_id, student_id, subject, completed_at, scheduled_end',
        )
        .eq('student_id', studentId)
        .eq('status', 'completed')
        .order('scheduled_end', ascending: false);

    final existingReviews = await _client
        .from('class_reviews')
        .select('class_session_id')
        .eq('student_id', studentId);

    final reviewedIds = (existingReviews as List)
        .map((r) => r['class_session_id'] as String)
        .toSet();

    final unreviewed = (completed as List)
        .where((s) => !reviewedIds.contains(s['id'] as String))
        .toList();

    final teacherIds = unreviewed.map((s) => s['teacher_id'] as String).toSet();
    final names = await _fetchNameMap(teacherIds);

    return unreviewed.map((s) {
      final tid = s['teacher_id'] as String;
      final dateStr =
          (s['completed_at'] as String?) ?? (s['scheduled_end'] as String);
      return ReviewableSessionItem(
        sessionId: s['id'] as String,
        teacherId: tid,
        teacherName: names[tid] ?? 'Teacher',
        studentId: s['student_id'] as String,
        subject: (s['subject'] as String?) ?? 'Class',
        completedDate: DateTime.parse(dateStr).toLocal(),
      );
    }).toList();
  }

  Future<void> submitReview({
    required ReviewableSessionItem session,
    required String reviewerId,
    required int rating,
    required String comment,
  }) async {
    await _client.from('class_reviews').insert({
      'class_session_id': session.sessionId,
      'teacher_id': session.teacherId,
      'student_id': session.studentId,
      'reviewer_id': reviewerId,
      'rating': rating,
      'comment': comment.trim(),
    });

    await _client.from('notifications').insert({
      'user_id': session.teacherId,
      'category': 'review',
      'title': 'New $rating★ Class Review',
      'body': 'You received a $rating-star review for ${session.subject}.',
    });
  }
}

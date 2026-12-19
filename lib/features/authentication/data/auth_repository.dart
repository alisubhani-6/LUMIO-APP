import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/env_config.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../shared/models/user_profile.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

final currentUserProfileProvider = FutureProvider<UserProfile?>((ref) async {
  ref.watch(authStateProvider);
  final client = ref.watch(supabaseClientProvider);
  final user = client.auth.currentUser;
  if (user == null) return null;

  final data = await client
      .from('profiles')
      .select()
      .eq('id', user.id)
      .maybeSingle();

  if (data == null) return null;
  return UserProfile.fromMap(data);
});

class AuthRepository {
  static const testVerificationPin = '123456';

  final SupabaseClient _client;
  AuthRepository(this._client);

  /// Creates an isolated client using implicit flow so linked account sign-ups
  /// do not require PKCE asyncStorage or overwrite the active user session.
  SupabaseClient _createIsolatedClient() {
    return SupabaseClient(
      EnvConfig.supabaseUrl,
      EnvConfig.supabaseAnonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        autoRefreshToken: false,
      ),
    );
  }

  /// Public sign-up is strictly restricted to Parents and Students (SRS 2.1).
  Future<void> signUpPublicUser({
    required AppUserRole role,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String? city,
    String? country,
    String? grade,
    String? curriculum,
  }) async {
    if (role != AppUserRole.parent && role != AppUserRole.student) {
      throw ArgumentError.value(
        role,
        'role',
        'Public registration is limited to parents and students.',
      );
    }

    final normalizedPhone = _normalizePhoneNumber(phone);

    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'role': role.name,
        'full_name': fullName.trim(),
        'phone': normalizedPhone,
        'city': city?.trim(),
        'country': country?.trim(),
        'grade': grade?.trim(),
        'curriculum': curriculum?.trim(),
      },
    );

    if (response.user == null) {
      throw StateError('The account could not be created.');
    }

    if (response.session == null) {
      throw StateError(
        'Disable email confirmations in Supabase Auth settings before using '
        'test sign-up. No authenticated session was created.',
      );
    }
  }

  Future<void> verifyPublicEmailPin({
    required String email,
    required String token,
  }) async {
    if (token.trim() != testVerificationPin) {
      throw ArgumentError.value(token, 'token', 'Incorrect test PIN.');
    }

    final user = _client.auth.currentUser;
    if (user == null ||
        user.email?.toLowerCase() != email.trim().toLowerCase()) {
      throw StateError('Sign in with the account being verified.');
    }

    await _client
        .from('profiles')
        .update({'email_verified': true})
        .eq('id', user.id)
        .select('id')
        .single();
  }

  Future<void> verifyPublicPhonePin({
    required String phone,
    required String token,
  }) async {
    final normalizedPhone = _normalizePhoneNumber(phone);
    if (token.trim() != testVerificationPin) {
      throw ArgumentError.value(token, 'token', 'Incorrect test PIN.');
    }

    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before verifying your mobile number.');
    }

    await _client
        .from('profiles')
        .update({'phone': normalizedPhone, 'phone_verified': true})
        .eq('id', user.id)
        .select('id')
        .single();
  }

  Future<void> sendPasswordReset(String email) async {
    await _client.auth.resetPasswordForEmail(email.trim());
  }

  String _normalizePhoneNumber(String phone) {
    final normalized = phone.replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(normalized)) {
      throw ArgumentError.value(
        phone,
        'phone',
        'Enter an international number in E.164 format, such as +14155552671.',
      );
    }
    return normalized;
  }

  /// Unified Sign-In for Students, Parents, Teachers, and Administrators.
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final res = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = res.user;
    if (user == null) {
      throw Exception('Authentication failed. Check your credentials.');
    }

    final data = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .single();

    final profile = UserProfile.fromMap(data);
    if (!profile.isActive) {
      await _client.auth.signOut();
      throw Exception('This account has been deactivated. Contact support.');
    }
    return profile;
  }

  /// Parent creates & auto-links a child account (unlimited children per parent).
  Future<void> createLinkedStudentFromParent({
    required String parentId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String grade,
    required String curriculum,
  }) async {
    final secondaryClient = _createIsolatedClient();
    try {
      await secondaryClient.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'role': AppUserRole.student.name,
          'full_name': fullName.trim(),
          'phone': _normalizePhoneNumber(phone),
          'grade': grade.trim(),
          'curriculum': curriculum.trim(),
          'linked_parent_id': parentId,
        },
      );
    } finally {
      await secondaryClient.dispose();
    }
  }

  /// Student creates & auto-links ONE parent account (enforced by DB unique constraint).
  Future<void> createLinkedParentFromStudent({
    required String studentId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final existing = await _client
        .from('parent_student_links')
        .select('id')
        .eq('student_id', studentId)
        .maybeSingle();

    if (existing != null) {
      throw Exception('A parent account is already linked to this student.');
    }

    final secondaryClient = _createIsolatedClient();
    try {
      await secondaryClient.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'role': AppUserRole.parent.name,
          'full_name': fullName.trim(),
          'phone': _normalizePhoneNumber(phone),
          'linked_student_id': studentId,
        },
      );
    } finally {
      await secondaryClient.dispose();
    }
  }

  Future<void> signOut() async {
    try {
      await PushNotificationService.instance.unregisterCurrentDevice();
    } on Exception catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Lumio push token cleanup',
        ),
      );
    }
    await _client.auth.signOut();
  }

  /// Administrator provisions a new Teacher or Admin account (SRS 2.1).
  Future<void> createEmployeeAccount({
    required AppUserRole role,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String? qualifications,
    List<String> subjects = const [],
    List<String> curricula = const [],
  }) async {
    if (role != AppUserRole.teacher && role != AppUserRole.admin) {
      throw ArgumentError.value(
        role,
        'role',
        'Employee provisioning is limited to teachers and administrators.',
      );
    }

    final secondaryClient = _createIsolatedClient();
    try {
      final res = await secondaryClient.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'role': role.name,
          'full_name': fullName.trim(),
          'phone': _normalizePhoneNumber(phone),
          'qualifications': qualifications?.trim(),
        },
      );

      final user = res.user;
      if (user == null) {
        throw StateError('Supabase did not return a newly created account.');
      }

      if (role == AppUserRole.teacher) {
        await _client.from('teacher_profiles').upsert({
          'user_id': user.id,
          'qualifications': qualifications?.trim(),
          'subjects': subjects,
          'curricula': curricula,
        });
      }
    } finally {
      await secondaryClient.dispose();
    }
  }
}

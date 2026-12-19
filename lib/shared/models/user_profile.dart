enum AppUserRole {
  parent,
  student,
  teacher,
  admin;

  static AppUserRole fromString(String value) {
    return AppUserRole.values.firstWhere(
      (role) => role.name == value.toLowerCase(),
      orElse: () => throw FormatException('Unknown user role: $value'),
    );
  }

  String get displayName {
    switch (this) {
      case AppUserRole.parent:
        return 'Parent';
      case AppUserRole.student:
        return 'Student';
      case AppUserRole.teacher:
        return 'Teacher';
      case AppUserRole.admin:
        return 'Administrator';
    }
  }

  String get homeRoute => '/$name';
}

class UserProfile {
  final String id;
  final AppUserRole role;
  final String fullName;
  final String email;
  final String? phone;
  final String? city;
  final String? country;
  final String? timezone;
  final String? avatarUrl;
  final bool isActive;
  final bool emailVerified;
  final bool phoneVerified;

  const UserProfile({
    required this.id,
    required this.role,
    required this.fullName,
    required this.email,
    this.phone,
    this.city,
    this.country,
    this.timezone,
    this.avatarUrl,
    this.isActive = true,
    this.emailVerified = false,
    this.phoneVerified = false,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final role = map['role'];
    if (role is! String) {
      throw const FormatException('User profile is missing a valid role.');
    }

    return UserProfile(
      id: map['id'] as String,
      role: AppUserRole.fromString(role),
      fullName: map['full_name'] as String? ?? 'Lumio User',
      email: map['email'] as String? ?? '',
      phone: map['phone'] as String?,
      city: map['city'] as String?,
      country: map['country'] as String?,
      timezone: (map['timezone'] ?? map['time_zone']) as String?,
      avatarUrl: map['avatar_url'] as String?,
      isActive: map['is_active'] as bool? ?? true,
      emailVerified: map['email_verified'] as bool? ?? false,
      phoneVerified: map['phone_verified'] as bool? ?? false,
    );
  }

  bool get isVerified => emailVerified && phoneVerified;
}

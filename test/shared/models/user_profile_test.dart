import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/shared/models/user_profile.dart';

void main() {
  group('UserProfile.fromMap', () {
    test('rejects unknown and missing roles', () {
      expect(
        () => UserProfile.fromMap({'id': 'user', 'role': 'superuser'}),
        throwsFormatException,
      );
      expect(() => UserProfile.fromMap({'id': 'user'}), throwsFormatException);
    });

    test('reports verified only when both channels are verified', () {
      final emailOnly = UserProfile.fromMap({
        'id': 'user',
        'role': 'student',
        'email_verified': true,
        'phone_verified': false,
      });
      final both = UserProfile.fromMap({
        'id': 'user',
        'role': 'student',
        'email_verified': true,
        'phone_verified': true,
      });

      expect(emailOnly.isVerified, isFalse);
      expect(both.isVerified, isTrue);
    });

    test('reads the profile time zone from either supported column name', () {
      final timezone = UserProfile.fromMap({
        'id': 'user',
        'role': 'student',
        'timezone': 'America/New_York',
      });
      final legacyTimezone = UserProfile.fromMap({
        'id': 'user',
        'role': 'student',
        'time_zone': 'Europe/London',
      });

      expect(timezone.timezone, 'America/New_York');
      expect(legacyTimezone.timezone, 'Europe/London');
    });
  });
}

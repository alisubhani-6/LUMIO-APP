class EnvConfig {
  EnvConfig._();

  static const String supabaseUrl = 'https://izytbtvcbadbnufpbeof.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_7-LVdPCMMU0GL2qWj4dQAA__RjwdMDx';
  static const bool pushNotificationsEnabled = bool.fromEnvironment(
    'LUMIO_ENABLE_PUSH_NOTIFICATIONS',
    defaultValue: false,
  );
}

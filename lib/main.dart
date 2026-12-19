import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/constants/env_config.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/lumio_splash_screen.dart';
import 'features/authentication/data/auth_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: EnvConfig.supabaseUrl,
    publishableKey: EnvConfig.supabaseAnonKey,
  );

  runApp(const ProviderScope(child: LumioApp()));
}

class LumioApp extends ConsumerStatefulWidget {
  const LumioApp({super.key});

  @override
  ConsumerState<LumioApp> createState() => _LumioAppState();
}

class _LumioAppState extends ConsumerState<LumioApp> {
  bool _showSplash = true;

  void _finishSplash() {
    if (mounted) setState(() => _showSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    ref.listen(currentUserProfileProvider, (previous, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;

      unawaited(
        PushNotificationService.instance
            .startForUser(
              client: ref.read(supabaseClientProvider),
              userId: profile.id,
              onNotificationTap: () => router.go(profile.role.homeRoute),
            )
            .catchError((Object error, StackTrace stackTrace) {
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stackTrace,
                  library: 'Lumio push notifications',
                ),
              );
            }),
      );
    });

    return MaterialApp.router(
      title: 'Lumio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => _showSplash
          ? LumioSplashScreen(onComplete: _finishSplash)
          : child ?? const SizedBox.shrink(),
    );
  }
}

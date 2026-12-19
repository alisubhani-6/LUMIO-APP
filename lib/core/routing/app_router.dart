import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/authentication/data/auth_repository.dart';
import '../../features/authentication/presentation/auth_screen.dart';
import '../../shared/models/user_profile.dart';
import '../../features/dashboard/presentation/parent_dashboard_screen.dart';
import '../../features/dashboard/presentation/student_dashboard_screen.dart';
import '../../features/dashboard/presentation/admin_dashboard_screen.dart';
import '../../features/dashboard/presentation/teacher_dashboard_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, _) => notifyListeners());
    ref.listen(currentUserProfileProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/auth',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authAsync = ref.read(authStateProvider);
      final profileAsync = ref.read(currentUserProfileProvider);

      if (authAsync.isLoading || profileAsync.isLoading) return null;

      final profile = profileAsync.valueOrNull;
      final isLoggingIn = state.matchedLocation == '/auth';

      if (profile == null) {
        return isLoggingIn ? null : '/auth';
      }

      if ((profile.role == AppUserRole.parent ||
              profile.role == AppUserRole.student) &&
          !profile.isVerified) {
        return isLoggingIn ? null : '/auth';
      }

      if (isLoggingIn || state.matchedLocation == '/') {
        return profile.role.homeRoute;
      }

      // Enforce strict RBAC route boundaries
      if (!state.matchedLocation.startsWith(profile.role.homeRoute)) {
        return profile.role.homeRoute;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/parent',
        builder: (context, state) => const ParentDashboardScreen(),
      ),
      GoRoute(
        path: '/student',
        builder: (context, state) => const StudentDashboardScreen(),
      ),
      GoRoute(
        path: '/teacher',
        builder: (context, state) => const TeacherDashboardScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
    ],
  );
});

class _RoleBootScreen extends ConsumerWidget {
  final AppUserRole role;
  const _RoleBootScreen({required this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text('Lumio • ${role.displayName}'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: Center(
        child: Text(
          'Authenticated as ${profile?.fullName ?? ''} (${role.displayName})\nReady for Phase 2 Adaptive Dashboards!',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
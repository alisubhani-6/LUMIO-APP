import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/adaptive_scaffold.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../../../shared/widgets/lumio_module_grid.dart';
import '../../authentication/data/auth_repository.dart';
import '../data/dashboard_repository.dart';
import '../../operations/presentation/class_schedule_view.dart';
import '../../engagement/data/engagement_repository.dart';
import '../../operations/presentation/teacher_availability_view.dart';
import '../../engagement/presentation/class_reviews_view.dart';
import '../../engagement/presentation/messages_view.dart';
import '../../engagement/presentation/notifications_view.dart';
import '../../engagement/presentation/rules_protocols_view.dart';
import '../../engagement/presentation/contact_support_view.dart';

class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() =>
      _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState
    extends ConsumerState<TeacherDashboardScreen> {
  int _selectedIndex = 0;
  bool _messagingConversationOpen = false;

  static const _navItems = [
    LumioNavItem(
      label: 'Dashboard',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    LumioNavItem(
      label: 'My Students',
      icon: Icons.people_outline,
      activeIcon: Icons.people,
    ),
    LumioNavItem(
      label: 'Schedule',
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today,
    ),
    LumioNavItem(
      label: 'Messages',
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
    ),
    LumioNavItem(
      label: 'My Profile',
      icon: Icons.badge_outlined,
      activeIcon: Icons.badge,
    ),
    LumioNavItem(
      label: 'Availability',
      icon: Icons.schedule_outlined,
      activeIcon: Icons.schedule,
    ),
    LumioNavItem(
      label: 'Rules & Protocols',
      icon: Icons.gavel_outlined,
      activeIcon: Icons.gavel,
    ),
    LumioNavItem(
      label: 'Contact Support',
      icon: Icons.support_agent_outlined,
      activeIcon: Icons.support_agent,
    ),
    LumioNavItem(
      label: 'Reviews',
      icon: Icons.star_outline,
      activeIcon: Icons.star,
    ),
    LumioNavItem(
      label: 'Notifications',
      icon: Icons.notifications_none,
      activeIcon: Icons.notifications,
      showNotificationBadge: true,
    ),
  ];

  Future<void> _openProfileChangeDialog(
    UserProfile teacher,
    TeacherDashboardData data,
  ) async {
    final nameCtrl = TextEditingController(text: teacher.fullName);
    final phoneCtrl = TextEditingController(text: teacher.phone ?? '');
    final qualCtrl = TextEditingController(text: data.qualifications);
    final subjectsCtrl = TextEditingController(text: data.subjects.join(', '));
    final curriculaCtrl = TextEditingController(
      text: data.curricula.join(', '),
    );

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request Profile Change'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Per Lumio policy (SRS 3.6), profile updates require Administrator approval before taking effect.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qualCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Qualifications',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: subjectsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Subjects (comma-separated)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: curriculaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Curricula (comma-separated)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final subjects = subjectsCtrl.text
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              final curricula = curriculaCtrl.text
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();

              await ref
                  .read(dashboardRepositoryProvider)
                  .submitTeacherProfileChangeRequest(
                    teacherId: teacher.id,
                    fullName: nameCtrl.text,
                    phone: phoneCtrl.text,
                    qualifications: qualCtrl.text,
                    subjects: subjects,
                    curricula: curricula,
                  );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Submit for Approval'),
          ),
        ],
      ),
    );

    if (submitted == true && mounted) {
      ref.invalidate(teacherDashboardProvider(teacher.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.mintGreen,
          content: Text(
            'Profile change request sent to Administration!',
            style: TextStyle(color: AppColors.charcoal),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProfileProvider).valueOrNull;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final dashAsync = ref.watch(teacherDashboardProvider(user.id));
    final dashboardData = dashAsync.valueOrNull;

    return LumioAdaptiveScaffold(
      user: user,
      destinations: _navItems,
      selectedIndex: _selectedIndex,
      messagingConversationOpen: _messagingConversationOpen,
      notificationCount: ref.watch(unreadNotificationsCountProvider(user.id)),
      onDestinationSelected: (i) => setState(() {
        if (i != _selectedIndex) _messagingConversationOpen = false;
        _selectedIndex = i;
      }),
      headerLeading: _selectedIndex == 0
          ? IconButton(
              tooltip: 'My Profile',
              onPressed: () => setState(() => _selectedIndex = 4),
              icon: const Icon(Icons.person_outline),
            )
          : null,
      headerActions: _selectedIndex == 0 && dashboardData != null
          ? [
              TextButton.icon(
                onPressed: () => setState(() => _selectedIndex = 8),
                icon: const Icon(Icons.star_outline, size: 18),
                label: Text(
                  '${dashboardData.ratingAvg.toStringAsFixed(1)} (${dashboardData.ratingCount})',
                ),
              ),
            ]
          : null,
      body: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading dashboard: $err')),
        data: (data) {
          switch (_selectedIndex) {
            case 0:
              return _buildOverview(context, user, data);
            case 1:
              return _buildStudentsList(context, user, data);
            case 2:
              return ClassScheduleView(
                currentUser: user,
                filterTeacherId: user.id,
              );
            case 3:
              return MessagesView(
                currentUser: user,
                onConversationOpenChanged: (open) =>
                    setState(() => _messagingConversationOpen = open),
              );
            case 4:
              return _buildProfileTab(context, user, data);
            case 5:
              return TeacherAvailabilityView(teacherId: user.id);
            case 6:
              return RulesProtocolsView(currentUser: user);
            case 7:
              return ContactSupportView(currentUser: user);
            case 8:
              return ClassReviewsView(currentUser: user);
            case 9:
              return NotificationsView(userId: user.id);
            default:
              return _buildOverview(context, user, data);
          }
        },
      ),
    );
  }

  Widget _buildOverview(
    BuildContext context,
    UserProfile teacher,
    TeacherDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async =>
          ref.invalidate(teacherDashboardProvider(teacher.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          LumioStatGrid(
            cards: [
              LumioStatCard(
                label: 'Total hours taught',
                value: '${data.totalCompletedHours.toStringAsFixed(1)}h',
                subtitle: 'Completed classes',
                icon: Icons.check_circle_outline,
                accentColor: AppColors.mintGreen,
              ),
              LumioStatCard(
                label: 'This month',
                value: '${data.monthlyCompletedHours.toStringAsFixed(1)}h',
                subtitle: DateFormat('MMMM yyyy').format(DateTime.now()),
                icon: Icons.calendar_month,
                accentColor: AppColors.lavender,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
              LumioStatCard(
                label: 'Assigned students',
                value: '${data.assignedStudents.length}',
                subtitle: 'Active allocations',
                icon: Icons.people_outline,
                accentColor: AppColors.orange,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
              LumioStatCard(
                label: "Today's classes",
                value: '${data.todaysClasses.length}',
                subtitle: 'Scheduled today',
                icon: Icons.event_available_outlined,
                accentColor: AppColors.mintGreen,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
            ],
          ),
          if (!kIsWeb) SizedBox(height: ResponsiveSpacing.section(context, 32)),
          if (!kIsWeb)
            LumioModuleGrid(
              destinations: _navItems,
              notificationCount: ref.watch(
                unreadNotificationsCountProvider(teacher.id),
              ),
              onSelected: (index) => setState(() => _selectedIndex = index),
            ),
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          Text(
            "Today's Schedule",
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          if (data.todaysClasses.isEmpty)
            const LumioEmptyState(
              icon: Icons.event_available,
              title: 'No classes scheduled for today',
              message:
                  'Once an administrator allocates students to you, you can schedule Zoom classes from the Schedule module.',
            )
          else
            ...data.todaysClasses.map(
              (cls) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(
                    Icons.videocam_outlined,
                    color: AppColors.orange,
                  ),
                  title: Text('${cls.subject} • ${cls.counterpartName}'),
                  subtitle: Text(
                    '${DateFormat('h:mm a').format(cls.scheduledStart)} – ${DateFormat('h:mm a').format(cls.scheduledEnd)}',
                  ),
                  trailing: Chip(label: Text(cls.status.toUpperCase())),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStudentsList(
    BuildContext context,
    UserProfile teacher,
    TeacherDashboardData data,
  ) {
    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Text(
          'My Assigned Students',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (data.assignedStudents.isEmpty)
          const LumioEmptyState(
            icon: Icons.person_search_outlined,
            title: 'No assigned students yet',
            message:
                'An administrator will allocate students to you based on your subjects and availability.',
          )
        else
          ...data.assignedStudents.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => ClassScheduleView(
                  currentUser: teacher,
                  filterTeacherId: teacher.id,
                  filterStudentId: s.profile.id,
                ).showScheduleDialog(context, ref),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final detailWidth = constraints.maxWidth >= 340
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 25,
                                backgroundColor: AppColors.lavender,
                                child: Text(
                                  s.profile.fullName.isEmpty
                                      ? '?'
                                      : s.profile.fullName[0].toUpperCase(),
                                  style: const TextStyle(
                                    color: AppColors.charcoal,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  s.profile.fullName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.mintGreen.withValues(
                                    alpha: 0.25,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${s.hourBankBalance.toStringAsFixed(1)}h bank',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _studentTag(
                                context,
                                Icons.school_outlined,
                                s.grade.toLowerCase().startsWith('grade')
                                    ? s.grade
                                    : 'Grade ${s.grade}',
                              ),
                              _studentTag(
                                context,
                                Icons.menu_book_outlined,
                                s.curriculum,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Divider(
                            height: 1,
                            color: Theme.of(context).dividerColor,
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _studentDetail(
                                context,
                                width: detailWidth,
                                icon: Icons.public_outlined,
                                label: 'Country',
                                value: s.profile.country,
                              ),
                              _studentDetail(
                                context,
                                width: detailWidth,
                                icon: Icons.location_city_outlined,
                                label: 'City',
                                value: s.profile.city,
                              ),
                              _studentDetail(
                                context,
                                width: detailWidth,
                                icon: Icons.schedule_outlined,
                                label: 'Time zone',
                                value: s.timezone,
                              ),
                              _studentDetail(
                                context,
                                width: detailWidth,
                                icon: Icons.admin_panel_settings_outlined,
                                label: 'Appointed by',
                                value: s.primaryAdminName,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Tap to schedule a class',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _studentTag(BuildContext context, IconData icon, String text) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.onSurface),
          const SizedBox(width: 6),
          Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: colorScheme.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _studentDetail(
    BuildContext context, {
    required double width,
    required IconData icon,
    required String label,
    required String? value,
  }) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value?.trim().isNotEmpty == true ? value! : 'Not set',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileTab(
    BuildContext context,
    UserProfile teacher,
    TeacherDashboardData data,
  ) {
    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final title = Text(
              'Official Teacher Profile',
              style: Theme.of(context).textTheme.headlineMedium,
            );
            final requestButton = ElevatedButton.icon(
              onPressed: () => _openProfileChangeDialog(teacher, data),
              icon: const Icon(Icons.edit_note, size: 18),
              label: const Text('Request Profile Change'),
            );

            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: requestButton),
                ],
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [title, requestButton],
            );
          },
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Full Name: ${teacher.fullName}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text('Email: ${teacher.email}'),
                const SizedBox(height: 6),
                Text('Phone: ${teacher.phone ?? 'Not set'}'),
                const SizedBox(height: 6),
                Text('Qualifications: ${data.qualifications}'),
                const SizedBox(height: 6),
                Text('Subjects: ${data.subjects.join(', ')}'),
                const SizedBox(height: 6),
                Text('Curricula: ${data.curricula.join(', ')}'),
              ],
            ),
          ),
        ),
        SizedBox(height: ResponsiveSpacing.section(context, 24)),
        Text(
          'Profile Change Request History',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        if (data.changeRequests.isEmpty)
          const Text('No profile change requests submitted yet.')
        else
          ...data.changeRequests.map(
            (r) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  'Requested Name: ${r.requestedFullName ?? '-'} • Qual: ${r.requestedQualifications ?? '-'}',
                ),
                subtitle: Text(
                  'Submitted ${DateFormat('MMM d, yyyy h:mm a').format(r.createdAt)}',
                ),
                trailing: Chip(
                  backgroundColor: r.status == 'approved'
                      ? AppColors.mintGreen.withValues(alpha: 0.3)
                      : r.status == 'rejected'
                      ? AppColors.error.withValues(alpha: 0.25)
                      : AppColors.warning.withValues(alpha: 0.25),
                  label: Text(r.status.toUpperCase()),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

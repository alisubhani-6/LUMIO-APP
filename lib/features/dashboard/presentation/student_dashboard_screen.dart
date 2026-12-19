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
import '../../profile/presentation/create_linked_account_dialog.dart';
import '../data/dashboard_repository.dart';
import '../../operations/presentation/class_schedule_view.dart';
import '../../engagement/data/engagement_repository.dart';
import '../../engagement/presentation/class_reviews_view.dart';
import '../../engagement/presentation/messages_view.dart';
import '../../engagement/presentation/notifications_view.dart';
import '../../engagement/presentation/rules_protocols_view.dart';
import '../../engagement/presentation/contact_support_view.dart';

class StudentDashboardScreen extends ConsumerStatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  ConsumerState<StudentDashboardScreen> createState() =>
      _StudentDashboardScreenState();
}

class _StudentDashboardScreenState
    extends ConsumerState<StudentDashboardScreen> {
  int _selectedIndex = 0;
  bool _messagingConversationOpen = false;

  static const _navItems = [
    LumioNavItem(
      label: 'Dashboard',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    LumioNavItem(
      label: 'My Teachers',
      icon: Icons.co_present_outlined,
      activeIcon: Icons.co_present,
    ),
    LumioNavItem(
      label: 'My Classes',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month,
    ),
    LumioNavItem(
      label: 'Messages',
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
    ),
    LumioNavItem(
      label: 'Progress',
      icon: Icons.trending_up_outlined,
      activeIcon: Icons.trending_up,
    ),
    LumioNavItem(
      label: 'Reviews',
      icon: Icons.star_outline,
      activeIcon: Icons.star,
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
      label: 'Notifications',
      icon: Icons.notifications_none,
      activeIcon: Icons.notifications,
      showNotificationBadge: true,
    ),
  ];

  Future<void> _openCreateParent(UserProfile student) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) =>
          CreateLinkedAccountDialog(creator: student, creatingStudent: false),
    );
    if (created == true) {
      ref.invalidate(studentDashboardProvider(student.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProfileProvider).valueOrNull;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final dashAsync = ref.watch(studentDashboardProvider(user.id));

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
      body: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading dashboard: $err')),
        data: (data) {
          switch (_selectedIndex) {
            case 0:
              return _buildOverview(context, user, data);
            case 1:
              return _buildTeachersTab(context, data);
            case 2:
              return ClassScheduleView(currentUser: user);
            case 3:
              return MessagesView(
                currentUser: user,
                onConversationOpenChanged: (open) =>
                    setState(() => _messagingConversationOpen = open),
              );
            case 4:
              return _buildProgressTab(context, user, data);
            case 5:
              return ClassReviewsView(currentUser: user);
            case 6:
              return RulesProtocolsView(currentUser: user);
            case 7:
              return ContactSupportView(currentUser: user);
            case 8:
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
    UserProfile student,
    StudentDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async =>
          ref.invalidate(studentDashboardProvider(student.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          LumioStatGrid(
            cards: [
              LumioStatCard(
                label: 'Remaining hour bank',
                value: '${data.summary.hourBankBalance.toStringAsFixed(1)}h',
                subtitle: 'Available for lessons',
                icon: Icons.hourglass_top,
                accentColor: AppColors.mintGreen,
              ),
              LumioStatCard(
                label: 'Assigned teachers',
                value: '${data.assignedTeachers.length}',
                subtitle: 'Your learning team',
                icon: Icons.co_present,
                accentColor: AppColors.lavender,
              ),
              LumioStatCard(
                label: 'Upcoming classes',
                value: '${data.upcomingClasses.length}',
                subtitle: 'Scheduled sessions',
                icon: Icons.videocam_outlined,
                accentColor: AppColors.orange,
              ),
              LumioStatCard(
                label: 'Current grade',
                value: data.summary.grade,
                subtitle: data.summary.curriculum,
                icon: Icons.school_outlined,
                accentColor: AppColors.info,
              ),
            ],
          ),
          if (!kIsWeb) ...[
            SizedBox(height: ResponsiveSpacing.section(context, 32)),
            LumioModuleGrid(
              destinations: _navItems,
              notificationCount: ref.watch(
                unreadNotificationsCountProvider(student.id),
              ),
              onSelected: (index) => setState(() => _selectedIndex = index),
            ),
          ],
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.event_available_outlined,
                color: AppColors.orange,
              ),
              title: const Text('Schedule a class'),
              subtitle: const Text(
                'Choose an available slot with one of your assigned teachers.',
              ),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => setState(() => _selectedIndex = 2),
            ),
          ),
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          Text(
            'Upcoming Classes',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          if (data.upcomingClasses.isEmpty)
            const LumioEmptyState(
              icon: Icons.event_note_outlined,
              title: 'No upcoming classes',
              message:
                  'Once an administrator allocates a teacher and your teacher schedules a class, your Zoom sessions will appear here.',
            )
          else
            ...data.upcomingClasses.map(
              (cls) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(
                    Icons.videocam_outlined,
                    color: AppColors.orange,
                  ),
                  title: Text('${cls.subject} with ${cls.counterpartName}'),
                  subtitle: Text(
                    DateFormat(
                      'EEE, MMM d • h:mm a',
                    ).format(cls.scheduledStart),
                  ),
                  trailing: Text('${cls.durationHours}h'),
                ),
              ),
            ),
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          Text(
            'Parent / Guardian Link',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          if (data.linkedParent == null)
            LumioEmptyState(
              icon: Icons.family_restroom_outlined,
              title: 'No parent linked yet',
              message:
                  'You can create one parent account here. It will automatically link so your parent can track classes and hours.',
              actionLabel: 'Create Linked Parent Account',
              onAction: () => _openCreateParent(student),
            )
          else
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.mintGreen,
                  child: Icon(Icons.verified_user, color: AppColors.charcoal),
                ),
                title: Text(data.linkedParent!.fullName),
                subtitle: Text(
                  '${data.linkedParent!.email} • Linked Parent (Limit: 1 per student)',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeachersTab(BuildContext context, StudentDashboardData data) {
    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Text(
          'My Teachers (${data.assignedTeachers.length})',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (data.assignedTeachers.isEmpty)
          const LumioEmptyState(
            icon: Icons.co_present_outlined,
            title: 'No teachers assigned yet',
            message:
                'Your administrator will match you with qualified teachers for your subjects and curriculum.',
          )
        else
          ...data.assignedTeachers.map(
            (t) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.mintGreen,
                  child: Text(
                    t.fullName.isNotEmpty ? t.fullName[0].toUpperCase() : '?',
                    style: const TextStyle(color: AppColors.charcoal),
                  ),
                ),
                title: Text(t.fullName),
                subtitle: Text('${t.email} • ${t.phone ?? 'No phone'}'),
                trailing: Chip(
                  backgroundColor: AppColors.lavender.withValues(alpha: 0.25),
                  label: Text(t.isActive ? 'ACTIVE' : 'INACTIVE'),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProgressTab(
    BuildContext context,
    UserProfile student,
    StudentDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async =>
          ref.invalidate(studentDashboardProvider(student.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          Text(
            'Learning Progress & Hour Bank',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          Text(
            '${data.summary.grade} • ${data.summary.curriculum}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          SizedBox(height: ResponsiveSpacing.section(context, 20)),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              SizedBox(
                width: 240,
                child: LumioStatCard(
                  label: 'Remaining Hour Bank',
                  value: '${data.summary.hourBankBalance.toStringAsFixed(1)}h',
                  subtitle: 'Available for upcoming sessions',
                  icon: Icons.account_balance_wallet_outlined,
                  accentColor: AppColors.mintGreen,
                ),
              ),
              SizedBox(
                width: 240,
                child: LumioStatCard(
                  label: 'Scheduled Sessions',
                  value: '${data.upcomingClasses.length}',
                  subtitle: 'Upcoming classes',
                  icon: Icons.event_available_outlined,
                  accentColor: AppColors.orange,
                ),
              ),
              SizedBox(
                width: 240,
                child: LumioStatCard(
                  label: 'Assigned Teachers',
                  value: '${data.assignedTeachers.length}',
                  subtitle: 'Active allocations',
                  icon: Icons.co_present_outlined,
                  accentColor: AppColors.lavender,
                ),
              ),
            ],
          ),
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Academic Profile',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  Text('Student: ${student.fullName}'),
                  const SizedBox(height: 6),
                  Text('Grade: ${data.summary.grade}'),
                  const SizedBox(height: 6),
                  Text('Curriculum: ${data.summary.curriculum}'),
                  const SizedBox(height: 6),
                  Text(
                    'Primary Admin: ${data.summary.primaryAdminName ?? 'Pending assignment'}',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

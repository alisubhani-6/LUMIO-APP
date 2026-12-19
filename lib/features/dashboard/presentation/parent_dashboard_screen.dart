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

class ParentDashboardScreen extends ConsumerStatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  ConsumerState<ParentDashboardScreen> createState() =>
      _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends ConsumerState<ParentDashboardScreen> {
  int _selectedIndex = 0;
  bool _messagingConversationOpen = false;

  static const _navItems = [
    LumioNavItem(
      label: 'Dashboard',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    LumioNavItem(
      label: 'My Children',
      icon: Icons.family_restroom_outlined,
      activeIcon: Icons.family_restroom,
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
      label: 'Payments & Hours',
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet,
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

  Future<void> _openCreateChild(UserProfile parent) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) =>
          CreateLinkedAccountDialog(creator: parent, creatingStudent: true),
    );
    if (created == true) {
      ref.invalidate(parentDashboardProvider(parent.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProfileProvider).valueOrNull;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final dashAsync = ref.watch(parentDashboardProvider(user.id));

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
      headerActions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ElevatedButton.icon(
            onPressed: () => _openCreateChild(user),
            icon: const Icon(Icons.person_add_alt_1, size: 18),
            label: const Text('Add Child'),
          ),
        ),
      ],
      body: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading dashboard: $err')),
        data: (data) {
          switch (_selectedIndex) {
            case 0:
              return _buildOverview(context, user, data);
            case 1:
              return _buildChildrenTab(context, user, data);
            case 2:
              return ClassScheduleView(currentUser: user);
            case 3:
              return MessagesView(
                currentUser: user,
                onConversationOpenChanged: (open) =>
                    setState(() => _messagingConversationOpen = open),
              );
            case 4:
              return _buildPaymentsHoursTab(context, user, data);
            case 5:
              return RulesProtocolsView(currentUser: user);
            case 6:
              return ContactSupportView(currentUser: user);
            case 7:
              return ClassReviewsView(currentUser: user);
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
    UserProfile parent,
    ParentDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(parentDashboardProvider(parent.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          LumioStatGrid(
            cards: [
              LumioStatCard(
                label: 'Linked children',
                value: '${data.children.length}',
                subtitle: 'Learner accounts',
                icon: Icons.child_care,
                accentColor: AppColors.lavender,
              ),
              LumioStatCard(
                label: 'Remaining hours',
                value: '${data.totalRemainingHours.toStringAsFixed(1)}h',
                subtitle: 'Across all children',
                icon: Icons.hourglass_bottom,
                accentColor: AppColors.mintGreen,
              ),
              LumioStatCard(
                label: 'Upcoming classes',
                value: '${data.upcomingClasses.length}',
                subtitle: 'Across all children',
                icon: Icons.event_available,
                accentColor: AppColors.orange,
              ),
              LumioStatCard(
                label: 'Learners scheduled',
                value:
                    '${data.children.where((child) => child.upcomingClassesCount > 0).length}',
                subtitle: 'With upcoming classes',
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
                unreadNotificationsCountProvider(parent.id),
              ),
              onSelected: (index) => setState(() => _selectedIndex = index),
            ),
          ],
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
                  'Scheduled classes for linked children will appear here.',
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
                  title: Text('${cls.subject} (${cls.counterpartName})'),
                  subtitle: Text(
                    DateFormat(
                      'EEE, MMM d • h:mm a',
                    ).format(cls.scheduledStart),
                  ),
                  trailing: Text('${cls.durationHours}h'),
                ),
              ),
            ),
          SizedBox(height: ResponsiveSpacing.section(context, 28)),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Text(
                'My Children',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              OutlinedButton.icon(
                onPressed: () => _openCreateChild(parent),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Create Student Account'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (data.children.isEmpty)
            LumioEmptyState(
              icon: Icons.school_outlined,
              title: 'No children linked yet',
              message:
                  'Create a student account directly from here—it will automatically link to your parent dashboard.',
              actionLabel: 'Create First Child Account',
              onAction: () => _openCreateChild(parent),
            )
          else
            ...data.children.map((child) => _buildChildCard(context, child)),
        ],
      ),
    );
  }

  Widget _buildChildrenTab(
    BuildContext context,
    UserProfile parent,
    ParentDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(parentDashboardProvider(parent.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'My Children (${data.children.length})',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              ElevatedButton.icon(
                onPressed: () => _openCreateChild(parent),
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Create Student Account'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (data.children.isEmpty)
            LumioEmptyState(
              icon: Icons.school_outlined,
              title: 'No children linked yet',
              message:
                  'Create a student account directly from here—it will automatically link to your parent dashboard.',
              actionLabel: 'Create First Child Account',
              onAction: () => _openCreateChild(parent),
            )
          else
            ...data.children.map((child) => _buildChildCard(context, child)),
        ],
      ),
    );
  }

  Widget _buildPaymentsHoursTab(
    BuildContext context,
    UserProfile parent,
    ParentDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(parentDashboardProvider(parent.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          Text(
            'Payments & Hour Bank',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Track remaining hour-bank balances across all linked children.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          SizedBox(height: ResponsiveSpacing.section(context, 20)),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              SizedBox(
                width: 250,
                child: LumioStatCard(
                  label: 'Total Remaining Hours',
                  value: '${data.totalRemainingHours.toStringAsFixed(1)}h',
                  subtitle: 'Combined across all children',
                  icon: Icons.account_balance_wallet_outlined,
                  accentColor: AppColors.mintGreen,
                ),
              ),
              SizedBox(
                width: 250,
                child: LumioStatCard(
                  label: 'Linked Children',
                  value: '${data.children.length}',
                  subtitle: 'Active student hour banks',
                  icon: Icons.family_restroom_outlined,
                  accentColor: AppColors.lavender,
                ),
              ),
            ],
          ),
          SizedBox(height: ResponsiveSpacing.section(context, 28)),
          Text(
            'Hour Bank by Child',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (data.children.isEmpty)
            LumioEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: 'No student hour banks yet',
              message:
                  'Add a linked child account to view their hour-bank balance and class deductions.',
              actionLabel: 'Add Child Account',
              onAction: () => _openCreateChild(parent),
            )
          else
            ...data.children.map(
              (child) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.mintGreen,
                    child: Text(
                      child.profile.fullName.isNotEmpty
                          ? child.profile.fullName[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: AppColors.charcoal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(child.profile.fullName),
                  subtitle: Text('${child.grade} • ${child.curriculum}'),
                  trailing: Chip(
                    backgroundColor: AppColors.mintGreen.withValues(
                      alpha: 0.25,
                    ),
                    label: Text(
                      '${child.hourBankBalance.toStringAsFixed(1)} hrs left',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChildCard(BuildContext context, dynamic child) {
    final initial = child.profile.fullName.isNotEmpty
        ? child.profile.fullName[0].toUpperCase()
        : '?';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.lavender,
            child: Text(
              initial,
              style: const TextStyle(
                color: AppColors.charcoal,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            child.profile.fullName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${child.grade} • ${child.curriculum} • ${child.profile.email}',
            ),
          ),
          trailing: Chip(
            backgroundColor: AppColors.mintGreen.withValues(alpha: 0.25),
            label: Text(
              '${child.hourBankBalance.toStringAsFixed(1)} hrs left',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}

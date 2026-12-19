import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/responsive/adaptive_scaffold.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../../../shared/widgets/lumio_module_grid.dart';
import '../../authentication/data/auth_repository.dart';
import '../data/dashboard_repository.dart';
import '../../operations/presentation/admin_allocations_view.dart';
import '../../operations/presentation/admin_hour_bank_view.dart';
import '../../operations/presentation/class_schedule_view.dart';
import 'admin_student_assignments_view.dart';
import '../../engagement/data/engagement_repository.dart';
import '../../engagement/presentation/class_reviews_view.dart';
import '../../engagement/presentation/messages_view.dart';
import '../../engagement/presentation/notifications_view.dart';
import '../../engagement/presentation/rules_protocols_view.dart';
import '../../engagement/presentation/contact_support_view.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _selectedIndex = 0;
  bool _messagingConversationOpen = false;

  static const _navItems = [
    LumioNavItem(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
    ),
    LumioNavItem(
      label: 'Students',
      icon: Icons.school_outlined,
      activeIcon: Icons.school,
    ),
    LumioNavItem(
      label: 'Pick Students',
      icon: Icons.person_search_outlined,
      activeIcon: Icons.person_search,
    ),
    LumioNavItem(
      label: 'Teachers',
      icon: Icons.co_present_outlined,
      activeIcon: Icons.co_present,
    ),
    LumioNavItem(
      label: 'Allocations',
      icon: Icons.swap_horiz_outlined,
      activeIcon: Icons.swap_horiz,
    ),
    LumioNavItem(
      label: 'Classes',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month,
    ),
    LumioNavItem(
      label: 'Messages',
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
    ),
    LumioNavItem(
      label: 'Financial & Hours',
      icon: Icons.account_balance_outlined,
      activeIcon: Icons.account_balance,
    ),
    LumioNavItem(
      label: 'Approvals',
      icon: Icons.fact_check_outlined,
      activeIcon: Icons.fact_check,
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
  ];

  Future<void> _openProvisionEmployeeDialog(UserProfile admin) async {
    AppUserRole role = AppUserRole.teacher;
    var isCreating = false;
    String? submissionError;
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final qualCtrl = TextEditingController(text: 'B.Ed / M.Sc');
    final subjectsCtrl = TextEditingController(text: 'Mathematics, English');
    final curriculaCtrl = TextEditingController(text: 'IGCSE, IB');

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Provision Employee Account'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<AppUserRole>(
                    segments: const [
                      ButtonSegment(
                        value: AppUserRole.teacher,
                        label: Text('Teacher'),
                      ),
                      ButtonSegment(
                        value: AppUserRole.admin,
                        label: Text('Administrator'),
                      ),
                    ],
                    selected: {role},
                    onSelectionChanged: (v) =>
                        setDialogState(() => role = v.first),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'Work Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: '+14155552671',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Temporary Password (min 6 chars)',
                    ),
                  ),
                  if (role == AppUserRole.teacher) ...[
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
                  if (submissionError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      submissionError!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                  ],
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
              onPressed: isCreating
                  ? null
                  : () async {
                      final phone = phoneCtrl.text.trim();
                      final normalizedPhone = phone.replaceAll(
                        RegExp(r'[\s()-]'),
                        '',
                      );
                      final error =
                          nameCtrl.text.trim().isEmpty ||
                              emailCtrl.text.trim().isEmpty ||
                              phone.isEmpty ||
                              passCtrl.text.isEmpty
                          ? 'Name, email, phone, and password are required.'
                          : passCtrl.text.length < 6
                          ? 'Password must be at least 6 characters.'
                          : !RegExp(
                              r'^\+[1-9]\d{7,14}$',
                            ).hasMatch(normalizedPhone)
                          ? 'Enter the phone number in international format, e.g. +14155552671.'
                          : null;
                      if (error != null) {
                        setDialogState(() => submissionError = error);
                        return;
                      }

                      setDialogState(() {
                        isCreating = true;
                        submissionError = null;
                      });
                      try {
                        await ref
                            .read(authRepositoryProvider)
                            .createEmployeeAccount(
                              role: role,
                              fullName: nameCtrl.text,
                              email: emailCtrl.text,
                              phone: phone,
                              password: passCtrl.text,
                              qualifications: qualCtrl.text,
                              subjects: subjectsCtrl.text
                                  .split(',')
                                  .map((e) => e.trim())
                                  .where((e) => e.isNotEmpty)
                                  .toList(),
                              curricula: curriculaCtrl.text
                                  .split(',')
                                  .map((e) => e.trim())
                                  .where((e) => e.isNotEmpty)
                                  .toList(),
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (error) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            isCreating = false;
                            submissionError =
                                'Could not create account: $error';
                          });
                        }
                      }
                    },
              child: isCreating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create Employee'),
            ),
          ],
        ),
      ),
    );

    if (created == true && mounted) {
      ref.invalidate(adminDashboardProvider(admin.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.mintGreen,
          content: Text(
            'Employee account provisioned!',
            style: TextStyle(color: AppColors.charcoal),
          ),
        ),
      );
    }
  }

  Future<void> _handleApproval(
    UserProfile admin,
    ProfileChangeRequestItem req,
    bool approve,
  ) async {
    await ref
        .read(dashboardRepositoryProvider)
        .reviewProfileChangeRequest(
          request: req,
          adminId: admin.id,
          approve: approve,
        );
    ref.invalidate(adminDashboardProvider(admin.id));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: approve ? AppColors.mintGreen : AppColors.error,
          content: Text(
            approve
                ? 'Profile update approved & applied.'
                : 'Profile update rejected.',
            style: TextStyle(
              color: approve ? AppColors.charcoal : Colors.white,
            ),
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

    final dashAsync = ref.watch(adminDashboardProvider(user.id));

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
          child: IconButton(
            tooltip: 'Provision Employee',
            onPressed: () => _openProvisionEmployeeDialog(user),
            icon: const Icon(Icons.add),
          ),
        ),
      ],
      body: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) =>
            Center(child: Text('Error loading admin data: $err')),
        data: (data) {
          switch (_selectedIndex) {
            case 0:
              return _buildOverview(context, user, data);
            case 1:
              return _buildStudentsTab(context, data);
            case 2:
              return AdminStudentAssignmentsView(admin: user);
            case 3:
              return _buildTeachersTab(context, data);
            case 4:
              return AdminAllocationsView(admin: user);
            case 5:
              return ClassScheduleView(currentUser: user);
            case 6:
              return MessagesView(
                currentUser: user,
                onConversationOpenChanged: (open) =>
                    setState(() => _messagingConversationOpen = open),
              );
            case 7:
              return AdminHourBankView(admin: user, dashData: data);
            case 8:
              return _buildApprovalsTab(context, user, data);
            case 9:
              return ClassReviewsView(currentUser: user);
            case 10:
              return NotificationsView(userId: user.id);
            case 11:
              return RulesProtocolsView(currentUser: user);
            case 12:
              return ContactSupportView(currentUser: user);
            default:
              return _buildOverview(context, user, data);
          }
        },
      ),
    );
  }

  Widget _buildOverview(
    BuildContext context,
    UserProfile admin,
    AdminDashboardData data,
  ) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminDashboardProvider(admin.id)),
      child: ListView(
        padding: ResponsiveSpacing.pagePadding(context),
        children: [
          LumioStatGrid(
            cards: [
              LumioStatCard(
                label: 'Active students',
                value: '${data.students.length}',
                subtitle: '${data.unassignedStudentsCount} unassigned',
                icon: Icons.school,
                accentColor: AppColors.lavender,
              ),
              LumioStatCard(
                label: 'Active teachers',
                value: '${data.teachers.length}',
                subtitle: 'Company-provisioned',
                icon: Icons.co_present,
                accentColor: AppColors.mintGreen,
              ),
              LumioStatCard(
                label: 'Completed hours',
                value: '${data.totalCompletedHours.toStringAsFixed(1)}h',
                subtitle:
                    '${data.monthlyCompletedHours.toStringAsFixed(1)}h this month',
                icon: Icons.timer_outlined,
                accentColor: AppColors.info,
              ),
              LumioStatCard(
                label: 'Pending approvals',
                value: '${data.pendingProfileRequests.length}',
                subtitle: 'Teacher profile requests',
                icon: Icons.fact_check,
                accentColor: AppColors.orange,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: () => _openProvisionEmployeeDialog(admin),
              icon: const Icon(Icons.person_add, size: 18),
              label: const Text('Provision Employee'),
            ),
          ),
          if (!kIsWeb) ...[
            SizedBox(height: ResponsiveSpacing.section(context, 32)),
            LumioModuleGrid(
              destinations: _navItems,
              notificationCount: ref.watch(
                unreadNotificationsCountProvider(admin.id),
              ),
              onSelected: (index) => setState(() => _selectedIndex = index),
            ),
          ],
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          ClassScheduleView(currentUser: admin, embedded: true),
          SizedBox(height: ResponsiveSpacing.section(context, 24)),
          Text(
            'Pending Teacher Profile Approvals',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          if (data.pendingProfileRequests.isEmpty)
            const LumioEmptyState(
              icon: Icons.verified_outlined,
              title: 'All caught up!',
              message: 'No pending teacher profile-change requests right now.',
            )
          else
            ...data.pendingProfileRequests.map(
              (req) => _buildApprovalCard(context, admin, req),
            ),
        ],
      ),
    );
  }

  Widget _buildApprovalCard(
    BuildContext context,
    UserProfile admin,
    ProfileChangeRequestItem req,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${req.teacherName} requested profile updates',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Name: ${req.requestedFullName ?? '-'} • Phone: ${req.requestedPhone ?? '-'}',
            ),
            Text('Qualifications: ${req.requestedQualifications ?? '-'}'),
            Text('Subjects: ${req.requestedSubjects.join(', ')}'),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => _handleApproval(admin, req, false),
                  child: const Text('Reject'),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () => _handleApproval(admin, req, true),
                  child: const Text('Approve & Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentsTab(BuildContext context, AdminDashboardData data) {
    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Text(
          'All Students (${data.students.length})',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (data.students.isEmpty)
          const LumioEmptyState(
            icon: Icons.school_outlined,
            title: 'No registered students yet',
            message:
                'Students and parents can sign up or link accounts from the auth and parent portals.',
          )
        else
          ...data.students.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.lavender,
                  child: Text(
                    s.profile.fullName[0].toUpperCase(),
                    style: const TextStyle(color: AppColors.charcoal),
                  ),
                ),
                title: Text(s.profile.fullName),
                subtitle: Text(
                  '${s.grade} • ${s.curriculum} • ${s.profile.email}',
                ),
                trailing: Chip(
                  label: Text('${s.hourBankBalance.toStringAsFixed(1)}h'),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTeachersTab(BuildContext context, AdminDashboardData data) {
    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Text(
          'All Teachers (${data.teachers.length})',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        ...data.teachers.map(
          (t) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.mintGreen,
                child: Text(
                  t.fullName[0].toUpperCase(),
                  style: const TextStyle(color: AppColors.charcoal),
                ),
              ),
              title: Text(t.fullName),
              subtitle: Text('${t.email} • ${t.phone ?? 'No phone'}'),
              trailing: Chip(label: Text(t.isActive ? 'ACTIVE' : 'INACTIVE')),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildApprovalsTab(
    BuildContext context,
    UserProfile admin,
    AdminDashboardData data,
  ) {
    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Text(
          'Approval Center',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (data.pendingProfileRequests.isEmpty)
          const LumioEmptyState(
            icon: Icons.fact_check_outlined,
            title: 'No pending approvals',
            message:
                'Teacher profile and availability requests appear here for administrative review.',
          )
        else
          ...data.pendingProfileRequests.map(
            (req) => _buildApprovalCard(context, admin, req),
          ),
      ],
    );
  }
}

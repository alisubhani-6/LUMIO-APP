import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../shared/models/user_profile.dart';
import '../data/dashboard_repository.dart';
import '../../operations/data/operations_repository.dart';

class AdminStudentAssignmentsView extends ConsumerWidget {
  final UserProfile admin;

  const AdminStudentAssignmentsView({super.key, required this.admin});

  void _invalidateStudentData(WidgetRef ref) {
    ref.invalidate(adminStudentAssignmentsProvider(admin.id));
    ref.invalidate(adminDashboardProvider(admin.id));
    ref.invalidate(allocationsProvider(admin.id));
    ref.invalidate(
      hourBankLedgerProvider((studentId: null, adminId: admin.id)),
    );
    ref.invalidate(
      managedClassesProvider((
        teacherId: null,
        studentId: null,
        parentId: null,
        adminId: admin.id,
      )),
    );
  }

  Future<void> _refreshAssignments(BuildContext context, WidgetRef ref) async {
    ref.invalidate(adminStudentAssignmentsProvider(admin.id));
    try {
      await ref.read(adminStudentAssignmentsProvider(admin.id).future);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not refresh student lists: $error')),
        );
      }
    }
  }

  Future<void> _acceptStudent(
    BuildContext context,
    WidgetRef ref,
    StudentSummary student,
  ) async {
    try {
      await ref
          .read(dashboardRepositoryProvider)
          .acceptStudent(studentId: student.profile.id, adminId: admin.id);
      if (!context.mounted) return;
      _invalidateStudentData(ref);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${student.profile.fullName} added to your students.'),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not accept student: $error')),
        );
      }
    }
  }

  Future<void> _dropStudent(
    BuildContext context,
    WidgetRef ref,
    StudentSummary student,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Drop this student?'),
        content: Text(
          '${student.profile.fullName} will be released from your admin roster '
          'and returned to the waiting list, where another admin can accept them. '
          'Existing teacher allocations and class history will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Drop student'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    try {
      await ref
          .read(dashboardRepositoryProvider)
          .dropStudent(studentId: student.profile.id, adminId: admin.id);
      if (!context.mounted) return;
      _invalidateStudentData(ref);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${student.profile.fullName} returned to the waiting list.',
          ),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not drop student: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignments = ref.watch(adminStudentAssignmentsProvider(admin.id));

    return assignments.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: ResponsiveSpacing.pagePadding(context),
          child: Text('Unable to load student assignments: $error'),
        ),
      ),
      data: (data) => RefreshIndicator(
        onRefresh: () => _refreshAssignments(context, ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: ResponsiveSpacing.pagePadding(context),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pick Students',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh student lists',
                  onPressed: () => _refreshAssignments(context, ref),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Accept unassigned students into your admin roster. Students '
              'assigned to another admin will not appear in the waiting list. '
              'Refresh after another admin releases a student.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (data.skippedInvalidProfiles > 0) ...[
              const SizedBox(height: 12),
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    '${data.skippedInvalidProfiles} student profile record(s) '
                    'were skipped because the linked account is not marked '
                    'with the student role. Check profiles.role and '
                    'student_profiles.user_id for those records.',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            _sectionHeading(
              context,
              'Waiting for an admin',
              data.waiting.length,
            ),
            const SizedBox(height: 8),
            if (data.waiting.isEmpty)
              const _EmptyAssignmentSection(
                message: 'There are no unassigned students waiting right now.',
              )
            else
              ...data.waiting.map(
                (student) => _StudentAssignmentCard(
                  student: student,
                  action: FilledButton.icon(
                    onPressed: () => _acceptStudent(context, ref, student),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Accept'),
                  ),
                ),
              ),
            const SizedBox(height: 28),
            _sectionHeading(context, 'Your students', data.assigned.length),
            const SizedBox(height: 8),
            if (data.assigned.isEmpty)
              const _EmptyAssignmentSection(
                message: 'You have not accepted any students yet.',
              )
            else
              ...data.assigned.map(
                (student) => _StudentAssignmentCard(
                  student: student,
                  action: OutlinedButton.icon(
                    onPressed: () => _dropStudent(context, ref, student),
                    icon: const Icon(Icons.person_remove_outlined),
                    label: const Text('Drop'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading(BuildContext context, String title, int count) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        Chip(label: Text('$count')),
      ],
    );
  }
}

class _StudentAssignmentCard extends StatelessWidget {
  final StudentSummary student;
  final Widget action;

  const _StudentAssignmentCard({required this.student, required this.action});

  @override
  Widget build(BuildContext context) {
    final profile = student.profile;
    final details = [
      if (student.grade != 'Not set') student.grade,
      if (student.curriculum != 'Not set') student.curriculum,
    ].join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(child: Icon(Icons.school_outlined)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (profile.email.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(profile.email),
                      ],
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(details),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ),
      ),
    );
  }
}

class _EmptyAssignmentSection extends StatelessWidget {
  final String message;

  const _EmptyAssignmentSection({required this.message});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: Text(message)),
    );
  }
}

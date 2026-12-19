import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../data/operations_repository.dart';

class AdminAllocationsView extends ConsumerWidget {
  final UserProfile admin;

  const AdminAllocationsView({super.key, required this.admin});

  Future<void> _openAssignDialog(BuildContext context, WidgetRef ref) async {
    late final AdminDashboardData allocationData;
    try {
      allocationData = await ref
          .read(dashboardRepositoryProvider)
          .fetchAdminDashboard(admin.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to refresh allocation choices: $error'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;

    if (allocationData.teachers.isEmpty || allocationData.students.isEmpty) {
      final message = switch ((
        allocationData.teachers.isEmpty,
        allocationData.students.isEmpty,
      )) {
        (true, true) =>
          'No teachers or students are available. Create a teacher and student account first.',
        (true, false) =>
          'No teachers are available. Provision a teacher account first.',
        (false, true) =>
          'No student accounts are available yet. Create a student account first.',
        (false, false) => '',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    String selectedTeacherId = allocationData.teachers.first.id;
    String selectedStudentId = allocationData.students.first.profile.id;
    bool consentConfirmed = false;
    final subjectCtrl = TextEditingController(text: 'Mathematics');

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Allocate Teacher to Student'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedTeacherId,
                  decoration: const InputDecoration(labelText: 'Teacher'),
                  items: allocationData.teachers
                      .map(
                        (t) => DropdownMenuItem(
                          value: t.id,
                          child: Text(t.fullName),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedTeacherId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedStudentId,
                  decoration: const InputDecoration(labelText: 'Student'),
                  items: allocationData.students
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.profile.id,
                          child: Text('${s.profile.fullName} (${s.grade})'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedStudentId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: subjectCtrl,
                  decoration: const InputDecoration(labelText: 'Subject'),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: consentConfirmed,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'I confirm the required allocation consent has been obtained.',
                  ),
                  onChanged: (value) =>
                      setDialogState(() => consentConfirmed = value ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: consentConfirmed
                  ? () async {
                      try {
                        await ref
                            .read(operationsRepositoryProvider)
                            .createAllocation(
                              teacherId: selectedTeacherId,
                              studentId: selectedStudentId,
                              subject: subjectCtrl.text.trim().isEmpty
                                  ? 'General'
                                  : subjectCtrl.text,
                              adminId: admin.id,
                              consentConfirmed: consentConfirmed,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(
                            ctx,
                          ).showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    }
                  : null,
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );

    if (created == true) {
      ref.invalidate(allocationsProvider(admin.id));
      ref.invalidate(adminDashboardProvider(admin.id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allocAsync = ref.watch(allocationsProvider(admin.id));
    final allocationButton = ElevatedButton.icon(
      onPressed: () => _openAssignDialog(context, ref),
      icon: const Icon(Icons.add_link, size: 18),
      label: const Text('New Allocation'),
    );

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final title = Text(
              'Student–Teacher Allocations',
              style: Theme.of(context).textTheme.headlineMedium,
            );
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title,
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: allocationButton,
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 12),
                allocationButton,
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        allocAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error loading allocations: $e'),
          data: (allocations) {
            if (allocations.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.swap_horiz,
                title: 'No active allocations yet',
                message:
                    'Assign a teacher to a student to unlock class scheduling between them.',
              );
            }
            return Column(
              children: allocations.map((a) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.lavender,
                      child: Icon(Icons.link, color: AppColors.charcoal),
                    ),
                    title: Text('${a.teacherName}  →  ${a.studentName}'),
                    subtitle: Text('Subject: ${a.subject}'),
                    trailing: TextButton.icon(
                      icon: const Icon(Icons.link_off, color: AppColors.error),
                      label: const Text(
                        'Unassign',
                        style: TextStyle(color: AppColors.error),
                      ),
                      onPressed: () async {
                        try {
                          await ref
                              .read(operationsRepositoryProvider)
                              .deactivateAllocation(a.id);
                          ref.invalidate(allocationsProvider(admin.id));
                          ref.invalidate(adminDashboardProvider(admin.id));
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text('$e')));
                          }
                        }
                      },
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

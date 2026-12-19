import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../data/engagement_repository.dart';

class RulesProtocolsView extends ConsumerWidget {
  final UserProfile currentUser;

  const RulesProtocolsView({super.key, required this.currentUser});

  bool get _isAdmin => currentUser.role == AppUserRole.admin;

  Future<void> _addRule(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    final categoryController = TextEditingController(text: 'General');
    final bodyController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add academy rule'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Rule title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bodyController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Policy details',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (titleController.text.trim().isEmpty ||
                  bodyController.text.trim().isEmpty) {
                return;
              }
              await ref
                  .read(engagementRepositoryProvider)
                  .addRule(
                    title: titleController.text,
                    category: categoryController.text,
                    body: bodyController.text,
                    adminId: currentUser.id,
                  );
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Publish rule'),
          ),
        ],
      ),
    );

    if (saved == true) {
      ref.invalidate(platformRulesProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(platformRulesProvider);

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 12,
          spacing: 12,
          children: [
            SizedBox(
              width: 280,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rules & Protocols',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Academy guidance and policies for the Lumio community.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            if (_isAdmin)
              ElevatedButton.icon(
                onPressed: () => _addRule(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Rule'),
              ),
          ],
        ),
        SizedBox(height: ResponsiveSpacing.section(context, 20)),
        rulesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Text('Could not load rules: $error'),
          data: (rules) {
            if (rules.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.gavel_outlined,
                title: 'No rules published',
                message: 'Academy guidelines and policies will appear here.',
              );
            }

            return Column(
              children: rules
                  .map(
                    (rule) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.lavender.withValues(
                                      alpha: 0.3,
                                    ),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: const Icon(Icons.policy_outlined),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rule.category,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.labelSmall,
                                      ),
                                      Text(
                                        rule.title,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                if (_isAdmin)
                                  IconButton(
                                    tooltip: 'Delete rule',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.error,
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(engagementRepositoryProvider)
                                          .deleteRule(rule.id);
                                      ref.invalidate(platformRulesProvider);
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(rule.body),
                            const SizedBox(height: 10),
                            Text(
                              'Updated ${DateFormat('MMM d, yyyy').format(rule.createdAt)}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

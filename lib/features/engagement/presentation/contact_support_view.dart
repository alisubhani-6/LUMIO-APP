import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../data/engagement_repository.dart';

class ContactSupportView extends ConsumerWidget {
  final UserProfile currentUser;

  const ContactSupportView({super.key, required this.currentUser});

  bool get _isAdmin => currentUser.role == AppUserRole.admin;

  Future<void> _createTicket(BuildContext context, WidgetRef ref) async {
    var category = 'Scheduling';
    final subjectController = TextEditingController();
    final descriptionController = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Contact support'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Scheduling',
                        child: Text('Scheduling'),
                      ),
                      DropdownMenuItem(
                        value: 'Hour Bank',
                        child: Text('Hour Bank / Billing'),
                      ),
                      DropdownMenuItem(
                        value: 'Technical',
                        child: Text('Technical / Zoom'),
                      ),
                      DropdownMenuItem(
                        value: 'General',
                        child: Text('General inquiry'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => category = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subjectController,
                    decoration: const InputDecoration(labelText: 'Subject'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descriptionController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'How can we help?',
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
                if (subjectController.text.trim().isEmpty ||
                    descriptionController.text.trim().isEmpty) {
                  return;
                }
                await ref
                    .read(engagementRepositoryProvider)
                    .createTicket(
                      userId: currentUser.id,
                      category: category,
                      subject: subjectController.text,
                      description: descriptionController.text,
                    );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Submit request'),
            ),
          ],
        ),
      ),
    );

    if (created == true) {
      ref.invalidate(
        supportTicketsProvider((userId: currentUser.id, isAdmin: _isAdmin)),
      );
    }
  }

  Future<void> _respondToTicket(
    BuildContext context,
    WidgetRef ref,
    SupportTicketItem ticket,
  ) async {
    var status = ticket.status;
    final responseController = TextEditingController(
      text: ticket.adminResponse ?? '',
    );

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Update ${ticket.subject}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: const [
                      DropdownMenuItem(value: 'open', child: Text('Open')),
                      DropdownMenuItem(
                        value: 'in_progress',
                        child: Text('In progress'),
                      ),
                      DropdownMenuItem(
                        value: 'resolved',
                        child: Text('Resolved'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => status = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: responseController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Response to user',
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
                await ref
                    .read(engagementRepositoryProvider)
                    .updateTicket(
                      ticket: ticket,
                      status: status,
                      adminResponse: responseController.text,
                      adminId: currentUser.id,
                    );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save update'),
            ),
          ],
        ),
      ),
    );

    if (updated == true) {
      ref.invalidate(
        supportTicketsProvider((userId: currentUser.id, isAdmin: _isAdmin)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(
      supportTicketsProvider((userId: currentUser.id, isAdmin: _isAdmin)),
    );

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 280,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isAdmin ? 'Support inbox' : 'Contact support',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isAdmin
                        ? 'Review requests and keep users informed.'
                        : 'Send a request and follow its status here.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            if (!_isAdmin)
              ElevatedButton.icon(
                onPressed: () => _createTicket(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New request'),
              ),
          ],
        ),
        SizedBox(height: ResponsiveSpacing.section(context, 20)),
        ticketsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Text('Could not load support requests: $error'),
          data: (tickets) {
            if (tickets.isEmpty) {
              return LumioEmptyState(
                icon: Icons.support_agent_outlined,
                title: _isAdmin ? 'Inbox is clear' : 'No support requests yet',
                message: _isAdmin
                    ? 'New requests from the Lumio community will appear here.'
                    : 'Create a request whenever you need help with scheduling, billing, or technical issues.',
                actionLabel: _isAdmin ? null : 'Contact support',
                onAction: _isAdmin ? null : () => _createTicket(context, ref),
              );
            }

            return Column(
              children: tickets
                  .map(
                    (ticket) => _SupportTicketCard(
                      ticket: ticket,
                      isAdmin: _isAdmin,
                      onRespond: () => _respondToTicket(context, ref, ticket),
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

class _SupportTicketCard extends StatelessWidget {
  final SupportTicketItem ticket;
  final bool isAdmin;
  final VoidCallback onRespond;

  const _SupportTicketCard({
    required this.ticket,
    required this.isAdmin,
    required this.onRespond,
  });

  Color get _statusColor {
    return switch (ticket.status) {
      'resolved' => AppColors.mintGreen,
      'in_progress' => AppColors.warning,
      _ => AppColors.orange,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 260,
                  child: Text(
                    ticket.subject,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  backgroundColor: _statusColor.withValues(alpha: 0.25),
                  label: Text(ticket.status.replaceAll('_', ' ').toUpperCase()),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${ticket.category} • ${isAdmin ? 'From ${ticket.userName}' : 'Submitted'} • '
              '${DateFormat('MMM d, yyyy').format(ticket.createdAt)}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 10),
            Text(ticket.description),
            if (ticket.adminResponse?.isNotEmpty ?? false) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.mintGreen.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('Lumio response: ${ticket.adminResponse}'),
              ),
            ],
            if (isAdmin) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: onRespond,
                  icon: const Icon(Icons.reply, size: 18),
                  label: const Text('Respond / update'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

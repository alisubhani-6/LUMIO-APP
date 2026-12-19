import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../data/operations_repository.dart';

class AdminHourBankView extends ConsumerWidget {
  final UserProfile admin;
  final AdminDashboardData dashData;

  const AdminHourBankView({
    super.key,
    required this.admin,
    required this.dashData,
  });

  Future<void> _openTopUpDialog(
    BuildContext context,
    WidgetRef ref,
    StudentSummary student,
  ) async {
    final hoursCtrl = TextEditingController(text: '10');
    final noteCtrl = TextEditingController(text: 'Monthly package top-up');

    final done = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update Hour Bank • ${student.profile.fullName}'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Current balance: ${student.hourBankBalance.toStringAsFixed(1)} hours. Use positive numbers to top up or negative numbers for manual adjustments.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hoursCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Hours (+/-)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ledger Note / Reference',
                ),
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
            onPressed: () async {
              final hours = double.tryParse(hoursCtrl.text.trim());
              if (hours == null || hours == 0) return;
              try {
                await ref
                    .read(operationsRepositoryProvider)
                    .topUpStudentHours(
                      studentId: student.profile.id,
                      hours: hours,
                      note: noteCtrl.text,
                      adminId: admin.id,
                    );
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(
                    ctx,
                  ).showSnackBar(SnackBar(content: Text('$e')));
                }
              }
            },
            child: const Text('Apply Update'),
          ),
        ],
      ),
    );

    if (done == true) {
      ref.invalidate(adminDashboardProvider(admin.id));
      ref.invalidate(
        hourBankLedgerProvider((studentId: null, adminId: admin.id)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledgerAsync = ref.watch(
      hourBankLedgerProvider((studentId: null, adminId: admin.id)),
    );

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Text(
          'Student Hour-Bank Balances',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (dashData.students.isEmpty)
          const LumioEmptyState(
            icon: Icons.account_balance_wallet_outlined,
            title: 'No students registered yet',
            message:
                'Student hour-bank balances will appear here once students register.',
          )
        else
          ...dashData.students.map((s) {
            final lowBalance = s.hourBankBalance < 2;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: lowBalance
                      ? AppColors.warning.withValues(alpha: 0.3)
                      : AppColors.mintGreen.withValues(alpha: 0.4),
                  child: const Icon(
                    Icons.timer_outlined,
                    color: AppColors.charcoal,
                  ),
                ),
                title: Text(s.profile.fullName),
                subtitle: Text('${s.grade} • ${s.curriculum}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Chip(
                      backgroundColor: lowBalance
                          ? AppColors.warning.withValues(alpha: 0.25)
                          : AppColors.mintGreen.withValues(alpha: 0.25),
                      label: Text('${s.hourBankBalance.toStringAsFixed(1)}h'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => _openTopUpDialog(context, ref, s),
                      child: const Text('Top Up'),
                    ),
                  ],
                ),
              ),
            );
          }),
        SizedBox(height: ResponsiveSpacing.section(context, 28)),
        Text(
          'Hour-Bank Transaction Ledger',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        ledgerAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error loading ledger: $e'),
          data: (txns) {
            if (txns.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No ledger entries yet',
                message:
                    'Top-ups and post-completion class deductions are logged here automatically.',
              );
            }
            return Column(
              children: txns.map((t) {
                final isCredit = t.amountHours > 0;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                      color: isCredit ? AppColors.mintGreen : AppColors.orange,
                    ),
                    title: Text(
                      '${t.studentName} • ${t.note ?? t.transactionType}',
                    ),
                    subtitle: Text(
                      '${t.transactionType.replaceAll('_', ' ').toUpperCase()} • ${DateFormat('MMM d, yyyy h:mm a').format(t.createdAt)}',
                    ),
                    trailing: Text(
                      '${isCredit ? '+' : ''}${t.amountHours.toStringAsFixed(1)}h',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isCredit
                            ? Colors.green.shade700
                            : AppColors.error,
                      ),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../data/operations_repository.dart';

class TeacherAvailabilityView extends ConsumerWidget {
  final String teacherId;
  const TeacherAvailabilityView({super.key, required this.teacherId});

  static const _days = [
    (1, 'Monday'),
    (2, 'Tuesday'),
    (3, 'Wednesday'),
    (4, 'Thursday'),
    (5, 'Friday'),
    (6, 'Saturday'),
    (7, 'Sunday'),
  ];

  String _formatTimeOfDay(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _openAddSlotDialog(BuildContext context, WidgetRef ref) async {
    int selectedDay = 1;
    TimeOfDay start = const TimeOfDay(hour: 15, minute: 0);
    TimeOfDay end = const TimeOfDay(hour: 18, minute: 0);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Weekly Availability Slot'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedDay,
                  decoration: const InputDecoration(labelText: 'Day of Week'),
                  items: _days
                      .map(
                        (d) => DropdownMenuItem(value: d.$1, child: Text(d.$2)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedDay = v);
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time),
                        label: Text('Start: ${_formatTimeOfDay(start)}'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: start,
                          );
                          if (picked != null) {
                            setDialogState(() => start = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time),
                        label: Text('End: ${_formatTimeOfDay(end)}'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: end,
                          );
                          if (picked != null) {
                            setDialogState(() => end = picked);
                          }
                        },
                      ),
                    ),
                  ],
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
                try {
                  await ref
                      .read(operationsRepositoryProvider)
                      .addAvailabilitySlot(
                        teacherId: teacherId,
                        dayOfWeek: selectedDay,
                        startTime: _formatTimeOfDay(start),
                        endTime: _formatTimeOfDay(end),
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
              child: const Text('Save Slot'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      ref.invalidate(teacherAvailabilityProvider(teacherId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slotsAsync = ref.watch(teacherAvailabilityProvider(teacherId));

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final title = Text(
              'Weekly Teaching Availability',
              style: Theme.of(context).textTheme.headlineMedium,
            );
            final addButton = ElevatedButton.icon(
              onPressed: () => _openAddSlotDialog(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Slot'),
            );

            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerRight, child: addButton),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 16),
                addButton,
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        slotsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error loading availability: $e'),
          data: (slots) {
            if (slots.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.schedule_outlined,
                title: 'No weekly availability set',
                message:
                    'Add your recurring weekly teaching windows so admins and students know when you are available.',
              );
            }
            return Column(
              children: slots.map((slot) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.mintGreen,
                      child: Icon(
                        Icons.event_available,
                        color: AppColors.charcoal,
                      ),
                    ),
                    title: Text(slot.dayLabel),
                    subtitle: Text('${slot.startTime} – ${slot.endTime}'),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.error,
                      ),
                      onPressed: () async {
                        await ref
                            .read(operationsRepositoryProvider)
                            .deleteAvailabilitySlot(slot.id);
                        ref.invalidate(teacherAvailabilityProvider(teacherId));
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

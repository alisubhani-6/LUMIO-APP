import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../data/operations_repository.dart';

enum _ClassStatusFilter { upcoming, completed, updated, cancelled }

class ClassScheduleView extends ConsumerWidget {
  final UserProfile currentUser;
  final String? filterTeacherId;
  final String? filterStudentId;
  final bool? canManage;
  final bool embedded;

  const ClassScheduleView({
    super.key,
    required this.currentUser,
    this.filterTeacherId,
    this.filterStudentId,
    this.canManage,
    this.embedded = false,
  });

  bool get _canManage =>
      canManage ??
      (currentUser.role == AppUserRole.admin ||
          currentUser.role == AppUserRole.teacher);

  bool get _canSchedule =>
      _canManage || currentUser.role == AppUserRole.student;

  ({String? teacherId, String? studentId, String? parentId, String? adminId})
  get _classFilter => (
    teacherId:
        filterTeacherId ??
        (currentUser.role == AppUserRole.teacher ? currentUser.id : null),
    studentId:
        filterStudentId ??
        (currentUser.role == AppUserRole.student ? currentUser.id : null),
    parentId: currentUser.role == AppUserRole.parent ? currentUser.id : null,
    adminId: currentUser.role == AppUserRole.admin ? currentUser.id : null,
  );

  void _refreshAll(WidgetRef ref) {
    ref.invalidate(managedClassesProvider(_classFilter));
    if (currentUser.role == AppUserRole.admin) {
      ref.invalidate(adminDashboardProvider(currentUser.id));
    } else if (currentUser.role == AppUserRole.teacher) {
      ref.invalidate(teacherDashboardProvider(currentUser.id));
    } else if (currentUser.role == AppUserRole.student) {
      ref.invalidate(studentDashboardProvider(currentUser.id));
    }
    ref.invalidate(
      hourBankLedgerProvider((
        studentId: null,
        adminId: currentUser.role == AppUserRole.admin ? currentUser.id : null,
      )),
    );
  }

  Future<void> showScheduleDialog(BuildContext context, WidgetRef ref) async {
    late final List<AllocationItem> allocations;
    try {
      allocations = await ref
          .read(operationsRepositoryProvider)
          .fetchAllocations(
            teacherId:
                filterTeacherId ??
                (currentUser.role == AppUserRole.teacher
                    ? currentUser.id
                    : null),
            studentId:
                filterStudentId ??
                (currentUser.role == AppUserRole.student
                    ? currentUser.id
                    : null),
            adminId: currentUser.role == AppUserRole.admin
                ? currentUser.id
                : null,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to load allocations: $e')),
        );
      }
      return;
    }

    if (!context.mounted) return;
    if (allocations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No active teacher assignments are available for scheduling.',
          ),
        ),
      );
      return;
    }

    AllocationItem selectedAlloc = allocations.first;
    List<AvailabilitySlot> availabilitySlots = [];
    try {
      availabilitySlots = await ref
          .read(operationsRepositoryProvider)
          .fetchTeacherAvailability(selectedAlloc.teacherId);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to load teacher availability: $e')),
        );
      }
    }
    if (!context.mounted) return;

    DateTime pickedDate =
        _findNextInScheduleStart(availabilitySlots, 1, DateTime.now()) ??
        DateTime.now().add(const Duration(hours: 2));
    TimeOfDay pickedTime = TimeOfDay.fromDateTime(pickedDate);
    double duration = 1.0;
    bool consentConfirmed = false;
    bool availabilityLoading = false;
    var schedulingMode = ClassSchedulingMode.inSchedule;
    final zoomCtrl = TextEditingController();

    final scheduled = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Schedule Class Session'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedAlloc.id,
                    decoration: InputDecoration(
                      labelText: currentUser.role == AppUserRole.student
                          ? 'Assigned teacher'
                          : 'Allocation (Teacher → Student)',
                    ),
                    items: allocations
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text(
                              currentUser.role == AppUserRole.student
                                  ? '${a.teacherName} (${a.subject})'
                                  : '${a.teacherName} → ${a.studentName} (${a.subject})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      final allocation = allocations.firstWhere(
                        (a) => a.id == id,
                      );
                      setDialogState(() {
                        selectedAlloc = allocation;
                        availabilityLoading = true;
                        availabilitySlots = [];
                      });
                      ref
                          .read(operationsRepositoryProvider)
                          .fetchTeacherAvailability(allocation.teacherId)
                          .then((slots) {
                            if (!ctx.mounted) return;
                            setDialogState(() {
                              availabilitySlots = slots;
                              availabilityLoading = false;
                              if (schedulingMode ==
                                  ClassSchedulingMode.inSchedule) {
                                final nextStart = _findNextInScheduleStart(
                                  slots,
                                  duration,
                                  DateTime.now(),
                                );
                                if (nextStart != null) {
                                  pickedDate = DateUtils.dateOnly(nextStart);
                                  pickedTime = TimeOfDay.fromDateTime(
                                    nextStart,
                                  );
                                }
                              }
                            });
                          })
                          .catchError((Object error) {
                            if (!ctx.mounted) return;
                            setDialogState(() {
                              availabilityLoading = false;
                              availabilitySlots = [];
                            });
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Unable to load teacher availability: $error',
                                ),
                              ),
                            );
                          });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (currentUser.role == AppUserRole.teacher)
                    SegmentedButton<ClassSchedulingMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ClassSchedulingMode.inSchedule,
                          label: Text('In schedule'),
                        ),
                        ButtonSegment(
                          value: ClassSchedulingMode.adHoc,
                          label: Text('Ad hoc'),
                        ),
                      ],
                      selected: {schedulingMode},
                      onSelectionChanged: (selection) {
                        final mode = selection.first;
                        setDialogState(() {
                          schedulingMode = mode;
                          if (mode == ClassSchedulingMode.inSchedule) {
                            final availableTimes = _inScheduleTimes(
                              availabilitySlots,
                              pickedDate,
                              duration,
                            );
                            if (availableTimes.isEmpty) {
                              final nextStart = _findNextInScheduleStart(
                                availabilitySlots,
                                duration,
                                DateTime.now(),
                              );
                              if (nextStart != null) {
                                pickedDate = DateUtils.dateOnly(nextStart);
                                pickedTime = TimeOfDay.fromDateTime(nextStart);
                              }
                            } else if (!availableTimes.contains(
                              pickedTime.hour * 60 + pickedTime.minute,
                            )) {
                              pickedTime = TimeOfDay(
                                hour: availableTimes.first ~/ 60,
                                minute: availableTimes.first % 60,
                              );
                            }
                          }
                        });
                      },
                    )
                  else
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        avatar: Icon(Icons.schedule, size: 18),
                        label: Text('In schedule'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    schedulingMode == ClassSchedulingMode.inSchedule
                        ? 'Choose a working day and time from the teacher’s availability.'
                        : 'Ad hoc classes may be set at any future time.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  _buildScheduleDateTimeControls(
                    dialogContext: ctx,
                    availabilityKey: selectedAlloc.id,
                    pickedDate: pickedDate,
                    pickedTime: pickedTime,
                    duration: duration,
                    schedulingMode: schedulingMode,
                    availabilitySlots: availabilitySlots,
                    availabilityLoading: availabilityLoading,
                    setDialogState: setDialogState,
                    onDatePicked: (value) => pickedDate = value,
                    onTimePicked: (value) => pickedTime = value,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<double>(
                    isExpanded: true,
                    initialValue: duration,
                    decoration: const InputDecoration(labelText: 'Duration'),
                    items: const [
                      DropdownMenuItem(
                        value: 0.5,
                        child: Text('30 minutes (0.5h)'),
                      ),
                      DropdownMenuItem(
                        value: 1.0,
                        child: Text('1 hour (1.0h)'),
                      ),
                      DropdownMenuItem(
                        value: 1.5,
                        child: Text('1.5 hours (1.5h)'),
                      ),
                      DropdownMenuItem(
                        value: 2.0,
                        child: Text('2 hours (2.0h)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setDialogState(() {
                        duration = v;
                        if (schedulingMode == ClassSchedulingMode.inSchedule) {
                          final availableTimes = _inScheduleTimes(
                            availabilitySlots,
                            pickedDate,
                            duration,
                          );
                          if (availableTimes.isEmpty) {
                            final nextStart = _findNextInScheduleStart(
                              availabilitySlots,
                              duration,
                              DateTime.now(),
                            );
                            if (nextStart != null) {
                              pickedDate = DateUtils.dateOnly(nextStart);
                              pickedTime = TimeOfDay.fromDateTime(nextStart);
                            }
                          } else if (!availableTimes.contains(
                            pickedTime.hour * 60 + pickedTime.minute,
                          )) {
                            pickedTime = TimeOfDay(
                              hour: availableTimes.first ~/ 60,
                              minute: availableTimes.first % 60,
                            );
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: zoomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Meeting Link (optional)',
                      hintText: 'Paste the meeting link if available',
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: consentConfirmed,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      currentUser.role == AppUserRole.student
                          ? 'I agree to this class time.'
                          : 'I confirm the student has agreed to this class time.',
                    ),
                    onChanged: (value) =>
                        setDialogState(() => consentConfirmed = value ?? false),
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
              onPressed:
                  consentConfirmed &&
                      !availabilityLoading &&
                      DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                        pickedTime.hour,
                        pickedTime.minute,
                      ).isAfter(DateTime.now()) &&
                      (schedulingMode == ClassSchedulingMode.adHoc ||
                          _inScheduleTimes(
                            availabilitySlots,
                            pickedDate,
                            duration,
                          ).contains(pickedTime.hour * 60 + pickedTime.minute))
                  ? () async {
                      final startLocal = DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                        pickedTime.hour,
                        pickedTime.minute,
                      );
                      try {
                        await ref
                            .read(operationsRepositoryProvider)
                            .scheduleClass(
                              teacherId: selectedAlloc.teacherId,
                              studentId: selectedAlloc.studentId,
                              subject: selectedAlloc.subject,
                              actorId: currentUser.id,
                              actorRole: currentUser.role,
                              schedulingMode: schedulingMode,
                              startLocal: startLocal,
                              durationHours: duration,
                              zoomLink: zoomCtrl.text,
                              studentConsentConfirmed: consentConfirmed,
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
              child: const Text('Schedule'),
            ),
          ],
        ),
      ),
    );

    if (scheduled == true) _refreshAll(ref);
  }

  List<int> _inScheduleTimes(
    List<AvailabilitySlot> slots,
    DateTime date,
    double durationHours,
  ) {
    final durationMinutes = (durationHours * 60).round();
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(date, now);
    final times = <int>{};
    for (final slot in slots) {
      if (!slot.isAvailable || slot.dayOfWeek != date.weekday) continue;
      final startMinute = _minutesFromTime(slot.startTime);
      final endMinute = _minutesFromTime(slot.endTime);
      for (
        var minute = startMinute;
        minute + durationMinutes <= endMinute;
        minute += 30
      ) {
        if (!isToday || minute > now.hour * 60 + now.minute) {
          times.add(minute);
        }
      }
    }
    return times.toList()..sort();
  }

  int _minutesFromTime(String value) {
    final parts = value.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  DateTime? _findNextInScheduleStart(
    List<AvailabilitySlot> slots,
    double durationHours,
    DateTime from,
  ) {
    final firstDay = DateUtils.dateOnly(from);
    for (var offset = 0; offset <= 180; offset++) {
      final day = firstDay.add(Duration(days: offset));
      final times = _inScheduleTimes(slots, day, durationHours);
      if (times.isNotEmpty) {
        return DateTime(
          day.year,
          day.month,
          day.day,
          times.first ~/ 60,
          times.first % 60,
        );
      }
    }
    return null;
  }

  Widget _buildScheduleDateTimeControls({
    required BuildContext dialogContext,
    required String availabilityKey,
    required DateTime pickedDate,
    required TimeOfDay pickedTime,
    required double duration,
    required ClassSchedulingMode schedulingMode,
    required List<AvailabilitySlot> availabilitySlots,
    required bool availabilityLoading,
    required StateSetter setDialogState,
    required ValueChanged<DateTime> onDatePicked,
    required ValueChanged<TimeOfDay> onTimePicked,
  }) {
    final inSchedule = schedulingMode == ClassSchedulingMode.inSchedule;
    final availableTimes = inSchedule
        ? _inScheduleTimes(availabilitySlots, pickedDate, duration)
        : const <int>[];
    final dateButton = OutlinedButton.icon(
      icon: const Icon(Icons.calendar_today, size: 16),
      label: Text(DateFormat('MMM d, yyyy').format(pickedDate)),
      onPressed: availabilityLoading
          ? null
          : () async {
              final date = await showDatePicker(
                context: dialogContext,
                initialDate: pickedDate,
                firstDate: DateUtils.dateOnly(DateTime.now()),
                lastDate: DateTime.now().add(const Duration(days: 180)),
                selectableDayPredicate: inSchedule
                    ? (date) => _inScheduleTimes(
                        availabilitySlots,
                        date,
                        duration,
                      ).isNotEmpty
                    : null,
              );
              if (date != null) {
                setDialogState(() {
                  onDatePicked(date);
                  if (inSchedule) {
                    final times = _inScheduleTimes(
                      availabilitySlots,
                      date,
                      duration,
                    );
                    if (times.isNotEmpty) {
                      onTimePicked(
                        TimeOfDay(
                          hour: times.first ~/ 60,
                          minute: times.first % 60,
                        ),
                      );
                    }
                  }
                });
              }
            },
    );

    final Widget timeControl;
    if (inSchedule) {
      final selectedMinute = pickedTime.hour * 60 + pickedTime.minute;
      timeControl = DropdownButtonFormField<int>(
        key: ValueKey(
          '$availabilityKey-${pickedDate.year}-${pickedDate.month}-'
          '${pickedDate.day}-$duration-${availableTimes.join(',')}',
        ),
        isExpanded: true,
        initialValue: availableTimes.contains(selectedMinute)
            ? selectedMinute
            : null,
        decoration: InputDecoration(
          labelText: availabilityLoading ? 'Loading times' : 'Available time',
          prefixIcon: const Icon(Icons.access_time),
        ),
        items: [
          for (final minute in availableTimes)
            DropdownMenuItem(
              value: minute,
              child: Text(
                TimeOfDay(
                  hour: minute ~/ 60,
                  minute: minute % 60,
                ).format(dialogContext),
              ),
            ),
        ],
        onChanged: availableTimes.isEmpty || availabilityLoading
            ? null
            : (minute) {
                if (minute != null) {
                  setDialogState(() {
                    onTimePicked(
                      TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
                    );
                  });
                }
              },
      );
    } else {
      timeControl = OutlinedButton.icon(
        icon: const Icon(Icons.access_time, size: 16),
        label: Text(pickedTime.format(dialogContext)),
        onPressed: () async {
          final time = await showTimePicker(
            context: dialogContext,
            initialTime: pickedTime,
          );
          if (time != null) {
            setDialogState(() => onTimePicked(time));
          }
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [dateButton, const SizedBox(height: 8), timeControl],
          );
        }
        return Row(
          children: [
            Expanded(child: dateButton),
            const SizedBox(width: 10),
            Expanded(child: timeControl),
          ],
        );
      },
    );
  }

  Widget _buildDateTimeControls({
    required BuildContext dialogContext,
    required DateTime pickedDate,
    required TimeOfDay pickedTime,
    required StateSetter setDialogState,
    required ValueChanged<DateTime> onDatePicked,
    required ValueChanged<TimeOfDay> onTimePicked,
  }) {
    final dateButton = OutlinedButton.icon(
      icon: const Icon(Icons.calendar_today, size: 16),
      label: Text(DateFormat('MMM d, yyyy').format(pickedDate)),
      onPressed: () async {
        final date = await showDatePicker(
          context: dialogContext,
          initialDate: pickedDate,
          firstDate: DateUtils.dateOnly(DateTime.now()),
          lastDate: DateTime.now().add(const Duration(days: 180)),
        );
        if (date != null) {
          setDialogState(() => onDatePicked(date));
        }
      },
    );
    final timeButton = OutlinedButton.icon(
      icon: const Icon(Icons.access_time, size: 16),
      label: Text(pickedTime.format(dialogContext)),
      onPressed: () async {
        final time = await showTimePicker(
          context: dialogContext,
          initialTime: pickedTime,
        );
        if (time != null) {
          setDialogState(() => onTimePicked(time));
        }
      },
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [dateButton, const SizedBox(height: 8), timeButton],
          );
        }

        return Row(
          children: [
            Expanded(child: dateButton),
            const SizedBox(width: 10),
            Expanded(child: timeButton),
          ],
        );
      },
    );
  }

  Future<void> _openRescheduleDialog(
    BuildContext context,
    WidgetRef ref,
    ManagedClassSession session,
  ) async {
    DateTime pickedDate = session.scheduledStart.isAfter(DateTime.now())
        ? session.scheduledStart
        : DateTime.now().add(const Duration(hours: 2));
    TimeOfDay pickedTime = TimeOfDay.fromDateTime(session.scheduledStart);
    double duration = session.durationHours;
    bool consentConfirmed = false;
    final zoomCtrl = TextEditingController(text: session.zoomLink ?? '');

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Reschedule • ${session.subject}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDateTimeControls(
                    dialogContext: ctx,
                    pickedDate: pickedDate,
                    pickedTime: pickedTime,
                    setDialogState: setDialogState,
                    onDatePicked: (value) => pickedDate = value,
                    onTimePicked: (value) => pickedTime = value,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: zoomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Meeting Link (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: consentConfirmed,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'I confirm the student has agreed to this new time.',
                    ),
                    onChanged: (value) =>
                        setDialogState(() => consentConfirmed = value ?? false),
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
              onPressed: consentConfirmed
                  ? () async {
                      final newStart = DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                        pickedTime.hour,
                        pickedTime.minute,
                      );
                      try {
                        await ref
                            .read(operationsRepositoryProvider)
                            .rescheduleClass(
                              session: session,
                              newStartLocal: newStart,
                              newDurationHours: duration,
                              zoomLink: zoomCtrl.text,
                              studentConsentConfirmed: consentConfirmed,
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
              child: const Text('Save New Time'),
            ),
          ],
        ),
      ),
    );

    if (updated == true) _refreshAll(ref);
  }

  Future<void> _openCancelDialog(
    BuildContext context,
    WidgetRef ref,
    ManagedClassSession session,
  ) async {
    final reasonCtrl = TextEditingController();
    final cancelled = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Class Session'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'No hours are deducted for a cancelled class. The cancellation reason will be recorded.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Cancellation Reason',
                hintText: 'e.g., Student unwell / Schedule conflict',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Class'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              try {
                await ref
                    .read(operationsRepositoryProvider)
                    .cancelClass(
                      session: session,
                      reason: reasonCtrl.text.isEmpty
                          ? 'Cancelled by ${currentUser.role.name}'
                          : reasonCtrl.text,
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
            child: const Text('Confirm Cancel'),
          ),
        ],
      ),
    );

    if (cancelled == true) _refreshAll(ref);
  }

  Future<void> _completeClass(
    BuildContext context,
    WidgetRef ref,
    ManagedClassSession session,
  ) async {
    try {
      await ref
          .read(operationsRepositoryProvider)
          .completeClass(sessionId: session.id, actorId: currentUser.id);
      _refreshAll(ref);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.mintGreen,
            content: Text(
              'Class completed! ${session.durationHours}h deducted from ${session.studentName}.',
              style: const TextStyle(color: AppColors.charcoal),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.error, content: Text('$e')),
        );
      }
    }
  }

  Widget _buildSessionContent(
    BuildContext context,
    WidgetRef ref,
    ManagedClassSession session,
  ) {
    final theme = Theme.of(context);
    final isScheduled = session.status == 'scheduled';
    final statusColor = switch (session.status) {
      'completed' => AppColors.mintGreen,
      'cancelled' => AppColors.error,
      _ => AppColors.lavender,
    };

    return StreamBuilder<DateTime>(
      stream: isScheduled && session.scheduledEnd.isAfter(DateTime.now())
          ? Stream<DateTime>.periodic(
              session.scheduledEnd.difference(DateTime.now()),
              (_) => DateTime.now(),
            ).take(1)
          : null,
      builder: (context, _) {
        final hasEnded = !session.scheduledEnd.isAfter(DateTime.now());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(session.subject, style: theme.textTheme.titleMedium),
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: statusColor.withValues(alpha: 0.25),
                  label: Text(session.status.toUpperCase()),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${DateFormat('h:mm a').format(session.scheduledStart)} – '
              '${DateFormat('h:mm a').format(session.scheduledEnd)} '
              '(${session.durationHours}h)',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 2),
            Text(
              '${session.teacherName} • ${session.studentName}',
              style: theme.textTheme.bodySmall,
            ),
            if (session.rescheduledFrom != null) ...[
              const SizedBox(height: 4),
              Text(
                'Rescheduled from ${DateFormat('MMM d, h:mm a').format(session.rescheduledFrom!)}',
                style: const TextStyle(fontSize: 12, color: AppColors.info),
              ),
            ],
            if (session.cancelReason != null &&
                session.cancelReason!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Cancel reason: ${session.cancelReason}',
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (session.zoomLink != null && session.zoomLink!.isNotEmpty)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.videocam_outlined, size: 16),
                    label: const Text('Copy Zoom Link'),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: session.zoomLink!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Zoom link copied!')),
                      );
                    },
                  ),
                if (_canManage && isScheduled && hasEnded)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Complete & Deduct'),
                    onPressed: () => _completeClass(context, ref, session),
                  )
                else if (_canManage && isScheduled) ...[
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_calendar, size: 16),
                    label: const Text('Reschedule'),
                    onPressed: () =>
                        _openRescheduleDialog(context, ref, session),
                  ),
                  TextButton.icon(
                    icon: const Icon(
                      Icons.cancel_outlined,
                      size: 16,
                      color: AppColors.error,
                    ),
                    label: const Text(
                      'Cancel',
                      style: TextStyle(color: AppColors.error),
                    ),
                    onPressed: () => _openCancelDialog(context, ref, session),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmbeddedSessions(
    BuildContext context,
    WidgetRef ref,
    List<ManagedClassSession> sessions,
  ) {
    final today = DateUtils.dateOnly(DateTime.now());
    final todaysSessions =
        sessions
            .where(
              (session) => DateUtils.isSameDay(session.scheduledStart, today),
            )
            .toList()
          ..sort((a, b) => a.scheduledStart.compareTo(b.scheduledStart));

    if (todaysSessions.isEmpty) {
      return LumioEmptyState(
        icon: Icons.calendar_month_outlined,
        title: 'No classes scheduled for today',
        message: currentUser.role == AppUserRole.student
            ? 'Choose an available time with one of your assigned teachers to schedule a class.'
            : 'Schedule a class for an allocated student–teacher pair to generate a session with a Zoom link.',
      );
    }

    return Column(
      children: todaysSessions
          .map(
            (session) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: _buildSessionContent(context, ref, session),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildTimeline(
    BuildContext context,
    WidgetRef ref,
    List<ManagedClassSession> sessions,
  ) {
    final today = DateUtils.dateOnly(DateTime.now());
    var startDate = today;
    var endDate = today.add(const Duration(days: 18));
    var selectedStatuses = <_ClassStatusFilter>{};
    var selectedStudentId = filterStudentId;
    final studentNames = <String, String>{
      for (final session in sessions) session.studentId: session.studentName,
    };
    if (filterStudentId != null) {
      studentNames.putIfAbsent(filterStudentId!, () => 'Student');
    }
    final studentOptions = studentNames.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));

    return StatefulBuilder(
      builder: (context, setState) {
        final filteredSessions =
            sessions.where((session) {
              final day = DateUtils.dateOnly(session.scheduledStart);
              if (day.isBefore(startDate) || day.isAfter(endDate)) return false;
              if (selectedStudentId != null &&
                  session.studentId != selectedStudentId) {
                return false;
              }
              return selectedStatuses.isEmpty ||
                  selectedStatuses.any((filter) {
                    return switch (filter) {
                      _ClassStatusFilter.upcoming =>
                        session.status == 'scheduled' &&
                            session.scheduledStart.isAfter(DateTime.now()),
                      _ClassStatusFilter.completed =>
                        session.status == 'completed',
                      _ClassStatusFilter.updated =>
                        session.rescheduledFrom != null,
                      _ClassStatusFilter.cancelled =>
                        session.status == 'cancelled',
                    };
                  });
            }).toList()..sort(
              (a, b) => a.scheduledStart.compareTo(b.scheduledStart),
            );

        final dayCards = <Widget>[];
        for (
          var day = startDate;
          !day.isAfter(endDate);
          day = day.add(const Duration(days: 1))
        ) {
          final sessionsForDay = filteredSessions
              .where(
                (session) => DateUtils.isSameDay(session.scheduledStart, day),
              )
              .toList();
          if (sessionsForDay.isEmpty &&
              (selectedStatuses.isNotEmpty || selectedStudentId != null)) {
            continue;
          }
          dayCards.add(
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            DateFormat('d').format(day),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat('EEEE').format(day),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                DateFormat('MMMM d, yyyy').format(day),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (sessionsForDay.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'No class till now',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    else
                      ...sessionsForDay.indexed.map((entry) {
                        final (index, session) = entry;
                        return Padding(
                          padding: EdgeInsets.only(top: index == 0 ? 0 : 12),
                          child: Column(
                            children: [
                              if (index > 0) const Divider(height: 1),
                              if (index > 0) const SizedBox(height: 12),
                              _buildSessionContent(context, ref, session),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          );
        }

        Future<void> selectDate({required bool start}) async {
          final selectedDate = start ? startDate : endDate;
          final date = await showDatePicker(
            context: context,
            initialDate: selectedDate,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (date == null) return;
          setState(() {
            if (start) {
              startDate = DateUtils.dateOnly(date);
              if (startDate.isAfter(endDate)) endDate = startDate;
            } else {
              endDate = DateUtils.dateOnly(date);
              if (endDate.isBefore(startDate)) startDate = endDate;
            }
          });
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.filter_list,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Filters',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 36,
                            height: 36,
                          ),
                          tooltip: 'Reset filters',
                          onPressed: () => setState(() {
                            startDate = today;
                            endDate = today.add(const Duration(days: 18));
                            selectedStatuses = {};
                            selectedStudentId = filterStudentId;
                          }),
                          icon: const Icon(Icons.refresh, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            label: const Text('All'),
                            selected: selectedStatuses.isEmpty,
                            onSelected: (_) =>
                                setState(() => selectedStatuses = {}),
                          ),
                          const SizedBox(width: 6),
                          for (final filter in _ClassStatusFilter.values) ...[
                            FilterChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              label: Text(switch (filter) {
                                _ClassStatusFilter.upcoming => 'Upcoming',
                                _ClassStatusFilter.completed => 'Completed',
                                _ClassStatusFilter.updated => 'Updated',
                                _ClassStatusFilter.cancelled => 'Cancelled',
                              }),
                              selected: selectedStatuses.contains(filter),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  selectedStatuses.add(filter);
                                } else {
                                  selectedStatuses.remove(filter);
                                }
                              }),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 380;
                        final dateWidth = isNarrow
                            ? (constraints.maxWidth - 8) / 2
                            : 152.0;
                        final studentWidth = isNarrow
                            ? constraints.maxWidth
                            : 192.0;

                        Widget dateButton({
                          required String label,
                          required DateTime date,
                          required IconData icon,
                          required VoidCallback onPressed,
                        }) {
                          return SizedBox(
                            width: dateWidth,
                            height: 52,
                            child: OutlinedButton(
                              onPressed: onPressed,
                              style: OutlinedButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              child: Row(
                                children: [
                                  Icon(icon, size: 18),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          label,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelSmall,
                                        ),
                                        Text(
                                          DateFormat('MMM d, yy').format(date),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.onSurface,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            dateButton(
                              label: 'From',
                              date: startDate,
                              icon: Icons.event_available_outlined,
                              onPressed: () => selectDate(start: true),
                            ),
                            dateButton(
                              label: 'To',
                              date: endDate,
                              icon: Icons.event_outlined,
                              onPressed: () => selectDate(start: false),
                            ),
                            if (currentUser.role == AppUserRole.teacher &&
                                studentOptions.isNotEmpty)
                              SizedBox(
                                width: studentWidth,
                                height: 52,
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: selectedStudentId ?? '',
                                  decoration: const InputDecoration(
                                    labelText: 'Student',
                                    prefixIcon: Icon(Icons.person_outline),
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  items: [
                                    const DropdownMenuItem(
                                      value: '',
                                      child: Text('All students'),
                                    ),
                                    for (final option in studentOptions)
                                      DropdownMenuItem(
                                        value: option.key,
                                        child: Text(
                                          option.value,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (value) => setState(
                                    () => selectedStudentId =
                                        value == null || value.isEmpty
                                        ? null
                                        : value,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            if (dayCards.isEmpty)
              const LumioEmptyState(
                icon: Icons.filter_alt_off_outlined,
                title: 'No matching classes',
                message: 'Try changing the status, student, or date range.',
              )
            else
              ...dayCards,
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classesAsync = ref.watch(managedClassesProvider(_classFilter));

    return ListView(
      shrinkWrap: embedded,
      primary: !embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded
          ? EdgeInsets.zero
          : ResponsiveSpacing.pagePadding(context),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            Text(
              'Class Schedule & Sessions',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (_canSchedule)
              ElevatedButton.icon(
                onPressed: () => showScheduleDialog(context, ref),
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Schedule Class'),
              ),
          ],
        ),
        if (!embedded) const SizedBox(height: 14),
        classesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error loading classes: $e'),
          data: (sessions) {
            if (embedded) return _buildEmbeddedSessions(context, ref, sessions);
            return _buildTimeline(context, ref, sessions);
          },
        ),
      ],
    );
  }
}

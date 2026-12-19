import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../data/engagement_repository.dart';

class NotificationsView extends ConsumerStatefulWidget {
  final String userId;
  const NotificationsView({super.key, required this.userId});

  @override
  ConsumerState<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends ConsumerState<NotificationsView> {
  String _query = '';
  bool _unreadOnly = false;

  Future<void> _markAllRead() async {
    try {
      await ref
          .read(engagementRepositoryProvider)
          .markAllNotificationsRead(widget.userId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Could not update notifications: $error'),
          ),
        );
      }
    }
  }

  Future<void> _markRead(String notificationId) async {
    try {
      await ref
          .read(engagementRepositoryProvider)
          .markNotificationRead(notificationId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Could not update notification: $error'),
          ),
        );
      }
    }
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'hour_bank':
        return Icons.account_balance_wallet_outlined;
      case 'class_scheduled':
      case 'class_rescheduled':
      case 'class_completed':
      case 'class_reminder':
        return Icons.event_note_outlined;
      case 'class_cancelled':
        return Icons.event_busy_outlined;
      case 'message':
        return Icons.chat_bubble_outline;
      case 'support':
        return Icons.support_agent_outlined;
      case 'review':
        return Icons.star_outline;
      default:
        return Icons.notifications_none;
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifsAsync = ref.watch(notificationsStreamProvider(widget.userId));

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Notifications Center',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('Mark All Read'),
              onPressed: _markAllRead,
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Search notifications',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('All'),
              selected: !_unreadOnly,
              onSelected: (_) => setState(() => _unreadOnly = false),
            ),
            FilterChip(
              label: const Text('Unread'),
              selected: _unreadOnly,
              onSelected: (_) => setState(() => _unreadOnly = true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        notifsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error loading notifications: $e'),
          data: (items) {
            if (items.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.notifications_off_outlined,
                title: 'All caught up',
                message:
                    'Class updates, hour-bank changes, messages, and ticket replies appear here in real time.',
              );
            }
            final query = _query.toLowerCase();
            final filteredItems = items.where((notification) {
              if (_unreadOnly && notification.isRead) return false;
              if (query.isEmpty) return true;
              return notification.title.toLowerCase().contains(query) ||
                  notification.body.toLowerCase().contains(query) ||
                  notification.category.toLowerCase().contains(query);
            }).toList();

            if (filteredItems.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.search_off,
                title: 'No matching notifications',
                message: 'Try a different search or show all notifications.',
              );
            }

            final groupedItems = <String, List<AppNotificationItem>>{};
            for (final notification in filteredItems) {
              final month = DateFormat(
                'MMMM yyyy',
              ).format(notification.createdAt);
              groupedItems.putIfAbsent(month, () => []).add(notification);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in groupedItems.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 8),
                    child: Text(
                      entry.key,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  for (final notification in entry.value)
                    Card(
                      color: notification.isRead
                          ? null
                          : AppColors.lavender.withValues(alpha: 0.18),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: notification.isRead
                              ? Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest
                              : AppColors.lavender,
                          child: Icon(
                            _iconForCategory(notification.category),
                            color: AppColors.charcoal,
                          ),
                        ),
                        title: Text(
                          notification.title,
                          style: TextStyle(
                            fontWeight: notification.isRead
                                ? FontWeight.normal
                                : FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(notification.body),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat(
                                'MMM d, yyyy • h:mm a',
                              ).format(notification.createdAt),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                        trailing: notification.isRead
                            ? null
                            : TextButton(
                                onPressed: () => _markRead(notification.id),
                                child: const Text('Mark Read'),
                              ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

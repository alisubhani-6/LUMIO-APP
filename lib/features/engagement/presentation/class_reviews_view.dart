import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../data/engagement_repository.dart';

class ClassReviewsView extends ConsumerWidget {
  final UserProfile currentUser;
  final String? filterTeacherId;
  final String? filterStudentId;
  final bool canSubmitReviews;

  const ClassReviewsView({
    super.key,
    required this.currentUser,
    this.filterTeacherId,
    this.filterStudentId,
    this.canSubmitReviews = false,
  });

  Future<void> _openRateDialog(
    BuildContext context,
    WidgetRef ref,
    ReviewableSessionItem session,
  ) async {
    int rating = 5;
    final commentCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Rate ${session.subject} • ${session.teacherName}'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return IconButton(
                      icon: Icon(
                        star <= rating ? Icons.star : Icons.star_border,
                        color: AppColors.orange,
                        size: 32,
                      ),
                      onPressed: () => setDialogState(() => rating = star),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Feedback (optional)',
                    hintText: 'Share how the class went...',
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
                await ref
                    .read(engagementRepositoryProvider)
                    .submitReview(
                      session: session,
                      reviewerId: currentUser.id,
                      rating: rating,
                      comment: commentCtrl.text,
                    );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Submit Review'),
            ),
          ],
        ),
      ),
    );

    if (submitted == true) {
      ref.invalidate(reviewableSessionsProvider(currentUser.id));
      ref.invalidate(
        classReviewsProvider((
          teacherId: filterTeacherId,
          studentId: filterStudentId,
        )),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(
      classReviewsProvider((
        teacherId: filterTeacherId,
        studentId: filterStudentId,
      )),
    );

    return ListView(
      padding: ResponsiveSpacing.pagePadding(context),
      children: [
        if (canSubmitReviews) ...[
          Text(
            'Completed Classes Ready to Review',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          ref
              .watch(reviewableSessionsProvider(currentUser.id))
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error loading completed classes: $e'),
                data: (pending) {
                  if (pending.isEmpty) {
                    return const Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.check_circle_outline,
                          color: AppColors.mintGreen,
                        ),
                        title: Text('No pending reviews'),
                        subtitle: Text(
                          'Once a scheduled class is marked completed, you can rate it here.',
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: pending.map((s) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.lavender,
                            child: Icon(
                              Icons.rate_review_outlined,
                              color: AppColors.charcoal,
                            ),
                          ),
                          title: Text('${s.subject} with ${s.teacherName}'),
                          subtitle: Text(
                            'Completed ${DateFormat('MMM d, yyyy').format(s.completedDate)}',
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => _openRateDialog(context, ref, s),
                            child: const Text('Rate Class'),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
          SizedBox(height: ResponsiveSpacing.section(context, 28)),
        ],

        Text(
          'Class Reviews & Ratings',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        reviewsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error loading reviews: $e'),
          data: (reviews) {
            if (reviews.isEmpty) {
              return const LumioEmptyState(
                icon: Icons.star_outline,
                title: 'No class reviews yet',
                message:
                    'Ratings and feedback for completed sessions appear here.',
              );
            }

            final avg =
                reviews.fold<int>(0, (sum, r) => sum + r.rating) /
                reviews.length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  color: AppColors.mintGreen.withValues(alpha: 0.2),
                  margin: const EdgeInsets.only(bottom: 14),
                  child: ListTile(
                    leading: const Icon(
                      Icons.star,
                      color: AppColors.orange,
                      size: 32,
                    ),
                    title: Text(
                      'Average Rating: ${avg.toStringAsFixed(1)} / 5.0',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('Based on ${reviews.length} review(s)'),
                  ),
                ),
                ...reviews.map((r) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.orange.withValues(
                          alpha: 0.25,
                        ),
                        child: Text(
                          '${r.rating}★',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.charcoal,
                          ),
                        ),
                      ),
                      title: Text(
                        '${r.subject} • ${r.teacherName} (by ${r.studentName})',
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (r.comment != null && r.comment!.isNotEmpty)
                            Text(r.comment!),
                          Text(
                            DateFormat('MMM d, yyyy').format(r.createdAt),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ],
    );
  }
}

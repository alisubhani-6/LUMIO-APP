import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/responsive/adaptive_scaffold.dart';
import '../../core/theme/app_colors.dart';

class LumioModuleGrid extends StatelessWidget {
  final List<LumioNavItem> destinations;
  final ValueChanged<int> onSelected;
  final int notificationCount;

  const LumioModuleGrid({
    super.key,
    required this.destinations,
    required this.onSelected,
    this.notificationCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || destinations.length < 2) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
        final columns = isIOS
            ? 2
            : width < 360
            ? 1
            : width < 680
            ? 2
            : width < 1040
            ? 3
            : 4;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Workspace', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            GridView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: destinations.length - 1,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: 82,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemBuilder: (context, itemIndex) {
                final index = itemIndex + 1;
                final destination = destinations[index];
                final hasBadge =
                    destination.showNotificationBadge && notificationCount > 0;

                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Badge(
                            isLabelVisible: hasBadge,
                            label: Text(
                              notificationCount > 99
                                  ? '99+'
                                  : '$notificationCount',
                            ),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.lavender.withValues(
                                  alpha: 0.28,
                                ),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                destination.icon,
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              destination.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

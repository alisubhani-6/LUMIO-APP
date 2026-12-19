import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/responsive/adaptive_scaffold.dart';
import 'package:lumio/core/responsive/responsive_spacing.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/shared/widgets/lumio_module_grid.dart';
import 'package:lumio/shared/widgets/lumio_stat_card.dart';

void main() {
  const destinations = [
    LumioNavItem(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
    ),
    LumioNavItem(
      label: 'Messages',
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
    ),
    LumioNavItem(
      label: 'Schedule',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month,
    ),
  ];

  testWidgets('renders dashboard statistics in two columns on mobile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LumioStatGrid(
            cards: List.generate(
              4,
              (index) => LumioStatCard(
                key: ValueKey(index),
                label: 'Statistic $index',
                value: '$index',
                icon: Icons.school_outlined,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final first = tester.getRect(find.byKey(const ValueKey(0)));
    final second = tester.getRect(find.byKey(const ValueKey(1)));
    final third = tester.getRect(find.byKey(const ValueKey(2)));
    expect(second.top, first.top);
    expect(second.left, greaterThan(first.left));
    expect(third.top, greaterThan(first.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('stat card invokes its destination action when tapped', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LumioStatCard(
            label: 'Assigned students',
            value: '3',
            icon: Icons.people_outline,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Assigned students'));
    expect(tapped, isTrue);
  });

  testWidgets('separates dashboard sections without safe-area gaps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
        home: Builder(
          builder: (context) => Scaffold(
            body: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: const EdgeInsets.only(top: 44, bottom: 34)),
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  LumioStatGrid(
                    cards: List.generate(
                      4,
                      (index) => LumioStatCard(
                        key: ValueKey('dashboard-stat-$index'),
                        label: 'Statistic $index',
                        value: '$index',
                        subtitle: 'Active allocations',
                        icon: Icons.school_outlined,
                      ),
                    ),
                  ),
                  Builder(
                    builder: (context) => SizedBox(
                      height: ResponsiveSpacing.section(context, 32),
                    ),
                  ),
                  LumioModuleGrid(
                    destinations: destinations,
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final lastStat = tester.getRect(find.byType(Card).at(3));
    final workspaceTitle = tester.getRect(find.text('Workspace'));
    final firstWorkspaceCard = tester.getRect(find.byType(Card).at(4));
    final firstStat = tester.getRect(find.byType(Card).first);
    final list = tester.getRect(find.byType(ListView));

    expect(firstStat.top, closeTo(list.top + 12, 0));
    expect(workspaceTitle.top, closeTo(lastStat.bottom, 16));
    expect(firstWorkspaceCard.top, closeTo(workspaceTitle.bottom, 12));
    expect(tester.takeException(), isNull);
  });
}

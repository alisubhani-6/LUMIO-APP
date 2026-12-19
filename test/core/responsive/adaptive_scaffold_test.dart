import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/core/responsive/adaptive_scaffold.dart';
import 'package:lumio/core/responsive/responsive_spacing.dart';
import 'package:lumio/core/theme/app_colors.dart';
import 'package:lumio/core/theme/app_theme.dart';
import 'package:lumio/shared/models/user_profile.dart';
import 'package:lumio/shared/widgets/lumio_module_grid.dart';

void main() {
  const user = UserProfile(
    id: 'user-id',
    role: AppUserRole.student,
    fullName: 'Lumio Student',
    email: 'student@example.com',
  );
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
      label: 'Classes',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month,
    ),
    LumioNavItem(
      label: 'Progress',
      icon: Icons.trending_up_outlined,
      activeIcon: Icons.trending_up,
    ),
    LumioNavItem(
      label: 'Notifications',
      icon: Icons.notifications_none,
      activeIcon: Icons.notifications,
      showNotificationBadge: true,
    ),
    LumioNavItem(
      label: 'Reviews',
      icon: Icons.star_outline,
      activeIcon: Icons.star,
    ),
    LumioNavItem(
      label: 'Teachers',
      icon: Icons.people_outline,
      activeIcon: Icons.people,
    ),
    LumioNavItem(
      label: 'Rules & Protocols',
      icon: Icons.gavel_outlined,
      activeIcon: Icons.gavel,
    ),
    LumioNavItem(
      label: 'Contact Support',
      icon: Icons.support_agent_outlined,
      activeIcon: Icons.support_agent,
    ),
    LumioNavItem(
      label: 'Availability',
      icon: Icons.schedule_outlined,
      activeIcon: Icons.schedule,
    ),
    LumioNavItem(
      label: 'Payments',
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet,
    ),
    LumioNavItem(
      label: 'Allocations',
      icon: Icons.swap_horiz_outlined,
      activeIcon: Icons.swap_horiz,
    ),
  ];

  Future<void> pumpAtSize(
    WidgetTester tester, {
    required Size size,
    TargetPlatform platform = TargetPlatform.android,
    Widget? body,
    int selectedIndex = 0,
    Widget? headerLeading,
    bool messagingConversationOpen = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light.copyWith(platform: platform),
          home: LumioAdaptiveScaffold(
            user: user,
            destinations: destinations,
            selectedIndex: selectedIndex,
            onDestinationSelected: (_) {},
            body: body ?? const Center(child: Text('Responsive content')),
            headerLeading: headerLeading,
            messagingConversationOpen: messagingConversationOpen,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows compact native navigation for key destinations', (
    tester,
  ) async {
    await pumpAtSize(tester, size: const Size(390, 844));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Classes'), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('Lumio Student'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows compact navigation on Messages before opening a chat', (
    tester,
  ) async {
    await pumpAtSize(tester, size: const Size(390, 844), selectedIndex: 1);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Messages'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides compact navigation while a chat is open', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(390, 844),
      selectedIndex: 1,
      messagingConversationOpen: true,
    );

    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('matches the page heading and status bar palette colors', (
    tester,
  ) async {
    await pumpAtSize(tester, size: const Size(390, 844), selectedIndex: 2);

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, AppColors.orangeLight);
    expect(appBar.systemOverlayStyle?.statusBarColor, appBar.backgroundColor);
  });

  testWidgets('places the dashboard profile button before the user name', (
    tester,
  ) async {
    const profileButtonKey = ValueKey('profile-heading-button');
    await pumpAtSize(
      tester,
      size: const Size(390, 844),
      headerLeading: IconButton(
        key: profileButtonKey,
        onPressed: () {},
        icon: const Icon(Icons.person_outline),
      ),
    );

    expect(
      tester.getRect(find.byKey(profileButtonKey)).left,
      lessThan(tester.getRect(find.text('Lumio Student')).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses a glass bottom bar on compact iOS screens', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(390, 844),
      platform: TargetPlatform.iOS,
    );

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar,
      isNull,
    );
    expect(find.text('Messages'), findsOneWidget);
    final glassBar = tester.widget<Container>(
      find.byKey(const ValueKey('ios-glass-navigation-bar')),
    );
    final glassDecoration = glassBar.decoration! as BoxDecoration;
    expect(glassDecoration.gradient, isNotNull);
    expect(glassDecoration.boxShadow, isNotEmpty);
    final capsuleClip = tester.widget<ClipRRect>(find.byType(ClipRRect));
    expect(capsuleClip.clipBehavior, Clip.antiAlias);
    expect(capsuleClip.borderRadius, BorderRadius.circular(36));
    final glassBounds = tester.getRect(
      find.byKey(const ValueKey('ios-glass-navigation-bar')),
    );
    final blurClipBounds = tester.getRect(
      find.byKey(const ValueKey('ios-glass-navigation-clip')),
    );
    expect(blurClipBounds, glassBounds);
    expect(glassBounds.height, 72);
    expect(glassBounds.width, lessThanOrEqualTo(280));
    expect(glassBounds.left, greaterThan(0));
    expect(glassBounds.right, lessThan(390));
    expect(glassBounds.center.dx, closeTo(195, 1));
    expect(glassBounds.bottom, lessThan(824));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows page content behind the pill and reserves scroll inset', (
    tester,
  ) async {
    double? contentBottomPadding;
    await pumpAtSize(
      tester,
      size: const Size(390, 844),
      platform: TargetPlatform.iOS,
      body: Builder(
        builder: (context) {
          contentBottomPadding = MediaQuery.paddingOf(context).bottom;
          return const SizedBox.expand(key: ValueKey('page-content'));
        },
      ),
    );

    final bodyBounds = tester.getRect(
      find.byKey(const ValueKey('page-content')),
    );
    final barBounds = tester.getRect(
      find.byKey(const ValueKey('ios-glass-navigation-bar')),
    );
    expect(bodyBounds.bottom, greaterThan(barBounds.top));
    expect(bodyBounds.bottom, closeTo(844, 1));
    expect(contentBottomPadding, greaterThanOrEqualTo(barBounds.height + 24));
    expect(tester.takeException(), isNull);
  });

  testWidgets('can scroll the final item above the floating navigation', (
    tester,
  ) async {
    const lastItemKey = ValueKey('last-scroll-item');
    await pumpAtSize(
      tester,
      size: const Size(390, 844),
      platform: TargetPlatform.iOS,
      body: ListView(
        children: [
          const SizedBox(height: 1000),
          Container(key: lastItemKey, height: 40),
        ],
      ),
    );

    await tester.scrollUntilVisible(
      find.byKey(lastItemKey),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final lastItem = tester.getRect(find.byKey(lastItemKey));
    final navigation = tester.getRect(
      find.byKey(const ValueKey('ios-glass-navigation-bar')),
    );
    expect(lastItem.bottom, lessThanOrEqualTo(navigation.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('halves section spacing only on compact iOS', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    double? spacing;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
        home: Builder(
          builder: (context) {
            spacing = ResponsiveSpacing.section(context, 28);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(spacing, 14);
  });

  testWidgets('keeps native landscape tablets free of navigation rails', (
    tester,
  ) async {
    await pumpAtSize(tester, size: const Size(820, 600));

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps tall native tablets free of navigation rails', (
    tester,
  ) async {
    await pumpAtSize(tester, size: const Size(820, 1000));

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps wide native screens free of navigation sidebars', (
    tester,
  ) async {
    await pumpAtSize(tester, size: const Size(1280, 900));

    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard module grid exposes every destination', (
    tester,
  ) async {
    var selectedIndex = -1;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: LumioModuleGrid(
            destinations: destinations,
            onSelected: (index) => selectedIndex = index,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Rules & Protocols'), findsOneWidget);
    expect(find.text('Contact Support'), findsOneWidget);
    await tester.tap(find.text('Messages'));
    expect(selectedIndex, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iPhone dashboard modules stay in two columns at 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: LumioModuleGrid(destinations: destinations, onSelected: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final messages = tester.getRect(find.text('Messages'));
    final classes = tester.getRect(find.text('Classes'));
    expect(messages.top, classes.top);
    expect(classes.left, greaterThan(messages.left));
    expect(tester.takeException(), isNull);
  });
}

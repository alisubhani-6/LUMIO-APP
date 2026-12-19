import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/authentication/data/auth_repository.dart';
import '../../shared/models/user_profile.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/theme_provider.dart';

class LumioNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool showNotificationBadge;

  const LumioNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.showNotificationBadge = false,
  });
}

class LumioAdaptiveScaffold extends ConsumerStatefulWidget {
  final UserProfile user;
  final List<LumioNavItem> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget? headerLeading;
  final List<Widget>? headerActions;
  final int notificationCount;
  final bool messagingConversationOpen;

  const LumioAdaptiveScaffold({
    super.key,
    required this.user,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.headerLeading,
    this.headerActions,
    this.notificationCount = 0,
    this.messagingConversationOpen = false,
  });

  @override
  ConsumerState<LumioAdaptiveScaffold> createState() =>
      _LumioAdaptiveScaffoldState();
}

class _LumioAdaptiveScaffoldState extends ConsumerState<LumioAdaptiveScaffold> {
  bool _sidebarExpanded = true;

  int get notificationCount => widget.notificationCount;

  bool get _isMessagingDestination =>
      widget.destinations[widget.selectedIndex].label.toLowerCase() ==
      'messages';
  bool get _hideNavigationForOpenConversation =>
      _isMessagingDestination && widget.messagingConversationOpen;

  Color _pageHeadingBackground(BuildContext context) {
    const palette = [
      AppColors.lavenderLight,
      AppColors.mintLight,
      AppColors.orangeLight,
      AppColors.lavender,
      AppColors.mintGreen,
      AppColors.orange,
    ];
    final color = palette[widget.selectedIndex % palette.length];
    if (Theme.of(context).brightness == Brightness.dark) {
      return Color.alphaBlend(
        color.withValues(alpha: 0.24),
        AppColors.darkSurface,
      );
    }
    return color;
  }

  SystemUiOverlayStyle _pageSystemOverlayStyle(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: _pageHeadingBackground(context),
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!kIsWeb) {
          return _buildNativeLayout(
            context,
            showBottomNavigation: constraints.maxWidth < 600,
          );
        }

        final width = constraints.maxWidth;
        final isExpanded = width >= 1024;
        final isMedium = width >= 720 && width < 1024;
        final railHeight = widget.destinations.length * 72.0 + kToolbarHeight;
        final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

        if (isExpanded) {
          return _buildDesktopLayout(context);
        } else if (isMedium && constraints.maxHeight >= railHeight) {
          return _buildMediumLayout(context);
        } else {
          return _buildCompactLayout(context, isIOS: isIOS);
        }
      },
    );
  }

  Widget _buildDesktopLayout(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sidebarWidth = _sidebarExpanded ? 256.0 : 80.0;

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: sidebarWidth,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.white,
                border: Border(
                  right: BorderSide(
                    color: isDark
                        ? AppColors.borderDark
                        : AppColors.borderLight,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      _sidebarExpanded ? 16 : 12,
                      16,
                      _sidebarExpanded ? 12 : 8,
                      16,
                    ),
                    child: Row(
                      children: [
                        if (_sidebarExpanded) ...[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.lavender,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: AppColors.charcoal,
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.auto_awesome,
                              color: AppColors.charcoal,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Lumio',
                              style: AppTypography.brandDisplay(fontSize: 24),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ] else
                          const Spacer(),
                        IconButton(
                          tooltip: _sidebarExpanded
                              ? 'Collapse sidebar'
                              : 'Expand sidebar',
                          icon: Icon(
                            _sidebarExpanded
                                ? Icons.chevron_left
                                : Icons.chevron_right,
                            size: 20,
                          ),
                          onPressed: () => setState(
                            () => _sidebarExpanded = !_sidebarExpanded,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      itemCount: widget.destinations.length,
                      itemBuilder: (context, index) {
                        final item = widget.destinations[index];
                        final selected = index == widget.selectedIndex;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Tooltip(
                            message: item.label,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => widget.onDestinationSelected(index),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.lavender.withValues(
                                          alpha: 0.24,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                  border: selected
                                      ? Border.all(
                                          color: isDark
                                              ? AppColors.lavender
                                              : AppColors.charcoal,
                                          width: 1,
                                        )
                                      : null,
                                ),
                                child: Row(
                                  children: [
                                    _destinationIcon(item, selected, size: 20),
                                    if (_sidebarExpanded) ...[
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          item.label,
                                          style: TextStyle(
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            fontSize: 14,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        if (_sidebarExpanded)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurfaceElevated
                                  : AppColors.lightGrey,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor: AppColors.mintGreen,
                                  child: Text(
                                    widget.user.fullName.isNotEmpty
                                        ? widget.user.fullName[0].toUpperCase()
                                        : 'L',
                                    style: const TextStyle(
                                      color: AppColors.charcoal,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.user.fullName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        widget.user.role.displayName,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_sidebarExpanded)
                          Align(
                            alignment: Alignment.centerRight,
                            child: _buildAccountMenu(isDark),
                          )
                        else
                          _buildAccountMenu(isDark),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(context),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1440),
                        child: widget.body,
                      ),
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

  Widget _destinationIcon(
    LumioNavItem item,
    bool selected, {
    double size = 24,
  }) {
    final icon = Icon(selected ? item.activeIcon : item.icon, size: size);
    if (!item.showNotificationBadge || notificationCount == 0) return icon;

    return Badge(
      label: Text(notificationCount > 99 ? '99+' : '$notificationCount'),
      child: icon,
    );
  }

  Widget _buildNativeLayout(
    BuildContext context, {
    required bool showBottomNavigation,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDashboard = widget.selectedIndex == 0;
    final shouldShowNavigation =
        showBottomNavigation && !_hideNavigationForOpenConversation;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final mediaQuery = MediaQuery.of(context);
    final navigationInset = shouldShowNavigation && isIOS
        ? 96 + mediaQuery.viewPadding.bottom
        : mediaQuery.padding.bottom;
    final contentBottomPadding = mediaQuery.padding.bottom > navigationInset
        ? mediaQuery.padding.bottom
        : navigationInset;

    return PopScope(
      canPop: isDashboard,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !isDashboard) {
          widget.onDestinationSelected(0);
        }
      },
      child: Scaffold(
        extendBody: shouldShowNavigation && isIOS,
        appBar: AppBar(
          backgroundColor: _pageHeadingBackground(context),
          systemOverlayStyle: _pageSystemOverlayStyle(context),
          leading: isDashboard
              ? null
              : IconButton(
                  tooltip: 'Back to dashboard',
                  onPressed: () => widget.onDestinationSelected(0),
                  icon: const Icon(Icons.arrow_back),
                ),
          title: _buildHeading(context),
          actions: [...?widget.headerActions, _buildAccountMenu(isDark)],
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: MediaQuery(
                data: mediaQuery.copyWith(
                  padding: mediaQuery.padding.copyWith(
                    bottom: contentBottomPadding,
                  ),
                ),
                child: widget.body,
              ),
            ),
            if (shouldShowNavigation && isIOS)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildNativeBottomNavigation(context, isDark, isIOS),
              ),
          ],
        ),
        bottomNavigationBar: shouldShowNavigation && !isIOS
            ? _buildNativeBottomNavigation(context, isDark, isIOS)
            : null,
      ),
    );
  }

  Widget _buildPageTitle(BuildContext context) {
    if (widget.selectedIndex != 0) {
      return Text(widget.destinations[widget.selectedIndex].label);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.user.fullName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          widget.user.role.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }

  Widget _buildHeading(BuildContext context) {
    final leading = widget.headerLeading;
    if (leading == null) return _buildPageTitle(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        const SizedBox(width: 8),
        Flexible(child: _buildPageTitle(context)),
      ],
    );
  }

  Widget _buildNativeBottomNavigation(
    BuildContext context,
    bool isDark,
    bool isIOS,
  ) {
    final indices = <int>[0];
    final messageIndex = widget.destinations.indexWhere(
      (item) => item.label.toLowerCase() == 'messages',
    );
    final scheduleIndex = widget.destinations.indexWhere(
      (item) =>
          item.label.toLowerCase().contains('schedule') ||
          item.label.toLowerCase().contains('class'),
    );
    if (messageIndex > 0) indices.add(messageIndex);
    if (scheduleIndex > 0 && !indices.contains(scheduleIndex)) {
      indices.add(scheduleIndex);
    }

    if (!isIOS) {
      final selectedPosition = indices.indexOf(widget.selectedIndex);
      return NavigationBar(
        height: 64,
        selectedIndex: selectedPosition < 0 ? 0 : selectedPosition,
        indicatorColor: AppColors.lavender.withValues(alpha: 0.42),
        onDestinationSelected: (position) {
          widget.onDestinationSelected(indices[position]);
        },
        destinations: [
          for (final index in indices)
            NavigationDestination(
              icon: _destinationIcon(widget.destinations[index], false),
              selectedIcon: _destinationIcon(widget.destinations[index], true),
              label: widget.destinations[index].label,
            ),
        ],
      );
    }

    return _buildGlassNavigationBar(
      isDark: isDark,
      buttons: [
        for (final index in indices)
          _buildCompactNavigationButton(
            label: widget.destinations[index].label,
            icon: widget.destinations[index].icon,
            activeIcon: widget.destinations[index].activeIcon,
            selected: index == widget.selectedIndex,
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onDestinationSelected(index);
            },
          ),
      ],
    );
  }

  Widget _buildGlassNavigationBar({
    required bool isDark,
    required List<Widget> buttons,
  }) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: SizedBox(
              width: double.infinity,
              height: 72,
              child: ClipRRect(
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(36),
                child: ClipRect(
                  key: const ValueKey('ios-glass-navigation-clip'),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                    child: Container(
                      key: const ValueKey('ios-glass-navigation-bar'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  AppColors.darkSurface.withValues(alpha: 0.58),
                                  AppColors.darkSurface.withValues(alpha: 0.3),
                                ]
                              : [
                                  AppColors.white.withValues(alpha: 0.42),
                                  AppColors.white.withValues(alpha: 0.2),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(36),
                        border: Border.all(
                          color: (isDark ? Colors.white : AppColors.white)
                              .withValues(alpha: isDark ? 0.14 : 0.7),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.24 : 0.14,
                            ),
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(children: buttons),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuButton<_AccountAction> _buildAccountMenu(bool isDark) {
    return PopupMenuButton<_AccountAction>(
      tooltip: 'Account and appearance',
      onSelected: (action) {
        switch (action) {
          case _AccountAction.toggleTheme:
            ref.read(themeModeProvider.notifier).toggleLightDark(context);
          case _AccountAction.signOut:
            ref.read(authRepositoryProvider).signOut();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _AccountAction.toggleTheme,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            title: Text(isDark ? 'Light appearance' : 'Dark appearance'),
          ),
        ),
        const PopupMenuItem(
          value: _AccountAction.signOut,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Sign out'),
          ),
        ),
      ],
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Icon(Icons.more_vert),
      ),
    );
  }

  Widget _buildMediumLayout(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _pageHeadingBackground(context),
        systemOverlayStyle: _pageSystemOverlayStyle(context),
        title: _buildHeading(context),
        actions: _buildCommonActions(context, isDark),
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: widget.selectedIndex,
            onDestinationSelected: widget.onDestinationSelected,
            labelType: NavigationRailLabelType.all,
            indicatorColor: AppColors.lavender.withValues(alpha: 0.35),
            destinations: widget.destinations
                .map(
                  (d) => NavigationRailDestination(
                    icon: _destinationIcon(d, false),
                    selectedIcon: _destinationIcon(d, true),
                    label: Text(d.label),
                  ),
                )
                .toList(),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: widget.body),
        ],
      ),
    );
  }

  void _showMoreDestinations() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            for (var index = 3; index < widget.destinations.length; index++)
              ListTile(
                selected: index == widget.selectedIndex,
                leading: _destinationIcon(
                  widget.destinations[index],
                  index == widget.selectedIndex,
                ),
                title: Text(widget.destinations[index].label),
                trailing: index == widget.selectedIndex
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onDestinationSelected(index);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactNavigationButton({
    required String label,
    required IconData icon,
    required IconData activeIcon,
    required bool selected,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurface;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.lavender.withValues(alpha: 0.19)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Badge(
                  isLabelVisible: badgeCount > 0,
                  label: Text(badgeCount > 99 ? '99+' : '$badgeCount'),
                  child: Icon(
                    selected ? activeIcon : icon,
                    size: 21,
                    color: selected
                        ? AppColors.orange
                        : foreground.withValues(alpha: 0.68),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactIOSBottomNavigation(
    BuildContext context, {
    required bool isDark,
    required List<LumioNavItem> visibleItems,
    required bool hasMore,
    required bool moreIsSelected,
  }) {
    return _buildGlassNavigationBar(
      isDark: isDark,
      buttons: [
        for (var index = 0; index < visibleItems.length; index++)
          _buildCompactNavigationButton(
            label: visibleItems[index].label,
            icon: visibleItems[index].icon,
            activeIcon: visibleItems[index].activeIcon,
            selected: widget.selectedIndex == index,
            badgeCount: visibleItems[index].showNotificationBadge
                ? notificationCount
                : 0,
            onTap: () => widget.onDestinationSelected(index),
          ),
        if (hasMore)
          _buildCompactNavigationButton(
            label: 'More',
            icon: Icons.more_horiz,
            activeIcon: Icons.more_horiz,
            selected: moreIsSelected,
            badgeCount: notificationCount,
            onTap: _showMoreDestinations,
          ),
      ],
    );
  }

  Widget _buildCompactLayout(BuildContext context, {required bool isIOS}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shouldShowNavigation = !_hideNavigationForOpenConversation;
    final hasMore = widget.destinations.length > 4;
    final visibleItems = widget.destinations.take(hasMore ? 3 : 4).toList();
    final moreIsSelected =
        hasMore && widget.selectedIndex >= visibleItems.length;
    final selectedBottomIndex = moreIsSelected
        ? visibleItems.length
        : widget.selectedIndex;
    final mediaQuery = MediaQuery.of(context);
    final navigationInset = shouldShowNavigation && isIOS
        ? 96 + mediaQuery.viewPadding.bottom
        : mediaQuery.padding.bottom;
    final contentBottomPadding = mediaQuery.padding.bottom > navigationInset
        ? mediaQuery.padding.bottom
        : navigationInset;
    final iosBottomNavigation = isIOS && shouldShowNavigation
        ? _buildCompactIOSBottomNavigation(
            context,
            isDark: isDark,
            visibleItems: visibleItems,
            hasMore: hasMore,
            moreIsSelected: moreIsSelected,
          )
        : null;
    final bar = NavigationBar(
      height: 64,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      selectedIndex: selectedBottomIndex,
      indicatorColor: AppColors.lavender.withValues(alpha: 0.4),
      onDestinationSelected: (index) {
        if (hasMore && index == visibleItems.length) {
          _showMoreDestinations();
        } else {
          widget.onDestinationSelected(index);
        }
      },
      destinations: [
        for (final item in visibleItems)
          NavigationDestination(
            icon: _destinationIcon(item, false),
            selectedIcon: _destinationIcon(item, true),
            label: item.label,
          ),
        if (hasMore)
          NavigationDestination(
            icon: Badge(
              isLabelVisible: notificationCount > 0,
              label: Text(
                notificationCount > 99 ? '99+' : '$notificationCount',
              ),
              child: const Icon(Icons.more_horiz),
            ),
            label: 'More',
          ),
      ],
    );

    return Scaffold(
      extendBody: isIOS && shouldShowNavigation,
      appBar: AppBar(
        backgroundColor: _pageHeadingBackground(context),
        systemOverlayStyle: _pageSystemOverlayStyle(context),
        title: _buildHeading(context),
        actions: _buildCommonActions(context, isDark),
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.lavender,
                  child: Text(
                    widget.user.fullName.isNotEmpty
                        ? widget.user.fullName[0].toUpperCase()
                        : 'L',
                    style: const TextStyle(color: AppColors.charcoal),
                  ),
                ),
                title: Text(widget.user.fullName),
                subtitle: Text(widget.user.role.displayName),
              ),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.destinations.length,
                  itemBuilder: (context, index) {
                    final item = widget.destinations[index];
                    return ListTile(
                      selected: index == widget.selectedIndex,
                      leading: _destinationIcon(
                        item,
                        index == widget.selectedIndex,
                      ),
                      title: Text(item.label),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onDestinationSelected(index);
                      },
                    );
                  },
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign Out'),
                onTap: () => ref.read(authRepositoryProvider).signOut(),
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: mediaQuery.copyWith(
                padding: mediaQuery.padding.copyWith(
                  bottom: contentBottomPadding,
                ),
              ),
              child: widget.body,
            ),
          ),
          if (iosBottomNavigation != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: iosBottomNavigation,
            ),
        ],
      ),
      bottomNavigationBar: shouldShowNavigation && !isIOS ? bar : null,
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: _pageHeadingBackground(context),
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
      ),
      child: Row(
        children: [
          _buildHeading(context),
          const Spacer(),
          ...?widget.headerActions,
        ],
      ),
    );
  }

  List<Widget> _buildCommonActions(BuildContext context, bool isDark) {
    return [...?widget.headerActions, _buildAccountMenu(isDark)];
  }
}

enum _AccountAction { toggleTheme, signOut }

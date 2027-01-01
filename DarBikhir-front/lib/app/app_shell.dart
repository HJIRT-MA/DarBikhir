import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_controller.dart';
import '../features/dar_ai/presentation/open_dar_ai.dart';
import '../features/explore/presentation/explore_theme.dart';
import '../features/explore/presentation/widgets/explore_drawer.dart';
import '../features/notifications/presentation/notification_controllers.dart';
import '../shared/tab_scope.dart';
import 'app_navigation_bar.dart';
import 'router.dart';

/// Around every page except the sign-in ones: the navigation bar, the menu and the messages.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.navigation,
    required this.authController,
    required this.unreadController,
  });

  /// In the order of the branches of the router.
  static const tabs = [
    AppTab(
      route: AppRoutes.explore,
      label: 'Explorer',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
    ),
    AppTab(
      route: AppRoutes.community,
      label: 'Communautés',
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded,
    ),
    AppTab(
      route: AppRoutes.darAi,
      label: darAiName,
      icon: Icons.auto_awesome_outlined,
      selectedIcon: darAiIcon,
    ),
    AppTab(
      route: AppRoutes.messages,
      label: 'Messages',
      icon: Icons.chat_bubble_outline_rounded,
      selectedIcon: Icons.chat_bubble_rounded,
    ),
    AppTab(
      route: AppRoutes.profile,
      label: 'Compte',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  final String location;
  final StatefulNavigationShell navigation;
  final AuthController authController;
  final UnreadCountController unreadController;

  /// The back button of the phone: the first page of the tab, then the map, then out of the app.
  void _goBack() {
    final index = navigation.currentIndex;
    navigation.goBranch(
      location == tabs[index].route ? 0 : index,
      initialLocation: location != tabs[index].route,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context);
    final isTyping = screen.viewInsets.bottom > 0;
    final space = AppNavigationBar.spaceOn(screen);
    final isMap = location == AppRoutes.explore;

    return PopScope(
      canPop: isMap,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      // Short messages appear above the bar, or above the keyboard.
      child: MediaQuery(
        data: screen.copyWith(
          viewPadding: screen.viewPadding.copyWith(
            bottom: isTyping ? screen.viewInsets.bottom : space,
          ),
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          // A swipe from the edge moves the map.
          drawerEnableOpenDragGesture: false,
          drawer: Theme(
            data: exploreTheme(),
            child: ExploreDrawer(
              authController: authController,
              unreadController: unreadController,
            ),
          ),
          body: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              SizedBox.expand(
                // For a page, the bar is like the buttons of the phone: nothing goes under it.
                child: MediaQuery(
                  data: screen.copyWith(
                    padding: isTyping
                        ? null
                        : screen.padding.copyWith(bottom: space),
                    viewPadding: screen.viewPadding.copyWith(bottom: space),
                  ),
                  child: navigation,
                ),
              ),
              if (!isTyping)
                MediaQuery(
                  data: screen,
                  child: Theme(
                    // The map is dark, the rest of the app is light.
                    data: isMap ? exploreTheme() : Theme.of(context),
                    child: AppNavigationBar(
                      tabs: tabs,
                      selectedIndex: navigation.currentIndex,
                      // A second touch goes back to the first page of the tab.
                      onSelected: (index) => navigation.goBranch(
                        index,
                        initialLocation: index == navigation.currentIndex,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every tab stays alive with its pages, its texts and its position; only one is on the screen.
class AppTabs extends StatelessWidget {
  const AppTabs({
    super.key,
    required this.currentIndex,
    required this.changes,
    required this.children,
  });

  final int currentIndex;
  final ValueListenable<int> changes;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IndexedStack(
        index: currentIndex,
        sizing: StackFit.expand,
        children: [
          for (final (index, child) in children.indexed)
            TabScope(
              isActive: index == currentIndex,
              changes: changes,
              child: TickerMode(enabled: index == currentIndex, child: child),
            ),
        ],
      );
}

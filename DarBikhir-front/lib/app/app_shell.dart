import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_controller.dart';
import 'router.dart';
import 'theme.dart';

/// Bottom navigation of the main screens, for visitors and signed-in users.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.currentLocation,
    required this.authController,
    required this.child,
  });

  final String currentLocation;
  final AuthController authController;
  final Widget child;

  List<_Destination> _destinations() {
    final profile = authController.state.profile;
    return [
      const _Destination(
        route: AppRoutes.explore,
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore_rounded,
        label: 'Explorer',
      ),
      const _Destination(
        route: AppRoutes.community,
        icon: Icons.forum_outlined,
        selectedIcon: Icons.forum_rounded,
        label: 'Communauté',
      ),
      const _Destination(
        route: AppRoutes.favorites,
        icon: Icons.favorite_border_rounded,
        selectedIcon: Icons.favorite_rounded,
        label: 'Favoris',
      ),
      if (profile != null && profile.canPublishListings)
        const _Destination(
          route: AppRoutes.myListings,
          icon: Icons.home_work_outlined,
          selectedIcon: Icons.home_work_rounded,
          label: 'Annonces',
        ),
      if (profile != null)
        const _Destination(
          route: AppRoutes.profile,
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          label: 'Profil',
        )
      else
        const _Destination(
          route: AppRoutes.welcome,
          icon: Icons.login_rounded,
          selectedIcon: Icons.login_rounded,
          label: 'Connexion',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        final destinations = _destinations();
        // The list is the other view of the map.
        final location = currentLocation == AppRoutes.listings
            ? AppRoutes.explore
            : currentLocation;
        final index = destinations
            .indexWhere((destination) => destination.route == location);

        return Scaffold(
          body: child,
          bottomNavigationBar: NavigationBar(
            // The public profile and the session screens belong to the last tab.
            selectedIndex: index == -1 ? destinations.length - 1 : index,
            backgroundColor: DarBikhirColors.surface,
            indicatorColor: DarBikhirColors.lightGreen,
            onDestinationSelected: (selected) =>
                context.go(destinations[selected].route),
            destinations: [
              for (final destination in destinations)
                NavigationDestination(
                  icon: Icon(destination.icon),
                  selectedIcon: Icon(
                    destination.selectedIcon,
                    color: DarBikhirColors.primaryGreen,
                  ),
                  label: destination.label,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Destination {
  const _Destination({
    required this.route,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final String route;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';

class AuthenticatedShell extends StatelessWidget {
  const AuthenticatedShell({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  int get _selectedIndex {
    if (currentLocation == AppRoutes.publicProfile) return 1;
    if (currentLocation == AppRoutes.session) return 2;
    return 0;
  }

  void _onSelectTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go(AppRoutes.profile);
      case 1:
        context.go(AppRoutes.publicProfile);
      case 2:
        context.go(AppRoutes.session);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: DarBikhirColors.surface,
        indicatorColor: DarBikhirColors.lightGreen,
        onDestinationSelected: (index) => _onSelectTab(context, index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(
              Icons.person_rounded,
              color: DarBikhirColors.primaryGreen,
            ),
            label: 'Profil',
          ),
          NavigationDestination(
            icon: Icon(Icons.public_outlined),
            selectedIcon: Icon(
              Icons.public_rounded,
              color: DarBikhirColors.primaryGreen,
            ),
            label: 'Profil public',
          ),
          NavigationDestination(
            icon: Icon(Icons.verified_user_outlined),
            selectedIcon: Icon(
              Icons.verified_user_rounded,
              color: DarBikhirColors.primaryGreen,
            ),
            label: 'Session',
          ),
        ],
      ),
    );
  }
}

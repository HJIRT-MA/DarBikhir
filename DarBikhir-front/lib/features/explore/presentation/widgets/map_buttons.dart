import 'package:flutter/material.dart';

import '../../../../core/config/map_config.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../notifications/presentation/notification_controllers.dart';
import '../explore_theme.dart';

class MapCircleButton extends StatelessWidget {
  const MapCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isBusy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => Material(
        color: ExploreColors.surface,
        shape: const CircleBorder(),
        elevation: 4,
        child: IconButton(
          onPressed: isBusy ? null : onPressed,
          tooltip: tooltip,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          color: ExploreColors.text,
          icon: isBusy
              ? const Icon(Icons.more_horiz_rounded)
              : Icon(icon),
        ),
      );
}

/// Credits of the map images: they must stay visible.
class MapCredits extends StatelessWidget {
  const MapCredits({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(color: Color(0xB3121716)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Text(
            MapConfig.attribution,
            style: TextStyle(color: ExploreColors.mutedText, fontSize: 10),
          ),
        ),
      );
}

/// Opens the menu; the dot tells that a notification waits inside.
class MapMenuButton extends StatelessWidget {
  const MapMenuButton({
    super.key,
    required this.authController,
    required this.unreadController,
    required this.onPressed,
  });

  final AuthController authController;
  final UnreadCountController unreadController;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([authController, unreadController]),
        builder: (context, _) {
          final count = authController.state.isAuthenticated
              ? unreadController.count
              : 0;
          return Badge(
            isLabelVisible: count > 0,
            backgroundColor: ExploreColors.alert,
            textColor: ExploreColors.ink,
            offset: const Offset(-2, 0),
            largeSize: 20,
            label: const Text(
              '!',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            child: MapCircleButton(
              icon: Icons.menu_rounded,
              tooltip: count == 0
                  ? 'Menu'
                  : count == 1
                      ? 'Menu (1 notification non lue)'
                      : 'Menu ($count notifications non lues)',
              onPressed: onPressed,
            ),
          );
        },
      );
}

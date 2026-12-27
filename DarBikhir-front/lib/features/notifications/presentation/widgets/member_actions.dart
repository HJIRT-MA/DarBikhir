import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../notification_controllers.dart';

/// Messages and notifications, at the top of the first screen. Hidden for visitors.
class MemberActions extends StatelessWidget {
  const MemberActions({
    super.key,
    required this.authController,
    required this.unreadController,
  });

  final AuthController authController;
  final UnreadCountController unreadController;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([authController, unreadController]),
        builder: (context, _) {
          if (!authController.state.isAuthenticated) {
            return const SizedBox.shrink();
          }
          final count = unreadController.count;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => context.push(AppRoutes.messages),
                tooltip: 'Messages',
                icon: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              IconButton(
                onPressed: () => context.push(AppRoutes.notifications),
                tooltip: count == 0
                    ? 'Notifications'
                    : 'Notifications ($count non lues)',
                icon: Badge(
                  isLabelVisible: count > 0,
                  label: Text(count > 99 ? '99+' : '$count'),
                  child: const Icon(Icons.notifications_none_rounded),
                ),
              ),
            ],
          );
        },
      );
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import 'auth_controller.dart';

/// Returns true for a signed-in user; invites a visitor to sign in otherwise.
bool requireSignIn(
  BuildContext context,
  AuthController authController,
  String message,
) {
  if (authController.state.isAuthenticated) {
    return true;
  }
  final router = GoRouter.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: 'Se connecter',
          onPressed: () => router.go(AppRoutes.welcome),
        ),
      ),
    );
  return false;
}

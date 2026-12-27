import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Opened from a link, a screen has nothing to go back to: offers its parent instead.
/// Returns null when the usual back arrow works.
Widget? backOrHomeButton(
  BuildContext context, {
  required String route,
  required String tooltip,
}) =>
    context.canPop()
        ? null
        : IconButton(
            onPressed: () => context.go(route),
            tooltip: tooltip,
            icon: const Icon(Icons.home_outlined),
          );

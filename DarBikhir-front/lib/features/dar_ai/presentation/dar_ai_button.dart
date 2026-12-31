import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';

/// The only way to DarAI: every button of the app opens the same screen and the same conversation.
void openDarAi(BuildContext context, {String? question}) =>
    context.push(AppRoutes.darAi, extra: question);

/// In the top bar of the main screens; the map has the same one above it.
class DarAiButton extends StatelessWidget {
  const DarAiButton({super.key});

  static const icon = Icons.auto_awesome_rounded;
  static const label = 'DarAI';

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: () => openDarAi(context),
        tooltip: label,
        icon: const Icon(icon),
      );
}

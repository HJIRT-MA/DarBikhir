import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';

/// Every message costs a search or a contact, so the assistant is for members.
void openAssistant(BuildContext context, AuthController authController) {
  if (requireSignIn(
    context,
    authController,
    'Connectez-vous pour parler à l’assistant.',
  )) {
    context.push(AppRoutes.assistant);
  }
}

/// In the top bar of the main screens; the map has the same one above it.
class AssistantButton extends StatelessWidget {
  const AssistantButton({super.key, required this.authController});

  static const icon = Icons.support_agent_rounded;
  static const label = 'Assistant';

  final AuthController authController;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: () => openAssistant(context, authController),
        tooltip: label,
        icon: const Icon(icon),
      );
}

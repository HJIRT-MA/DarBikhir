import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import 'auth_controller.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.controller,
  });

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;

        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 64,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          children: [
                            const SizedBox(height: 24),
                            _DarBikhirLogo(),
                            const SizedBox(height: 24),
                            Text(
                              'DarBikhir',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: DarBikhirColors.darkGreen,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Votre logement, votre communauté.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: DarBikhirColors.primaryGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: DarBikhirColors.lightGreen,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                "Découvrez une nouvelle façon de vivre l'immobilier au Maroc.",
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: DarBikhirColors.darkGreen,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (state.errorMessage != null) ...[
                              ErrorMessage(
                                message: state.errorMessage!,
                                onDismiss: controller.clearError,
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (state.isReconnecting) ...[
                              Text(
                                'Votre session est conservée : reconnexion automatique…',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            PrimaryButton(
                              label: 'Se connecter',
                              icon: Icons.login_rounded,
                              isLoading: state.isBusy,
                              onPressed: controller.login,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: state.isBusy ? null : controller.register,
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                              label: const Text('Créer un compte'),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: state.isBusy
                                  ? null
                                  : () => context.go(AppRoutes.explore),
                              icon: const Icon(Icons.explore_outlined, size: 18),
                              label: const Text('Continuer en tant que visiteur'),
                            ),
                            TextButton.icon(
                              onPressed: state.isBusy
                                  ? null
                                  : () => context.go(AppRoutes.about),
                              icon: const Icon(Icons.info_outline_rounded, size: 18),
                              label: const Text('À propos & sécurité'),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.verified_user_outlined,
                                  size: 16,
                                  color: DarBikhirColors.goldAccent,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Authentification sécurisée via Keycloak (OIDC + PKCE)',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _DarBikhirLogo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 92,
      height: 92,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            DarBikhirColors.primaryGreen,
            DarBikhirColors.darkGreen,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: DarBikhirColors.primaryGreen.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(
            Icons.home_work_rounded,
            size: 46,
            color: Colors.white,
          ),
          Positioned(
            right: 14,
            bottom: 14,
            child: Container(
              width: 14,
              height: 14,
              decoration: const BoxDecoration(
                color: DarBikhirColors.goldAccent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../models/user_profile.dart';
import 'auth_controller.dart';

class SessionSecurityScreen extends StatefulWidget {
  const SessionSecurityScreen({
    super.key,
    required this.controller,
  });

  final AuthController controller;

  @override
  State<SessionSecurityScreen> createState() => _SessionSecurityScreenState();
}

class _SessionSecurityScreenState extends State<SessionSecurityScreen> {
  bool _isTestingAdmin = false;
  String? _adminError;
  List<UserProfile>? _adminUsers;

  Future<void> _testAdminEndpoint() async {
    setState(() {
      _isTestingAdmin = true;
      _adminError = null;
      _adminUsers = null;
    });
    try {
      final users = await widget.controller.fetchAdminUsers();
      if (!mounted) return;
      setState(() {
        _adminUsers = users;
        _isTestingAdmin = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _adminError = e.message;
        _isTestingAdmin = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _adminError = 'Erreur lors du test de l’endpoint administrateur.';
        _isTestingAdmin = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final profile = state.profile;
        final roles = profile?.roles ?? const <String>[];
        final roleLabels = roles.isEmpty
            ? UserProfile.roleLabelFor('USER')
            : roles.map(UserProfile.roleLabelFor).join(', ');

        return Scaffold(
          appBar: AppBar(
            title: const Text('Session & Accès'),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'État de la session OIDC',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: DarBikhirColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Authentifié via Keycloak (PKCE S256). Les jetons sont stockés localement et validés par Spring Security.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Chip(
                                avatar: const Icon(
                                  Icons.security_rounded,
                                  size: 18,
                                  color: DarBikhirColors.primaryGreen,
                                ),
                                label: Text('Rôles : $roleLabels'),
                                backgroundColor: DarBikhirColors.lightGreen,
                                side: BorderSide.none,
                              ),
                              if (profile != null)
                                Chip(
                                  avatar: const Icon(
                                    Icons.verified_outlined,
                                    size: 18,
                                    color: DarBikhirColors.goldAccent,
                                  ),
                                  label: Text('Statut : ${profile.statusLabel}'),
                                  backgroundColor: DarBikhirColors.goldAccent
                                      .withValues(alpha: 0.14),
                                  side: BorderSide.none,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Contrôle d’accès RBAC (Spring Boot)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: DarBikhirColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Vérifiez la réponse réelle de GET /api/v1/admin/users : 200 OK pour ADMIN, 403 Accès refusé sinon.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_adminError != null) ...[
                            ErrorMessage(
                              message: _adminError!,
                              onDismiss: () => setState(() => _adminError = null),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_adminUsers != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: DarBikhirColors.lightGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Accès ADMIN autorisé (${_adminUsers!.length} utilisateur(s) chargés).',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: DarBikhirColors.primaryGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          OutlinedButton.icon(
                            onPressed:
                                _isTestingAdmin ? null : _testAdminEndpoint,
                            icon: _isTestingAdmin
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.admin_panel_settings_outlined),
                            label: const Text('Tester l’accès Administrateur'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Retour à Mon profil',
                    icon: Icons.person_outline_rounded,
                    onPressed: () => context.go(AppRoutes.profile),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppRoutes.publicProfile),
                    icon: const Icon(Icons.public_outlined),
                    label: const Text('Voir mon profil public'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: state.isBusy ? null : widget.controller.logout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Se déconnecter'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

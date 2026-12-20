import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/primary_button.dart';
import '../models/public_user_profile.dart';
import 'auth_controller.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.controller,
  });

  final AuthController controller;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  PublicUserProfile? _publicProfile;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await widget.controller.fetchOwnPublicProfile();
      if (!mounted) return;
      setState(() {
        _publicProfile = result;
        _isLoading = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de charger le profil public.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final publicProfile = _publicProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil public'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const LoadingIndicator(
                message: 'Chargement de l’aperçu public...',
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_errorMessage != null) ...[
                      ErrorMessage(
                        message: _errorMessage!,
                        onDismiss: () => setState(() => _errorMessage = null),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (publicProfile != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: DarBikhirColors.lightGreen,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Visible publiquement (GET /public-profile)',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: DarBikhirColors.primaryGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              _PublicRow(
                                icon: Icons.person_outline_rounded,
                                label: 'Nom affiché',
                                value: publicProfile.fullName,
                              ),
                              const Divider(height: 20),
                              _PublicRow(
                                icon: Icons.location_city_outlined,
                                label: 'Ville',
                                value: publicProfile.city?.isNotEmpty == true
                                    ? publicProfile.city!
                                    : 'Non renseignée',
                              ),
                              const Divider(height: 20),
                              _PublicRow(
                                icon: Icons.fingerprint_rounded,
                                label: 'Identifiant public',
                                value: publicProfile.id,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Confidentialité : votre e-mail, numéro de téléphone et identifiant Keycloak ne sont jamais exposés sur cet endpoint.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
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
                      onPressed: () => context.go(AppRoutes.session),
                      icon: const Icon(Icons.verified_user_outlined),
                      label: const Text('Aller à Session & Accès'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _PublicRow extends StatelessWidget {
  const _PublicRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: DarBikhirColors.primaryGreen),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: DarBikhirColors.darkGreen,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

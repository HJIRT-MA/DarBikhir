import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/error_message.dart';
import '../models/user_profile.dart';
import 'auth_controller.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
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
        final profile = state.profile;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Mon profil'),
            actions: [
              IconButton(
                onPressed: state.isBusy ? null : controller.refreshProfile,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Actualiser le profil',
              ),
            ],
          ),
          body: SafeArea(
            child: profile == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.errorMessage != null) ...[
                          ErrorMessage(
                            message: state.errorMessage!,
                            onDismiss: controller.clearError,
                          ),
                          const SizedBox(height: 16),
                        ],
                        _HeaderCard(profile: profile, theme: theme),
                        const SizedBox(height: 16),
                        _DetailsCard(profile: profile, theme: theme),
                        const SizedBox(height: 24),
                        OutlinedButton.icon(
                          onPressed: state.isBusy ? null : controller.logout,
                          icon: state.isBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.logout_rounded),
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

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.profile,
    required this.theme,
  });

  final UserProfile profile;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final displayName =
        profile.fullName.isNotEmpty ? profile.fullName : 'Utilisateur DarBikhir';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: DarBikhirColors.lightGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Bienvenue sur DarBikhir',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: DarBikhirColors.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 16),
            CircleAvatar(
              radius: 36,
              backgroundColor: DarBikhirColors.primaryGreen,
              child: Text(
                _initialsFor(displayName),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              displayName,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: DarBikhirColors.darkGreen,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              profile.email?.isNotEmpty == true
                  ? profile.email!
                  : 'Adresse e-mail non renseignée',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                Chip(
                  avatar: const Icon(
                    Icons.badge_outlined,
                    size: 18,
                    color: DarBikhirColors.primaryGreen,
                  ),
                  label: Text(profile.primaryRoleLabel),
                  backgroundColor: DarBikhirColors.lightGreen,
                  side: BorderSide.none,
                ),
                Chip(
                  avatar: Icon(
                    profile.isSuspended
                        ? Icons.block_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                    color: profile.isSuspended
                        ? theme.colorScheme.error
                        : DarBikhirColors.goldAccent,
                  ),
                  label: Text('Statut : ${profile.statusLabel}'),
                  backgroundColor: profile.isSuspended
                      ? theme.colorScheme.errorContainer
                      : DarBikhirColors.goldAccent.withValues(alpha: 0.14),
                  side: BorderSide.none,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _initialsFor(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'D';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.profile,
    required this.theme,
  });

  final UserProfile profile;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final roleLabels = profile.roles.isEmpty
        ? UserProfile.roleLabelFor('USER')
        : profile.roles.map(UserProfile.roleLabelFor).join(', ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Informations du compte',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: DarBikhirColors.darkGreen,
              ),
            ),
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.person_outline_rounded,
              label: 'Nom complet',
              value: profile.fullName,
            ),
            const Divider(height: 20),
            _InfoRow(
              icon: Icons.email_outlined,
              label: 'E-mail',
              value: profile.email?.isNotEmpty == true
                  ? profile.email!
                  : 'Non renseigné',
            ),
            const Divider(height: 20),
            _InfoRow(
              icon: Icons.security_rounded,
              label: 'Rôle',
              value: roleLabels,
            ),
            const Divider(height: 20),
            _InfoRow(
              icon: Icons.verified_outlined,
              label: 'Statut du compte',
              value: profile.statusLabel,
            ),
            if (profile.city?.isNotEmpty == true) ...[
              const Divider(height: 20),
              _InfoRow(
                icon: Icons.location_city_outlined,
                label: 'Ville',
                value: profile.city!,
              ),
            ],
            if (profile.phone?.isNotEmpty == true) ...[
              const Divider(height: 20),
              _InfoRow(
                icon: Icons.phone_outlined,
                label: 'Téléphone',
                value: profile.phone!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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

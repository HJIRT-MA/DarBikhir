import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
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
                        PrimaryButton(
                          label: 'Modifier le profil',
                          icon: Icons.edit_outlined,
                          isLoading: false,
                          onPressed: state.isBusy || profile.isSuspended
                              ? null
                              : () => _openEditSheet(context, profile),
                        ),
                        if (profile.primaryRoleCode == 'USER' &&
                            !profile.isSuspended) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: state.isBusy
                                ? null
                                : () => _confirmBecomeOwner(context),
                            icon: const Icon(Icons.home_work_outlined),
                            label: const Text('Devenir propriétaire'),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => context.push(AppRoutes.favorites),
                          icon: const Icon(Icons.favorite_border_rounded),
                          label: const Text('Mes favoris'),
                        ),
                        if (profile.canPublishListings) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => context.push(AppRoutes.myListings),
                            icon: const Icon(Icons.home_work_outlined),
                            label: const Text('Mes annonces'),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.push(AppRoutes.notifications),
                          icon: const Icon(Icons.notifications_none_rounded),
                          label: const Text('Notifications'),
                        ),
                        if (!profile.isSuspended) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () =>
                                context.push(AppRoutes.semsarApplication),
                            icon: const Icon(Icons.verified_outlined),
                            label: const Text('Vérification semsar'),
                          ),
                        ],
                        if (profile.isSemsar) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => context.push(AppRoutes.pro),
                            icon: const Icon(Icons.work_outline_rounded),
                            label: const Text('Espace pro'),
                          ),
                        ],
                        if (profile.canModerate) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () =>
                                context.push(AppRoutes.verifications),
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Vérifications des semsars'),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => context.push(AppRoutes.moderation),
                            icon: const Icon(Icons.shield_outlined),
                            label: const Text('Modération'),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: state.isBusy
                              ? null
                              : () => context.push(AppRoutes.publicProfile),
                          icon: const Icon(Icons.public_outlined),
                          label: const Text('Voir mon profil public'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: state.isBusy
                              ? null
                              : () => context.push(AppRoutes.session),
                          icon: const Icon(Icons.verified_user_outlined),
                          label: const Text('Session & Accès'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: state.isBusy ? null : controller.logout,
                          icon: state.isBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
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

  Future<void> _confirmBecomeOwner(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Devenir propriétaire ?'),
        content: const Text(
          'Votre compte recevra le rôle Propriétaire, nécessaire pour publier et gérer des annonces.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await controller.becomeOwner();
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rôle propriétaire activé.'),
          backgroundColor: DarBikhirColors.primaryGreen,
        ),
      );
    }
  }

  Future<void> _openEditSheet(BuildContext context, UserProfile profile) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: DarBikhirColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _EditProfileSheet(
        controller: controller,
        profile: profile,
      ),
    );

    if (updated == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil mis à jour avec succès.'),
          backgroundColor: DarBikhirColors.primaryGreen,
        ),
      );
    }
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
    final displayName = profile.fullName.isNotEmpty
        ? profile.fullName
        : 'Utilisateur DarBikhir';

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
            const Divider(height: 20),
            _InfoRow(
              icon: Icons.location_city_outlined,
              label: 'Ville',
              value: profile.city?.isNotEmpty == true
                  ? profile.city!
                  : 'Non renseignée',
            ),
            const Divider(height: 20),
            _InfoRow(
              icon: Icons.phone_outlined,
              label: 'Téléphone',
              value: profile.phone?.isNotEmpty == true
                  ? profile.phone!
                  : 'Non renseigné',
            ),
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

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.controller,
    required this.profile,
  });

  final AuthController controller;
  final UserProfile profile;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  static final _phoneRegex = RegExp(r'^[+0-9 ()-]{6,32}$');

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _cityController;
  late final TextEditingController _phoneController;
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _fullNameController = TextEditingController(text: widget.profile.fullName);
    _cityController = TextEditingController(text: widget.profile.city ?? '');
    _phoneController = TextEditingController(text: widget.profile.phone ?? '');
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _cityController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _submitting) {
      return;
    }
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    final ok = await widget.controller.updateProfile(
      fullName: _fullNameController.text,
      city: _cityController.text,
      phone: _phoneController.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    if (!widget.controller.state.isAuthenticated) {
      Navigator.of(context).pop(false);
      return;
    }
    final err = widget.controller.state.errorMessage;
    widget.controller.clearError();
    setState(() {
      _submitting = false;
      _submitError = err ?? 'Impossible de mettre à jour le profil.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Modifier mon profil',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: DarBikhirColors.darkGreen,
                ),
              ),
              const SizedBox(height: 16),
              if (_submitError != null) ...[
                ErrorMessage(
                  message: _submitError!,
                  onDismiss: () => setState(() => _submitError = null),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _fullNameController,
                enabled: !_submitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nom complet',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.length < 2 || trimmed.length > 150) {
                    return 'Le nom complet doit contenir entre 2 et 150 caractères.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cityController,
                enabled: !_submitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Ville',
                  hintText: 'Ex : Casablanca, Rabat, Marrakech',
                  prefixIcon: Icon(Icons.location_city_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if ((value?.trim().length ?? 0) > 100) {
                    return 'La ville ne doit pas dépasser 100 caractères.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                enabled: !_submitting,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  hintText: '+212 6 00 00 00 00',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isNotEmpty && !_phoneRegex.hasMatch(trimmed)) {
                    return 'Format de téléphone invalide (6 à 32 caractères).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Enregistrer',
                icon: Icons.check_rounded,
                isLoading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

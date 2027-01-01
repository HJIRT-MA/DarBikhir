import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../community/presentation/community_actions.dart';
import '../../../dar_ai/presentation/open_dar_ai.dart';
import '../../../notifications/presentation/notification_controllers.dart';
import '../explore_theme.dart';

/// The other parts of the app; each entry follows the same roles as its screen.
class ExploreDrawer extends StatelessWidget {
  const ExploreDrawer({
    super.key,
    required this.authController,
    required this.unreadController,
  });

  final AuthController authController;
  final UnreadCountController unreadController;

  @override
  Widget build(BuildContext context) => Drawer(
        backgroundColor: ExploreColors.background,
        // The clock of the phone is above this dark menu.
        child: AnnotatedRegion(
          value: SystemUiOverlayStyle.light
              .copyWith(statusBarColor: Colors.transparent),
          child: SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([authController, unreadController]),
              builder: (context, _) => _buildEntries(context),
            ),
          ),
        ),
      );

  Widget _buildEntries(BuildContext context) {
    final profile = authController.state.profile;
    final unread = unreadController.count;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile == null
                    ? 'Bienvenue sur DarBikhir'
                    : profile.fullName.isEmpty
                        ? 'Utilisateur DarBikhir'
                        : profile.fullName,
                style: const TextStyle(
                  color: ExploreColors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                profile == null
                    ? 'Vous naviguez en tant que visiteur'
                    : '${profile.primaryRoleLabel} · Compte ${profile.statusLabel.toLowerCase()}',
                style: const TextStyle(color: ExploreColors.mutedText),
              ),
            ],
          ),
        ),
        if (profile == null)
          _entry(
            context,
            Icons.login_rounded,
            'Se connecter',
            () => context.go(AppRoutes.welcome),
          )
        else ...[
          _entry(
            context,
            Icons.person_outline_rounded,
            'Profil et compte',
            () => context.go(AppRoutes.profile),
          ),
          _entry(
            context,
            Icons.chat_bubble_outline_rounded,
            'Messages, offres et visites',
            () => context.go(AppRoutes.messages),
          ),
          _entry(
            context,
            Icons.notifications_none_rounded,
            'Notifications',
            () => context.push(AppRoutes.notifications),
            badge: unread,
          ),
        ],
        const Divider(color: ExploreColors.outline),
        _entry(
          context,
          Icons.view_list_rounded,
          'Annonces en liste',
          () => context.go(AppRoutes.listings),
        ),
        _entry(
          context,
          darAiIcon,
          darAiName,
          () => openDarAi(context),
        ),
        _entry(
          context,
          Icons.favorite_border_rounded,
          'Favoris',
          () => context.push(AppRoutes.favorites),
        ),
        if (profile != null && profile.canPublishListings)
          _entry(
            context,
            Icons.home_work_outlined,
            'Mes annonces',
            () => context.push(AppRoutes.myListings),
          ),
        _entry(
          context,
          Icons.forum_outlined,
          'Communautés',
          () => context.go(AppRoutes.community),
        ),
        // A suspended member only sees the status of the account.
        if (profile == null || !profile.isSuspended)
          _entry(
            context,
            Icons.group_add_outlined,
            startCommunityLabel,
            () => startCommunity(context, authController),
          ),
        if (profile != null && !profile.isSuspended) ...[
          const Divider(color: ExploreColors.outline),
          _entry(
            context,
            Icons.verified_outlined,
            'Vérification semsar',
            () => context.push(AppRoutes.semsarApplication),
          ),
          if (profile.isSemsar)
            _entry(
              context,
              Icons.work_outline_rounded,
              'Espace pro et prospects',
              () => context.push(AppRoutes.pro),
            ),
          if (profile.canModerate) ...[
            _entry(
              context,
              Icons.shield_outlined,
              'Modération',
              () => context.push(AppRoutes.moderation),
            ),
            _entry(
              context,
              Icons.fact_check_outlined,
              'Vérifications des semsars',
              () => context.push(AppRoutes.verifications),
            ),
          ],
        ],
        if (profile != null) ...[
          const Divider(color: ExploreColors.outline),
          _entry(context, Icons.logout_rounded, 'Se déconnecter', () async {
            final router = GoRouter.of(context);
            await authController.logout();
            router.go(AppRoutes.welcome);
          }),
        ],
      ],
    );
  }

  Widget _entry(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap, {
    int badge = 0,
  }) =>
      ListTile(
        leading: Icon(icon, color: ExploreColors.mutedText),
        title: Text(label, style: const TextStyle(color: ExploreColors.text)),
        trailing: badge == 0
            ? null
            : Badge(
                backgroundColor: ExploreColors.alert,
                textColor: ExploreColors.ink,
                label: Text(badge > 99 ? '99+' : '$badge'),
              ),
        onTap: () {
          Scaffold.of(context).closeDrawer();
          onTap();
        },
      );
}

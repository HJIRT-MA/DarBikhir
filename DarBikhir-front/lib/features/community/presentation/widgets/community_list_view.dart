import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/tab_scope.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_message.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../auth/presentation/sign_in_prompt.dart';
import '../../data/community_repository.dart';
import '../../models/community.dart';
import '../community_actions.dart';
import 'community_card.dart';

/// Communities grouped by kind, or those that match [query].
class CommunityListView extends StatefulWidget {
  const CommunityListView({
    super.key,
    required this.repository,
    required this.authController,
    this.query = '',
    this.onMembershipChanged,
  });

  final CommunityRepository repository;
  final AuthController authController;
  final String query;
  final VoidCallback? onMembershipChanged;

  @override
  State<CommunityListView> createState() => _CommunityListViewState();
}

class _CommunityListViewState extends State<CommunityListView> {
  List<Community>? _communities;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<Community>? communities;
    String? error;
    try {
      communities =
          await widget.repository.fetchCommunities(query: widget.query);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger les communautés.';
    }
    if (!mounted) return;
    setState(() {
      _communities = communities ?? _communities;
      _errorMessage = error;
    });
  }

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) {
      await _load();
    }
  }

  void _create() {
    if (requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour créer une communauté.',
    )) {
      _open(AppRoutes.newCommunity);
    }
  }

  Future<void> _toggleMembership(Community community) async {
    if (!requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour rejoindre une communauté.',
    )) {
      return;
    }
    await runAction(context, () async {
      final updated = await widget.repository
          .setMembership(community.slug, joined: !community.isJoined);
      if (!mounted) return;
      setState(() {
        _communities = [
          for (final other in _communities ?? const <Community>[])
            other.slug == updated.slug ? updated : other,
        ];
      });
      widget.onMembershipChanged?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final communities = _communities;
    final errorMessage = _errorMessage;
    final theme = Theme.of(context);

    return RefreshOnReturn(
      onReturn: _load,
      child: RefreshIndicator(
        onRefresh: _load,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 88),
              children: [
                if (errorMessage != null) ...[
                  ErrorMessage(message: errorMessage),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Réessayer'),
                  ),
                ] else if (communities == null)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (communities != null) ...[
                  if (communities.isEmpty)
                    const EmptyState(
                      icon: Icons.travel_explore_rounded,
                      title: 'Aucune communauté trouvée',
                      message: 'Essayez un autre nom, ou créez-la.',
                    ),
                  for (final kind in CommunityKind.values)
                    if (communities
                        .any((community) => community.kind == kind)) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          kind.label,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: DarBikhirColors.darkGreen,
                          ),
                        ),
                      ),
                      for (final community in communities)
                        if (community.kind == kind)
                          CommunityCard(
                            community: community,
                            onOpen: () =>
                                _open(AppRoutes.communityPosts(community.slug)),
                            onToggleMembership: () =>
                                _toggleMembership(community),
                          ),
                      const SizedBox(height: 14),
                    ],
                  OutlinedButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Créer une communauté'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

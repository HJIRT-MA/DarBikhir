import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_message.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../data/community_repository.dart';
import '../models/community.dart';
import 'community_actions.dart';
import 'community_controllers.dart';
import 'widgets/community_card.dart';
import 'widgets/post_list_view.dart';

/// One community: what it is about, its rules and its posts.
class CommunityPostsScreen extends StatefulWidget {
  const CommunityPostsScreen({
    super.key,
    required this.slug,
    required this.repository,
    required this.authController,
  });

  final String slug;
  final CommunityRepository repository;
  final AuthController authController;

  @override
  State<CommunityPostsScreen> createState() => _CommunityPostsScreenState();
}

class _CommunityPostsScreenState extends State<CommunityPostsScreen> {
  late final _controller = PostListController(
    repository: widget.repository,
    source: (sort, period, tag, page) => widget.repository.fetchPosts(
      widget.slug,
      sort: sort,
      period: period,
      tag: tag,
      page: page,
    ),
  );
  Community? _community;
  List<CommunityMember> _moderators = const [];

  @override
  void initState() {
    super.initState();
    _controller.refresh();
    _loadCommunity();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadCommunity() async {
    try {
      final community = await widget.repository.fetchCommunity(widget.slug);
      final moderators = await widget.repository.fetchModerators(widget.slug);
      if (mounted) {
        setState(() {
          _community = community;
          _moderators = moderators;
        });
      }
    } on AppException {
      // The list of posts already shows the problem; only the header is missing here.
    }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) {
      await Future.wait([_controller.refresh(), _loadCommunity()]);
    }
  }

  void _write() {
    if (requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour publier.',
    )) {
      _open(AppRoutes.newPost(widget.slug));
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
      if (mounted) {
        setState(() => _community = updated);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final community = _community;
    return Scaffold(
      appBar: AppBar(
        title: Text(community?.name ?? 'Communauté'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.community,
          tooltip: 'Toutes les communautés',
        ),
        actions: [
          if (community != null && community.canModerate) ...[
            IconButton(
              onPressed: () => _open(AppRoutes.editCommunity(widget.slug)),
              tooltip: 'Modifier la communauté',
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              onPressed: () => _open(AppRoutes.moderateCommunity(widget.slug)),
              tooltip: 'Modérer la communauté',
              icon: const Icon(Icons.shield_outlined),
            ),
          ],
        ],
      ),
      floatingActionButton: community != null && community.isBanned
          ? null
          : FloatingActionButton.extended(
              onPressed: _write,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Publier'),
            ),
      body: SafeArea(
        child: PostListView(
          controller: _controller,
          repository: widget.repository,
          authController: widget.authController,
          showTags: true,
          header: community == null ? null : _buildHeader(community),
          emptyState: const EmptyState(
            icon: Icons.forum_outlined,
            title: 'Aucune publication pour le moment',
            message: 'Posez la première question ou partagez votre expérience.',
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Community community) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (community.isBanned) ...[
                  const ErrorMessage(
                    message:
                        'Vous êtes exclu de cette communauté : vous pouvez '
                        'la lire, mais plus y participer.',
                  ),
                  const SizedBox(height: 12),
                ],
                Text(community.description),
                const SizedBox(height: 8),
                // On a small phone with large texts, the button goes under the count.
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.people_outline_rounded, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            community.memberLabel,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      MembershipButton(
                        community: community,
                        onPressed: () => _toggleMembership(community),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (community.rules.isNotEmpty || _moderators.isNotEmpty)
            ExpansionTile(
              title: const Text('Règles et modération'),
              shape: const Border(),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                for (final (index, rule) in community.rules.split('\n').indexed)
                  if (rule.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${index + 1}. ${rule.trim()}'),
                    ),
                Text(
                  _moderators.isEmpty
                      ? 'Modérée par les administrateurs de DarBikhir.'
                      : 'Modérée par ${_moderators.map((m) => m.name).join(', ')}.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../data/community_repository.dart';
import 'community_actions.dart';
import 'community_controllers.dart';
import 'widgets/community_list_view.dart';
import 'widgets/post_list_view.dart';

/// The community tab: the feed of the member, the popular posts and the list of communities.
class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({
    super.key,
    required this.repository,
    required this.authController,
  });

  final CommunityRepository repository;
  final AuthController authController;

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen>
    with SingleTickerProviderStateMixin {
  static const _popular = 1;
  static const _communities = 2;

  late final bool _isMember = widget.authController.state.isAuthenticated;
  late final _tabs = TabController(
    length: 3,
    initialIndex: _isMember ? 0 : _popular,
    vsync: this,
  );
  late final _homePosts = PostListController(
    repository: widget.repository,
    source: (sort, period, _, page) =>
        widget.repository.fetchHome(sort: sort, period: period, page: page),
  );
  late final _popularPosts = PostListController(
    repository: widget.repository,
    source: (sort, period, _, page) =>
        widget.repository.searchPosts(sort: sort, period: period, page: page),
  );

  @override
  void initState() {
    super.initState();
    if (_isMember) {
      _homePosts.refresh();
    }
    _popularPosts.refresh();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _homePosts.dispose();
    _popularPosts.dispose();
    super.dispose();
  }

  void _refreshFeeds() {
    if (!mounted) return;
    if (_isMember) {
      _homePosts.refresh();
    }
    _popularPosts.refresh();
  }

  Future<void> _write() async {
    if (requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour publier.',
    )) {
      await context.push(AppRoutes.newPostAnywhere);
      _refreshFeeds();
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.authController.state.profile?.id;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Communautés'),
        actions: [
          IconButton(
            onPressed: () => context.push(AppRoutes.communitySearch),
            tooltip: 'Rechercher',
            icon: const Icon(Icons.search_rounded),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Plus d’options',
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (open) => open(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: () => startCommunity(context, widget.authController),
                child: const Text(startCommunityLabel),
              ),
              if (userId != null) ...[
                PopupMenuItem(
                  value: () => context.push(AppRoutes.member(userId)),
                  child: const Text('Mon activité'),
                ),
                PopupMenuItem(
                  value: () => context.push(AppRoutes.savedPosts),
                  child: const Text('Publications enregistrées'),
                ),
                PopupMenuItem(
                  value: () => context.push(AppRoutes.blockedMembers),
                  child: const Text('Membres bloqués'),
                ),
              ],
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelPadding: const EdgeInsets.symmetric(horizontal: 8),
          tabs: const [
            Tab(text: 'Accueil'),
            Tab(text: 'Populaire'),
            Tab(text: 'Découvrir'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _write,
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Publier'),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabs,
          children: [
            _isMember ? _buildHome() : _buildSignIn(),
            PostListView(
              controller: _popularPosts,
              repository: widget.repository,
              authController: widget.authController,
              emptyState: const EmptyState(
                icon: Icons.forum_outlined,
                title: 'Aucune publication pour le moment',
                message:
                    'Posez la première question ou partagez votre expérience.',
              ),
            ),
            CommunityListView(
              repository: widget.repository,
              authController: widget.authController,
              onMembershipChanged: _refreshFeeds,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHome() => PostListView(
        controller: _homePosts,
        repository: widget.repository,
        authController: widget.authController,
        emptyState: EmptyState(
          icon: Icons.diversity_3_rounded,
          title: 'Votre fil est vide',
          message:
              'Rejoignez des communautés : leurs publications apparaîtront ici.',
          action: FilledButton(
            onPressed: () => _tabs.animateTo(_communities),
            child: const Text('Voir les communautés'),
          ),
        ),
      );

  Widget _buildSignIn() => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          EmptyState(
            icon: Icons.diversity_3_rounded,
            title: 'Votre fil personnel',
            message:
                'Connectez-vous et rejoignez des communautés pour retrouver '
                'leurs publications ici.',
            action: FilledButton(
              onPressed: () =>
                  context.go(AppRoutes.signIn(AppRoutes.community)),
              child: const Text('Se connecter'),
            ),
          ),
        ],
      );
}

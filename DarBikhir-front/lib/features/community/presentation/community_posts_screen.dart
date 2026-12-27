import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/hidden_notice.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/community_repository.dart';
import '../models/community.dart';
import 'community_controllers.dart';
import 'widgets/sort_selector.dart';
import 'widgets/vote_bar.dart';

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
  late final _controller =
      PostListController(repository: widget.repository, slug: widget.slug);
  Community? _community;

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
      if (mounted) {
        setState(() => _community = community);
      }
    } on AppException {
      // The list of posts already shows the problem; only the title is missing here.
    }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) {
      await _controller.refresh();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_community?.name ?? 'Communauté'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.community,
          tooltip: 'Toutes les communautés',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _write,
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Publier'),
      ),
      body: SafeArea(
        child: PagedListView<Post>(
          controller: _controller,
          moreLabel: 'Afficher plus de publications',
          header: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => SortSelector(
                sort: _controller.sort,
                onChanged: _controller.sortBy,
              ),
            ),
          ),
          emptyState: const EmptyState(
            icon: Icons.forum_outlined,
            title: 'Aucune publication pour le moment',
            message: 'Posez la première question ou partagez votre expérience.',
          ),
          itemBuilder: (context, post) => _PostCard(
            post: post,
            onTap: () => _open(AppRoutes.post(post.id)),
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, required this.onTap});

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: DarBikhirColors.darkGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${post.authorName} · ${formatDate(post.createdAt)}',
                style: theme.textTheme.bodySmall,
              ),
              if (post.isHidden) HiddenNotice(reason: post.hiddenReason),
              const SizedBox(height: 8),
              Text(post.body, maxLines: 3, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 12),
              Row(
                children: [
                  VoteBar(votes: post.votes),
                  const SizedBox(width: 20),
                  const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  const SizedBox(width: 6),
                  Text('${post.commentCount}'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

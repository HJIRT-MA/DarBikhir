import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../shared/widgets/paged_list_view.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../auth/presentation/sign_in_prompt.dart';
import '../../data/community_repository.dart';
import '../../models/post.dart';
import '../community_actions.dart';
import '../community_controllers.dart';
import 'post_card.dart';
import 'sort_selector.dart';

/// A list of posts, with its orders, its votes and its states.
class PostListView extends StatelessWidget {
  const PostListView({
    super.key,
    required this.controller,
    required this.repository,
    required this.authController,
    required this.emptyState,
    this.header,
    this.sorts = PostSort.values,
    this.showTags = false,
  });

  final PostListController controller;
  final CommunityRepository repository;
  final AuthController authController;
  final Widget emptyState;
  final Widget? header;

  /// Empty when the order is fixed.
  final List<PostSort> sorts;
  final bool showTags;

  Future<void> _open(BuildContext context, Post post) async {
    await context.push(AppRoutes.post(post.id));
    if (context.mounted) {
      await controller.refresh();
    }
  }

  void _vote(BuildContext context, Post post, int direction) {
    if (requireSignIn(context, authController, 'Connectez-vous pour voter.')) {
      runAction(context, () => controller.vote(post, direction));
    }
  }

  void _save(BuildContext context, Post post) {
    if (requireSignIn(
      context,
      authController,
      'Connectez-vous pour enregistrer une publication.',
    )) {
      runAction(context, () => controller.toggleSaved(post));
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = authController.state.profile?.id;
    return PagedListView<Post>(
      controller: controller,
      moreLabel: 'Afficher plus de publications',
      autoLoad: true,
      emptyState: emptyState,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?header,
          if (sorts.isNotEmpty) _buildFilters(),
        ],
      ),
      itemBuilder: (context, post) => PostCard(
        post: post,
        repository: repository,
        isAuthor: post.authorId == userId,
        onOpen: () => _open(context, post),
        onVote: (direction) => _vote(context, post, direction),
        onSave: () => _save(context, post),
        onShare: () => sharePost(context, post.id),
      ),
    );
  }

  Widget _buildFilters() => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SortSelector(
                options: sorts,
                selected: controller.sort,
                onChanged: controller.sortBy,
              ),
              if (controller.sort == PostSort.top &&
                  sorts.contains(PostSort.hot))
                SortSelector(
                  options: TopPeriod.values,
                  selected: controller.period,
                  onChanged: controller.limitTo,
                ),
              if (showTags)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final tag in PostTag.values)
                        FilterChip(
                          label: Text(tag.label),
                          selected: tag == controller.tag,
                          onSelected: (selected) =>
                              controller.filterBy(selected ? tag : null),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}

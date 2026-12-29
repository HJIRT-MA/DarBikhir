import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/hidden_notice.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../../shared/widgets/text_prompt_dialog.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../../moderation/data/moderation_repository.dart';
import '../../moderation/models/report.dart';
import '../../moderation/presentation/report_dialog.dart';
import '../data/community_repository.dart';
import '../models/post.dart';
import 'community_actions.dart';
import 'community_controllers.dart';
import 'widgets/comment_tile.dart';
import 'widgets/post_card.dart';
import 'widgets/post_parts.dart';
import 'widgets/sort_selector.dart';
import 'widgets/vote_bar.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.postId,
    required this.repository,
    required this.moderationRepository,
    required this.authController,
  });

  final String postId;
  final CommunityRepository repository;
  final ModerationRepository moderationRepository;
  final AuthController authController;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late final _comments = CommentListController(
    repository: widget.repository,
    postId: widget.postId,
  );
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  Post? _post;
  Comment? _replyingTo;
  bool _isSending = false;
  String? _errorMessage;

  String? get _userId => widget.authController.state.profile?.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comments.dispose();
    _commentController.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    Post? post;
    String? error;
    try {
      post = await widget.repository.fetchPost(widget.postId);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette publication.';
    }
    if (!mounted) return;
    setState(() {
      _post = post ?? _post;
      _errorMessage = error;
    });
    if (post != null) {
      await _comments.refresh();
    }
  }

  /// Runs a change and shows its error. Returns false when it failed.
  Future<bool> _run(Future<void> Function() action, {String? done}) =>
      runAction(context, action, done: done);

  bool _canVote() => requireSignIn(
        context,
        widget.authController,
        'Connectez-vous pour voter.',
      );

  Future<void> _votePost(Post post, int direction) async {
    if (!_canVote()) return;
    await _run(() async {
      final votes = await widget.repository.votePost(post.id, direction);
      if (mounted) {
        setState(() => _post = _post?.copyWith(votes: votes));
      }
    });
  }

  Future<void> _voteComment(Comment comment, int direction) async {
    if (!_canVote()) return;
    await _run(
      () async => _comments.showVotes(
        comment.id,
        await widget.repository.voteComment(comment.id, direction),
      ),
    );
  }

  Future<void> _send() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    final sent = await _run(
      () => widget.repository
          .createComment(widget.postId, text, parentId: _replyingTo?.id),
    );
    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (sent) {
        _replyingTo = null;
      }
    });
    if (sent) {
      _commentController.clear();
      _commentFocus.unfocus();
      await _load();
    }
  }

  void _reply(Comment comment) {
    if (!requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour commenter.',
    )) {
      return;
    }
    setState(() => _replyingTo = comment);
    _commentFocus.requestFocus();
  }

  Future<void> _editComment(Comment comment) async {
    final text = await askForText(
      context,
      title: 'Modifier le commentaire',
      label: 'Commentaire',
      action: 'Enregistrer',
      initialValue: comment.body,
      maxLength: 2000,
    );
    if (text == null) return;
    if (await _run(() => widget.repository.updateComment(comment.id, text))) {
      await _comments.refresh();
    }
  }

  Future<void> _deleteComment(Comment comment) async {
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer ce commentaire ?',
      message: 'Son texte sera effacé définitivement. Les réponses des autres membres restent visibles.',
      action: 'Supprimer',
    );
    if (!confirmed) return;
    if (await _run(() => widget.repository.deleteComment(comment.id))) {
      if (_replyingTo?.id == comment.id) {
        setState(() => _replyingTo = null);
      }
      await _load();
    }
  }

  Future<void> _editPost(Post post) async {
    await context.push(AppRoutes.editPost(post.id));
    if (mounted) {
      await _load();
    }
  }

  Future<void> _deletePost(Post post) async {
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer cette publication ?',
      message: 'Ses commentaires seront aussi supprimés. Cette action est définitive.',
      action: 'Supprimer',
    );
    if (!confirmed) return;
    if (await _run(() => widget.repository.deletePost(post.id)) && mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.communityPosts(post.communitySlug));
      }
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.community);
    }
  }

  Future<void> _toggleSaved(Post post) async {
    if (!requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour enregistrer une publication.',
    )) {
      return;
    }
    await _run(() async {
      await widget.repository.setSaved(post.id, saved: !post.isSaved);
      if (mounted) {
        setState(() => _post = _post?.copyWith(isSaved: !post.isSaved));
      }
    });
  }

  Future<bool> _block(String memberId, String name) => blockMember(
        context,
        authController: widget.authController,
        repository: widget.repository,
        memberId: memberId,
        name: name,
      );

  Future<void> _blockCommentAuthor(Comment comment) async {
    if (await _block(comment.authorId!, comment.authorName) && mounted) {
      await _comments.refresh();
    }
  }

  // --- Moderators of the community ---

  Future<void> _togglePinned(Post post) async {
    if (await _run(
          () => widget.repository.setPinned(post.id, pinned: !post.isPinned),
          done: post.isPinned ? 'Publication désépinglée.' : 'Publication épinglée.',
        ) &&
        mounted) {
      await _load();
    }
  }

  Future<void> _toggleLocked(Post post) async {
    if (await _run(
          () => widget.repository.setLocked(post.id, locked: !post.isLocked),
          done: post.isLocked ? 'Commentaires ouverts.' : 'Commentaires fermés.',
        ) &&
        mounted) {
      await _load();
    }
  }

  Future<String?> _askRemovalReason(String title) => askForText(
        context,
        title: title,
        message: 'Le contenu disparaîtra pour tout le monde. Son auteur verra '
            'votre motif. Vous pourrez le rétablir.',
        label: 'Motif du retrait',
        action: 'Retirer',
      );

  Future<void> _hidePost(Post post) async {
    final reason = await _askRemovalReason('Retirer cette publication ?');
    if (reason == null || !mounted) return;
    if (await _run(
          () => widget.repository.hidePost(post.id, reason),
          done: 'Publication retirée.',
        ) &&
        mounted) {
      _leave();
    }
  }

  Future<void> _hideComment(Comment comment) async {
    final reason = await _askRemovalReason('Retirer ce commentaire ?');
    if (reason == null || !mounted) return;
    if (await _run(
          () => widget.repository.hideComment(comment.id, reason),
          done: 'Commentaire retiré.',
        ) &&
        mounted) {
      await _load();
    }
  }

  Future<void> _ban(String memberId, String name) => banMember(
        context,
        repository: widget.repository,
        slug: _post!.communitySlug,
        memberId: memberId,
        name: name,
      );

  Future<void> _report(ReportTargetType type, String id) => reportContent(
        context,
        authController: widget.authController,
        repository: widget.moderationRepository,
        targetType: type,
        targetId: id,
      );

  @override
  Widget build(BuildContext context) {
    final post = _post;
    final errorMessage = _errorMessage;
    final isAuthor = post != null && post.authorId == _userId;

    return Scaffold(
      appBar: AppBar(
        title: Text(post?.communityName ?? 'Publication'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.community,
          tooltip: 'Toutes les communautés',
        ),
        actions: [
          if (isAuthor) ...[
            if (!post.isHidden)
              IconButton(
                onPressed: () => _editPost(post),
                tooltip: 'Modifier la publication',
                icon: const Icon(Icons.edit_outlined),
              ),
            IconButton(
              onPressed: () => _deletePost(post),
              tooltip: 'Supprimer la publication',
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ] else if (post != null)
            IconButton(
              onPressed: () => _report(ReportTargetType.post, post.id),
              tooltip: 'Signaler la publication',
              icon: const Icon(Icons.flag_outlined),
            ),
          if (post != null && (!isAuthor || post.canModerate))
            _buildMenu(post, isAuthor: isAuthor),
        ],
      ),
      body: SafeArea(
        child: post == null
            ? errorMessage == null
                ? const Center(child: CircularProgressIndicator())
                : Padding(
                    padding: const EdgeInsets.all(20),
                    child: ErrorMessage(message: errorMessage),
                  )
            : Column(
                children: [
                  Expanded(
                    child: PagedListView<Comment>(
                      controller: _comments,
                      moreLabel: 'Afficher plus de commentaires',
                      header: _buildPost(post, isAuthor: isAuthor),
                      emptyState: const EmptyState(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Aucun commentaire',
                        message: 'Soyez le premier à répondre.',
                      ),
                      itemBuilder: (context, comment) => CommentTile(
                        comment: comment,
                        isCollapsed: _comments.isCollapsed,
                        onToggle: _comments.toggleCollapsed,
                        actions: _commentActions(post),
                      ),
                    ),
                  ),
                  if (post.isLocked)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Les modérateurs ont fermé les commentaires.',
                      ),
                    )
                  else if (!post.isHidden)
                    _buildComposer(),
                ],
              ),
      ),
    );
  }

  CommentActions _commentActions(Post post) => CommentActions(
        userId: _userId,
        onVote: _voteComment,
        onReply: post.isHidden || post.isLocked ? null : _reply,
        onEdit: _editComment,
        onDelete: _deleteComment,
        onReport: (comment) => _report(ReportTargetType.comment, comment.id),
        onBlock: _blockCommentAuthor,
        onOpenAuthor: (comment) =>
            context.push(AppRoutes.member(comment.authorId!)),
        onHide: post.canModerate ? _hideComment : null,
        onBan: post.canModerate
            ? (comment) => _ban(comment.authorId!, comment.authorName)
            : null,
      );

  Widget _buildMenu(Post post, {required bool isAuthor}) {
    PopupMenuItem<VoidCallback> item(VoidCallback action, String label) =>
        PopupMenuItem(value: action, child: Text(label));

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Plus d’actions',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (!isAuthor)
          item(
            () async {
              if (await _block(post.authorId, post.authorName) && mounted) {
                _leave();
              }
            },
            'Bloquer ce membre',
          ),
        if (post.canModerate) ...[
          item(
            () => _togglePinned(post),
            post.isPinned ? 'Désépingler' : 'Épingler',
          ),
          item(
            () => _toggleLocked(post),
            post.isLocked ? 'Ouvrir les commentaires' : 'Fermer les commentaires',
          ),
          if (!isAuthor) ...[
            item(() => _hidePost(post), 'Retirer (modération)'),
            item(
              () => _ban(post.authorId, post.authorName),
              'Exclure de la communauté',
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildPost(Post post, {required bool isAuthor}) {
    final theme = Theme.of(context);
    final link = post.linkUrl;
    final listing = post.listing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          post.title,
          style: theme.textTheme.titleLarge?.copyWith(
            color: DarBikhirColors.darkGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
        InkWell(
          onTap: () => context.push(AppRoutes.member(post.authorId)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '${post.authorName} · ${formatDate(post.createdAt)}'
              '${post.isEdited ? ' · modifié' : ''}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ),
        PostLabels(post: post),
        if (post.isHidden) HiddenNotice(reason: post.hiddenReason),
        const SizedBox(height: 14),
        Text(post.body, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
        if (link != null) PostLink(link: link),
        PostPhotos(post: post, repository: widget.repository),
        if (listing != null)
          AttachedListingCard(listing: listing, repository: widget.repository),
        const SizedBox(height: 10),
        Row(
          children: [
            VoteBar(
              votes: post.votes,
              onVote:
                  isAuthor ? null : (direction) => _votePost(post, direction),
            ),
            const Spacer(),
            PostShareButtons(
              isSaved: post.isSaved,
              onSave: () => _toggleSaved(post),
              onShare: () => sharePost(context, post.id),
            ),
          ],
        ),
        const Divider(height: 28),
        Text('Commentaires', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: _comments,
          builder: (context, _) => SortSelector(
            options: ContributionSort.values,
            selected: _comments.sort,
            onChanged: _comments.sortBy,
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _buildComposer() {
    final replyingTo = _replyingTo;
    return Material(
      color: DarBikhirColors.surface,
      elevation: 6,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _userId == null
                ? FilledButton.icon(
                    onPressed: () => context.go(AppRoutes.welcome),
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: const Text('Se connecter pour commenter'),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (replyingTo != null)
                        Row(
                          children: [
                            Expanded(
                              child:
                                  Text('Réponse à ${replyingTo.authorName}'),
                            ),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _replyingTo = null),
                              tooltip: 'Annuler la réponse',
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _commentController,
                              focusNode: _commentFocus,
                              minLines: 1,
                              maxLines: 4,
                              maxLength: 2000,
                              decoration: const InputDecoration(
                                hintText: 'Votre commentaire',
                                counterText: '',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _isSending ? null : _send,
                            tooltip: 'Envoyer',
                            icon: const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

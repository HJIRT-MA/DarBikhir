import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../shared/widgets/hidden_notice.dart';
import '../../../listings/models/listing.dart' show formatDate;
import '../../models/post.dart';
import 'vote_bar.dart';

/// What the reader can do with a comment.
class CommentActions {
  const CommentActions({
    required this.userId,
    required this.onVote,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
    required this.onReport,
    required this.onBlock,
    required this.onOpenAuthor,
    required this.onHide,
    required this.onBan,
  });

  /// Null for a visitor.
  final String? userId;
  final void Function(Comment comment, int direction) onVote;

  /// Null when nobody can answer any more.
  final ValueChanged<Comment>? onReply;
  final ValueChanged<Comment> onEdit;
  final ValueChanged<Comment> onDelete;
  final ValueChanged<Comment> onReport;
  final ValueChanged<Comment> onBlock;
  final ValueChanged<Comment> onOpenAuthor;

  /// Null for those who do not moderate the community.
  final ValueChanged<Comment>? onHide;
  final ValueChanged<Comment>? onBan;
}

/// A comment and all its replies. Each one can be folded with what is under it.
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.actions,
    required this.isCollapsed,
    required this.onToggle,
  });

  /// The server refuses deeper replies.
  static const _maxDepth = 10;

  /// From there on, the lines get too short on a phone to move further right.
  static const _maxIndentedDepth = 5;

  final Comment comment;
  final CommentActions actions;
  final bool Function(Comment comment) isCollapsed;
  final ValueChanged<Comment> onToggle;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
          child: _buildBranch(context, comment, 0),
        ),
      );

  Widget _buildBranch(BuildContext context, Comment comment, int depth) {
    final isFolded = isCollapsed(comment);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context, comment, isFolded: isFolded),
        if (!isFolded) ...[
          if (!comment.isRemoved) _buildContent(comment, depth),
          for (final reply in comment.replies)
            Container(
              key: ValueKey(reply.id),
              margin: EdgeInsetsDirectional.only(
                start: depth < _maxIndentedDepth ? 4 : 0,
                top: 8,
              ),
              padding: EdgeInsetsDirectional.only(
                start: depth < _maxIndentedDepth ? 10 : 4,
              ),
              decoration: const BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: DarBikhirColors.lightGreen, width: 3),
                ),
              ),
              child: _buildBranch(context, reply, depth + 1),
            ),
        ],
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    Comment comment, {
    required bool isFolded,
  }) {
    final style = Theme.of(context).textTheme.bodySmall;
    final hidden = comment.replyCount;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => onToggle(comment),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Icon(
                    isFolded
                        ? Icons.add_circle_outline_rounded
                        : Icons.remove_circle_outline_rounded,
                    size: 16,
                    semanticLabel: isFolded ? 'Déplier' : 'Replier',
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        if (comment.isRemoved)
                          'Ce commentaire n’est plus disponible.'
                        else ...[
                          comment.authorName,
                          formatDate(comment.createdAt),
                          if (comment.isEdited) 'modifié',
                        ],
                        if (isFolded && hidden > 0)
                          hidden == 1 ? '1 réponse' : '$hidden réponses',
                      ].join(' · '),
                      style: comment.isRemoved
                          ? style?.copyWith(fontStyle: FontStyle.italic)
                          : style,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!comment.isRemoved) _buildMenu(comment),
      ],
    );
  }

  Widget _buildMenu(Comment comment) {
    final isAuthor = comment.authorId == actions.userId;
    PopupMenuItem<ValueChanged<Comment>> item(
      ValueChanged<Comment> action,
      String label,
    ) =>
        PopupMenuItem(value: action, child: Text(label));

    return PopupMenuButton<ValueChanged<Comment>>(
      tooltip: 'Actions sur le commentaire',
      onSelected: (action) => action(comment),
      itemBuilder: (_) => [
        if (isAuthor) ...[
          if (!comment.isHidden) item(actions.onEdit, 'Modifier'),
          item(actions.onDelete, 'Supprimer'),
        ] else ...[
          item(actions.onOpenAuthor, 'Voir le profil'),
          item(actions.onReport, 'Signaler'),
          item(actions.onBlock, 'Bloquer ce membre'),
          if (actions.onHide case final onHide?)
            item(onHide, 'Retirer (modération)'),
          if (actions.onBan case final onBan?)
            item(onBan, 'Exclure de la communauté'),
        ],
      ],
    );
  }

  Widget _buildContent(Comment comment, int depth) {
    final onReply = actions.onReply;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (comment.isHidden) HiddenNotice(reason: comment.hiddenReason),
        Text(comment.body),
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            VoteBar(
              votes: comment.votes,
              onVote: comment.authorId == actions.userId
                  ? null
                  : (direction) => actions.onVote(comment, direction),
            ),
            if (depth < _maxDepth && !comment.isHidden && onReply != null)
              TextButton(
                onPressed: () => onReply(comment),
                child: const Text('Répondre'),
              ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../shared/widgets/hidden_notice.dart';
import '../../../listings/models/listing.dart' show formatDate;
import '../../models/community.dart';
import 'vote_bar.dart';

/// A comment and its replies.
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.userId,
    required this.onVote,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
    required this.onReport,
  });

  final Comment comment;

  /// Null for a visitor.
  final String? userId;
  final void Function(Comment comment, int direction) onVote;

  /// Null when nobody can answer any more.
  final ValueChanged<Comment>? onReply;
  final ValueChanged<Comment> onEdit;
  final ValueChanged<Comment> onDelete;
  final ValueChanged<Comment> onReport;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildContent(context, comment, isReply: false),
              for (final reply in comment.replies)
                Container(
                  margin: const EdgeInsets.only(left: 8, top: 10),
                  padding: const EdgeInsets.only(left: 12),
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: DarBikhirColors.lightGreen,
                        width: 3,
                      ),
                    ),
                  ),
                  child: _buildContent(context, reply, isReply: true),
                ),
            ],
          ),
        ),
      );

  Widget _buildContent(
    BuildContext context,
    Comment comment, {
    required bool isReply,
  }) {
    final theme = Theme.of(context);
    if (comment.isRemoved) {
      return Text(
        'Ce commentaire n’est plus disponible.',
        style: theme.textTheme.bodyMedium?.copyWith(
          fontStyle: FontStyle.italic,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    final isAuthor = comment.authorId == userId;
    final onReply = this.onReply;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${comment.authorName} · ${formatDate(comment.createdAt)}'
                '${comment.isEdited ? ' · modifié' : ''}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            PopupMenuButton<ValueChanged<Comment>>(
              tooltip: 'Actions sur le commentaire',
              onSelected: (action) => action(comment),
              itemBuilder: (_) => [
                if (isAuthor) ...[
                  if (!comment.isHidden)
                    PopupMenuItem(value: onEdit, child: const Text('Modifier')),
                  PopupMenuItem(value: onDelete, child: const Text('Supprimer')),
                ] else
                  PopupMenuItem(value: onReport, child: const Text('Signaler')),
              ],
            ),
          ],
        ),
        if (comment.isHidden) HiddenNotice(reason: comment.hiddenReason),
        Text(comment.body),
        const SizedBox(height: 4),
        Row(
          children: [
            VoteBar(
              votes: comment.votes,
              onVote:
                  isAuthor ? null : (direction) => onVote(comment, direction),
            ),
            if (!isReply && !comment.isHidden && onReply != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => onReply(comment),
                child: const Text('Répondre'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

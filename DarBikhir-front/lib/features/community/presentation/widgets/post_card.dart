import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../shared/widgets/hidden_notice.dart';
import '../../../listings/models/listing.dart' show formatDate;
import '../../data/community_repository.dart';
import '../../models/post.dart';
import 'post_parts.dart';
import 'vote_bar.dart';

/// A post in a list.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.repository,
    required this.isAuthor,
    required this.onOpen,
    required this.onVote,
    required this.onSave,
    required this.onShare,
  });

  final Post post;
  final CommunityRepository repository;
  final bool isAuthor;
  final VoidCallback onOpen;
  final ValueChanged<int> onVote;
  final VoidCallback onSave;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = post.listing;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${post.communityName} · ${post.authorName} · ${formatDate(post.createdAt)}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                post.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: DarBikhirColors.darkGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
              PostLabels(post: post),
              if (post.isHidden) HiddenNotice(reason: post.hiddenReason),
              const SizedBox(height: 8),
              Text(post.body, maxLines: 3, overflow: TextOverflow.ellipsis),
              PostPhotos(post: post, repository: repository),
              if (listing != null)
                AttachedListingCard(listing: listing, repository: repository),
              const SizedBox(height: 4),
              Row(
                children: [
                  VoteBar(votes: post.votes, onVote: isAuthor ? null : onVote),
                  const SizedBox(width: 12),
                  const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    '${post.commentCount}',
                    semanticsLabel: '${post.commentCount} commentaires',
                  ),
                  const Spacer(),
                  PostShareButtons(
                    isSaved: post.isSaved,
                    onSave: onSave,
                    onShare: onShare,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PostShareButtons extends StatelessWidget {
  const PostShareButtons({
    super.key,
    required this.isSaved,
    required this.onSave,
    required this.onShare,
  });

  final bool isSaved;
  final VoidCallback onSave;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onSave,
            tooltip: isSaved ? 'Ne plus enregistrer' : 'Enregistrer',
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            color: isSaved ? DarBikhirColors.primaryGreen : null,
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
          IconButton(
            onPressed: onShare,
            tooltip: 'Copier le lien',
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      );
}

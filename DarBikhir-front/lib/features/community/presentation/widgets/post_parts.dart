import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme.dart';
import '../../data/community_repository.dart';
import '../../models/post.dart';
import '../community_actions.dart';

/// Tag and state of a post, as small labels.
class PostLabels extends StatelessWidget {
  const PostLabels({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final tag = post.tag;
    final labels = [
      if (post.isPinned)
        const _Label(icon: Icons.push_pin_rounded, text: 'Épinglé'),
      if (tag != null)
        _Label(
          text: tag.label,
          color: tag == PostTag.warning
              ? Theme.of(context).colorScheme.error
              : DarBikhirColors.primaryGreen,
        ),
      if (post.isLocked)
        const _Label(icon: Icons.lock_outline_rounded, text: 'Fermé'),
    ];
    return labels.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 4, children: labels),
          );
  }
}

class _Label extends StatelessWidget {
  const _Label({
    this.icon,
    required this.text,
    this.color = DarBikhirColors.darkGreen,
  });

  final IconData? icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}

/// A photo of a post or of its listing; [path] is the one given by the server.
class CommunityPhoto extends StatelessWidget {
  const CommunityPhoto({
    super.key,
    required this.repository,
    required this.path,
    required this.label,
    this.fit = BoxFit.cover,
  });

  final CommunityRepository repository;
  final String? path;
  final String label;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: DarBikhirColors.lightGreen,
      child: Center(
        child: Icon(Icons.image_outlined, color: DarBikhirColors.primaryGreen),
      ),
    );
    final path = this.path;
    return path == null
        ? placeholder
        : Image.network(
            repository.photoUrl(path),
            fit: fit,
            semanticLabel: label,
            errorBuilder: (_, _, _) => placeholder,
          );
  }
}

/// The photos of a post, side by side; a tap shows one in full.
class PostPhotos extends StatelessWidget {
  const PostPhotos({super.key, required this.post, required this.repository});

  final Post post;
  final CommunityRepository repository;

  Future<void> _open(BuildContext context, PostImage image) => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  child: CommunityPhoto(
                    repository: repository,
                    path: image.url,
                    label: 'Photo de la publication',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              SafeArea(
                child: IconButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  tooltip: 'Fermer la photo',
                  color: Colors.white,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // The server does not send the photos of a hidden post without a token.
    if (post.images.isEmpty || post.isHidden) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 180,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: post.images.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) => ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: post.images.length == 1 ? 280 : 220,
              child: InkWell(
                onTap: () => _open(context, post.images[index]),
                child: CommunityPhoto(
                  repository: repository,
                  path: post.images[index].url,
                  label: 'Photo ${index + 1} de la publication',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Preview of the listing attached to a post.
class AttachedListingCard extends StatelessWidget {
  const AttachedListingCard({
    super.key,
    required this.listing,
    required this.repository,
    this.onRemove,
  });

  final AttachedListing listing;
  final CommunityRepository repository;

  /// In the editor: the card then no longer opens the listing.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onRemove = this.onRemove;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: DarBikhirColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DarBikhirColors.lightGreen),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onRemove != null || !listing.isAvailable
              ? null
              : () => context.push(AppRoutes.listing(listing.id)),
          child: Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: CommunityPhoto(
                  repository: repository,
                  path: listing.coverUrl,
                  label: listing.title,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: listing.isAvailable
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            listing.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            listing.priceLabel,
                            style: const TextStyle(
                              color: DarBikhirColors.primaryGreen,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      )
                    : const Text('Cette annonce n’est plus en ligne.'),
              ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Retirer l’annonce',
                  icon: const Icon(Icons.close_rounded),
                )
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// The link of a post. It shows the site, and the whole address once tapped.
class PostLink extends StatelessWidget {
  const PostLink({super.key, required this.link});

  final String link;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => showLink(context, link),
          icon: const Icon(Icons.link_rounded, size: 18),
          label: Text(
            Uri.tryParse(link)?.host ?? link,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
}

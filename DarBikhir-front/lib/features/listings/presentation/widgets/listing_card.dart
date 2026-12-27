import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../data/listing_repository.dart';
import '../../models/listing.dart';
import 'listing_photo.dart';

class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.listing,
    required this.repository,
    required this.onTap,
    this.onFavoritePressed,
    this.showStatus = false,
    this.footer,
  });

  final Listing listing;
  final ListingRepository repository;
  final VoidCallback onTap;

  /// Hides the heart when null.
  final VoidCallback? onFavoritePressed;
  final bool showStatus;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final footer = this.footer;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListingPhoto(
                    repository: repository,
                    listing: listing,
                    image: listing.images.firstOrNull,
                  ),
                  if (showStatus)
                    Positioned(
                      left: 10,
                      top: 10,
                      child: ListingStatusChip(
                        status: listing.status,
                        isHidden: listing.isHidden,
                      ),
                    ),
                  if (onFavoritePressed != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: FavoriteButton(
                        isFavorite: listing.isFavorite,
                        onPressed: onFavoritePressed!,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.priceLabel,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: DarBikhirColors.primaryGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: DarBikhirColors.darkGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listing.location,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${listing.propertyType.label} · ${listing.area} m² · ${listing.bedrooms} ch. · ${listing.rentalType.label}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  ?footer,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
  });

  final bool isFavorite;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onPressed,
      tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.92),
        foregroundColor: DarBikhirColors.primaryGreen,
      ),
      icon: Icon(
        isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      ),
    );
  }
}

class ListingStatusChip extends StatelessWidget {
  const ListingStatusChip({
    super.key,
    required this.status,
    this.isHidden = false,
  });

  final ListingStatus status;
  final bool isHidden;

  @override
  Widget build(BuildContext context) {
    final color = isHidden
        ? Theme.of(context).colorScheme.error
        : switch (status) {
            ListingStatus.published => DarBikhirColors.primaryGreen,
            ListingStatus.draft => DarBikhirColors.goldAccent,
            ListingStatus.archived => DarBikhirColors.darkGreen,
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isHidden ? 'Masquée' : status.label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

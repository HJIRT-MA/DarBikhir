import 'package:flutter/material.dart';

import '../../models/explore.dart';
import '../explore_theme.dart';

class OfferPhoto extends StatelessWidget {
  const OfferPhoto({super.key, required this.url, required this.title});

  final String? url;
  final String title;

  static const _placeholder = ColoredBox(
    color: ExploreColors.surfaceHigh,
    child: Center(
      child: Icon(Icons.apartment_rounded, color: ExploreColors.mutedText),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return url == null
        ? _placeholder
        : Image.network(
            url,
            fit: BoxFit.cover,
            semanticLabel: title,
            errorBuilder: (_, _, _) => _placeholder,
          );
  }
}

class HeartButton extends StatelessWidget {
  const HeartButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
  });

  final bool isFavorite;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
        color: isFavorite ? ExploreColors.accent : ExploreColors.mutedText,
        icon: Icon(
          isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        ),
      );
}

/// Approximate on purpose: the exact place is only shared by its owner.
String distanceLabel(ExplorePin pin) => !pin.isDistrictKnown
    ? 'Quartier non localisé'
    // Found by the assistant without a place to measure from.
    : pin.distanceMeters == 0
        ? pin.city
        : '≈ ${formatDistance(pin.distanceMeters)}';

/// An offer of the zone, in the vertical list.
class OfferTile extends StatelessWidget {
  const OfferTile({
    super.key,
    required this.pin,
    required this.photoUrl,
    required this.onTap,
    required this.onFavorite,
  });

  final ExplorePin pin;
  final String? photoUrl;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: ExploreColors.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 84,
                  child: OfferPhoto(url: photoUrl, title: pin.title),
                ),
                const SizedBox(width: 12),
                Expanded(child: _OfferText(pin: pin)),
                HeartButton(isFavorite: pin.isFavorite, onPressed: onFavorite),
              ],
            ),
          ),
        ),
      );
}

/// An offer around the zone, in the horizontal strip.
class NearbyOfferCard extends StatelessWidget {
  const NearbyOfferCard({
    super.key,
    required this.pin,
    required this.photoUrl,
    required this.onTap,
  });

  static const width = 176.0;

  final ExplorePin pin;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Material(
          color: ExploreColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: ExploreColors.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 84,
                  child: OfferPhoto(url: photoUrl, title: pin.title),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: _OfferText(pin: pin),
                ),
              ],
            ),
          ),
        ),
      );
}

class _OfferText extends StatelessWidget {
  const _OfferText({required this.pin});

  final ExplorePin pin;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  pin.priceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ExploreColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (pin.isVerifiedSemsar) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.verified_rounded,
                  size: 15,
                  color: ExploreColors.accent,
                  semanticLabel: 'Semsar vérifié',
                ),
              ],
            ],
          ),
          Text(
            pin.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ExploreColors.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '${pin.district} · ${distanceLabel(pin)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ExploreColors.mutedText, fontSize: 12),
          ),
        ],
      );
}

/// Keeps the place of the offers while they load; it does not move, for the comfort of everyone.
class OfferSkeleton extends StatelessWidget {
  const OfferSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: 84,
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: ExploreColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 84,
              decoration: const BoxDecoration(
                color: ExploreColors.surfaceHigh,
                borderRadius:
                    BorderRadius.horizontal(left: Radius.circular(16)),
              ),
            ),
            const SizedBox(width: 12),
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Bar(width: 90),
                SizedBox(height: 8),
                _Bar(width: 150),
              ],
            ),
          ],
        ),
      );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 12,
        decoration: BoxDecoration(
          color: ExploreColors.surfaceHigh,
          borderRadius: BorderRadius.circular(6),
        ),
      );
}

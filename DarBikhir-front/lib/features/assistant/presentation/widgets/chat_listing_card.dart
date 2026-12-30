import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../explore/models/explore.dart';

/// A listing found by the assistant, with facts that come from the server only.
class ChatListingCard extends StatelessWidget {
  const ChatListingCard({
    super.key,
    required this.pin,
    required this.photoUrl,
    required this.onOpen,
    required this.onShowOnMap,
  });

  final ExplorePin pin;
  final String? photoUrl;
  final VoidCallback onOpen;
  final VoidCallback onShowOnMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpen,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListingThumbnail(url: photoUrl, title: pin.title, size: 104),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pin.priceLabel,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: DarBikhirColors.primaryGreen,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pin.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            pin.propertyType.label,
                            pin.bedrooms == 1
                                ? '1 chambre'
                                : '${pin.bedrooms} chambres',
                            if (pin.isFurnished) 'Meublé',
                          ].join(' · '),
                          style: muted,
                        ),
                        Text(
                          [
                            '${pin.district}, ${pin.city}',
                            if (pin.isDistrictKnown && pin.distanceMeters > 0)
                              '≈ ${formatDistance(pin.distanceMeters)}',
                          ].join(' · '),
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(onPressed: onOpen, child: const Text('Voir')),
              TextButton.icon(
                onPressed: onShowOnMap,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('Voir sur la carte'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ListingThumbnail extends StatelessWidget {
  const ListingThumbnail({
    super.key,
    required this.url,
    required this.title,
    required this.size,
  });

  final String? url;
  final String title;
  final double size;

  static const _placeholder = ColoredBox(
    color: DarBikhirColors.lightGreen,
    child: Center(
      child: Icon(Icons.apartment_rounded, color: DarBikhirColors.primaryGreen),
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: url == null
            ? _placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                semanticLabel: title,
                errorBuilder: (_, _, _) => _placeholder,
              ),
      );
}

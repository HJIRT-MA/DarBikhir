import 'package:flutter/material.dart';

import '../../models/explore.dart';
import '../explore_actions.dart';
import '../explore_theme.dart';
import 'offer_views.dart';

/// Shown above the sheet when a price is touched on the map.
class PinPreviewCard extends StatefulWidget {
  const PinPreviewCard({
    super.key,
    required this.pin,
    required this.actions,
    required this.onRoute,
    required this.onClose,
  });

  final ExplorePin pin;
  final ExploreActions actions;
  final VoidCallback onRoute;
  final VoidCallback onClose;

  @override
  State<PinPreviewCard> createState() => _PinPreviewCardState();
}

class _PinPreviewCardState extends State<PinPreviewCard> {
  /// A second touch must not send the same offer twice.
  bool _isBusy = false;

  VoidCallback? _when(
    Future<void> Function(BuildContext context, ExplorePin pin) action,
  ) =>
      _isBusy
          ? null
          : () async {
              setState(() => _isBusy = true);
              try {
                await action(context, widget.pin);
              } finally {
                if (mounted) setState(() => _isBusy = false);
              }
            };

  @override
  Widget build(BuildContext context) {
    final pin = widget.pin;
    final actions = widget.actions;
    return Material(
      color: ExploreColors.surface,
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child:
                        OfferPhoto(url: actions.photoUrl(pin), title: pin.title),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pin.priceLabel,
                        style: const TextStyle(
                          color: ExploreColors.accent,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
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
                        '${pin.location} · ${distanceLabel(pin)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ExploreColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        pin.specs,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ExploreColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                      if (pin.isVerifiedSemsar)
                        InkWell(
                          onTap: _when(actions.openSemsar),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: ExploreColors.accent,
                                ),
                                SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Semsar vérifié : voir sa page',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ExploreColors.accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    IconButton(
                      onPressed: widget.onClose,
                      tooltip: 'Fermer l’aperçu',
                      icon: const Icon(Icons.close_rounded),
                    ),
                    HeartButton(
                      isFavorite: pin.isFavorite,
                      onPressed: () => actions.toggleFavorite(context, pin),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _when(actions.open),
                    child: const Text('Voir l’offre', maxLines: 1),
                  ),
                ),
                const SizedBox(width: 8),
                if (pin.isMine)
                  Expanded(child: _buildRouteButton())
                else
                  Expanded(
                    child: FilledButton(
                      onPressed: _when(actions.proposePrice),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const FittedBox(child: Text('Proposer un prix')),
                    ),
                  ),
              ],
            ),
            if (!pin.isMine) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _buildRouteButton()),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: _when(actions.proposeVisit),
                    tooltip: 'Proposer une visite',
                    icon: const Icon(Icons.event_available_outlined),
                  ),
                  IconButton(
                    onPressed: _when(actions.contact),
                    tooltip: 'Envoyer un message',
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                ],
              ),
            ],
            if (pin.isMine)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'C’est votre annonce : voici ce que voient les autres membres.',
                  style:
                      TextStyle(color: ExploreColors.mutedText, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteButton() => OutlinedButton.icon(
        onPressed: widget.onRoute,
        icon: const Icon(Icons.directions_rounded, size: 20),
        label: const Text('Itinéraire', maxLines: 1),
      );
}

import 'package:flutter/material.dart';

import '../../models/explore.dart';
import '../explore_theme.dart';
import '../place_search_controller.dart';

IconData placeIcon(ExploreZone zone) => switch (zone.type) {
      PlaceType.city => Icons.location_city_rounded,
      PlaceType.district => Icons.holiday_village_outlined,
      PlaceType.street => Icons.signpost_outlined,
      PlaceType.address => Icons.home_outlined,
      PlaceType.school => Icons.school_outlined,
      PlaceType.library => Icons.local_library_outlined,
      PlaceType.health => Icons.local_hospital_outlined,
      PlaceType.publicOffice => Icons.account_balance_outlined,
      PlaceType.shop => Icons.storefront_outlined,
      PlaceType.station => Icons.directions_transit_outlined,
      PlaceType.worship => Icons.mosque_outlined,
      PlaceType.food => Icons.restaurant_outlined,
      PlaceType.landmark => Icons.star_outline_rounded,
      PlaceType.other => Icons.place_outlined,
    };

/// A place to choose: its icon, its name, then its kind, address or offers.
class ZoneTile extends StatelessWidget {
  const ZoneTile({
    super.key,
    required this.zone,
    this.isRecent = false,
    required this.onTap,
  });

  final ExploreZone zone;
  final bool isRecent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18),
        leading: Icon(
          isRecent ? Icons.history_rounded : placeIcon(zone),
          color: ExploreColors.mutedText,
        ),
        title: Text(
          zone.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: ExploreColors.text,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          zone.subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: ExploreColors.mutedText),
        ),
      );
}

/// Places that match the typed text, with the loading, empty and error states.
class PlaceSuggestions extends StatelessWidget {
  const PlaceSuggestions({
    super.key,
    required this.controller,
    required this.onChoose,
  });

  final PlaceSearchController controller;
  final ValueChanged<ExploreZone> onChoose;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final places = controller.suggestions;
          final ignored = controller.ignoredWords;
          final error = controller.errorMessage;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Always the same height, so that the places do not jump under the finger.
              SizedBox(
                height: 2,
                child: controller.isLoading
                    ? const LinearProgressIndicator(
                        semanticsLabel: 'Recherche des lieux',
                      )
                    : null,
              ),
              if (ignored.isNotEmpty) _Message(_ignoredText(ignored)),
              for (final place in places)
                ZoneTile(zone: place, onTap: () => onChoose(place)),
              if (controller.isLoading && places.isEmpty)
                const _Message('Recherche des lieux…'),
              if (error != null)
                _Message(error, onRetry: controller.retry)
              else if (!controller.isLoading && !controller.isComplete)
                _Message(
                  'La recherche de lieux ne répond pas : seuls les quartiers '
                  'connus sont proposés.',
                  onRetry: controller.retry,
                )
              else if (!controller.isSignedIn)
                const _Message(
                  'Connectez-vous pour chercher aussi une école, '
                  'une administration, un commerce ou une rue.',
                )
              else if (!controller.isLoading && places.isEmpty)
                const _Message(
                  'Aucun lieu trouvé. Vérifiez le nom, ou essayez une rue ou '
                  'un quartier proche.',
                ),
            ],
          );
        },
      );

  static String _ignoredText(List<String> words) {
    final text = words.join(' ');
    return RegExp(r'^\d+$').hasMatch(text)
        ? 'Le numéro $text n’est pas sur la carte : voici la rue.'
        : 'Rien trouvé avec « $text ». Voici les lieux sans ce mot :';
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text,
                style: const TextStyle(color: ExploreColors.mutedText),
              ),
              if (onRetry != null)
                TextButton(onPressed: onRetry, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
}

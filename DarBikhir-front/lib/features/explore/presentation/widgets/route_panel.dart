import 'package:flutter/material.dart';

import '../../../../core/config/route_config.dart';
import '../../models/explore.dart';
import '../../models/travel_route.dart';
import '../explore_theme.dart';
import '../route_controller.dart';

/// Shown above the sheet while a route is on the map.
class RoutePanel extends StatelessWidget {
  const RoutePanel({super.key, required this.controller, required this.onClose});

  final RouteController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
        color: ExploreColors.surface,
        elevation: 8,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Vers ${controller.destination?.name ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ExploreColors.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Fermer l’itinéraire',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Semantics(liveRegion: true, child: _buildAnswer()),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final mode in TravelMode.values)
                    ChoiceChip(
                      avatar: Icon(
                        mode == TravelMode.car
                            ? Icons.directions_car_rounded
                            : Icons.directions_walk_rounded,
                        size: 18,
                        color: mode == controller.mode
                            ? Colors.white
                            : ExploreColors.mutedText,
                      ),
                      showCheckmark: false,
                      selectedColor: ExploreColors.accentStrong,
                      labelStyle: TextStyle(
                        color: mode == controller.mode
                            ? Colors.white
                            : ExploreColors.text,
                      ),
                      label: Text(mode.label),
                      selected: mode == controller.mode,
                      onSelected: (_) => controller.changeMode(mode),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$_precision Durée sans le trafic. ${RouteConfig.attribution}',
                style: const TextStyle(
                  color: ExploreColors.mutedText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      );

  String get _precision => controller.destination?.isOnlyCity ?? false
      ? 'Quartier non localisé : cet itinéraire mène seulement vers la ville.'
      : 'Arrivée approximative.';

  Widget _buildAnswer() {
    final route = controller.route;
    final error = controller.errorMessage;
    if (error != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              error,
              style: const TextStyle(color: ExploreColors.alert),
            ),
          ),
          TextButton(
            onPressed: controller.retry,
            child: const Text('Réessayer'),
          ),
        ],
      );
    }
    return Text(
      route == null
          ? 'Calcul de l’itinéraire…'
          : '${formatDuration(route.duration)} · '
              '${formatDistance(route.distanceMeters)}',
      style: const TextStyle(
        color: ExploreColors.accent,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

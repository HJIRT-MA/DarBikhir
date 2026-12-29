import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/theme.dart';
import '../../../../core/config/map_config.dart';
import '../../../explore/presentation/widgets/map_buttons.dart';

/// The place of the listing, required and only chosen on the map.
class PlaceField extends StatelessWidget {
  const PlaceField({
    super.key,
    required this.place,
    required this.label,
    required this.onPick,
  });

  final LatLng? place;
  final String label;

  /// Opens the map and returns the new place, or null when nothing was chosen.
  final Future<LatLng?> Function() onPick;

  @override
  Widget build(BuildContext context) => FormField<LatLng>(
        initialValue: place,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (value) =>
            value == null ? 'Choisissez l’emplacement sur la carte' : null,
        builder: (field) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () async {
              final chosen = await onPick();
              if (chosen != null && field.mounted) field.didChange(chosen);
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Emplacement sur la carte',
                floatingLabelBehavior: FloatingLabelBehavior.always,
                helperText: 'Affiché à environ 100 m près',
                errorText: field.errorText,
                border: const OutlineInputBorder(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.add_location_alt_outlined,
                        color: DarBikhirColors.primaryGreen,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          place == null ? 'Choisir sur la carte' : label,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  if (place case final place?) ...[
                    const SizedBox(height: 10),
                    _Preview(place: place),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}

class _Preview extends StatelessWidget {
  const _Preview({required this.place});

  final LatLng place;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 130,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  FlutterMap(
                    key: ValueKey(place),
                    options: MapOptions(
                      initialCenter: place,
                      initialZoom: 15,
                      interactionOptions:
                          const InteractionOptions(flags: InteractiveFlag.none),
                    ),
                    children: [
                      Builder(builder: MapConfig.tileLayer),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: place,
                            width: 40,
                            height: 40,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_on,
                              size: 40,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Positioned(left: 4, bottom: 4, child: MapCredits()),
                ],
              ),
            ),
          ),
        ),
      );
}

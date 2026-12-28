import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../models/explore.dart';
import '../explore_theme.dart';

/// A marker that remembers its offer, so that groups know what they contain.
class PinMarker extends Marker {
  PinMarker({required this.pin, required bool isSelected})
      : super(
          key: ValueKey('pin-${pin.id}'),
          point: pin.position,
          width: _widthOf(pin),
          height: 48,
          child: PricePill(pin: pin, isSelected: isSelected),
        );

  final ExplorePin pin;

  static double _widthOf(ExplorePin pin) =>
      pin.pillLabel.length * 8.2 + 30 + (pin.isVerifiedSemsar ? 10 : 0);
}

class PricePill extends StatelessWidget {
  const PricePill({super.key, required this.pin, required this.isSelected});

  final ExplorePin pin;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, border) = isSelected
        ? (ExploreColors.accent, ExploreColors.ink, Colors.white)
        : pin.isPrimary
            ? (ExploreColors.accentStrong, Colors.white, ExploreColors.accent)
            : (
                ExploreColors.surface,
                ExploreColors.mutedText,
                ExploreColors.outline,
              );
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${pin.title}, ${pin.priceLabel}'
          '${pin.isVerifiedSemsar ? ', semsar vérifié' : ''}'
          '${pin.isPrimary ? '' : ', aux alentours'}',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        // The area to touch is taller than the pill.
        child: Center(
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: border, width: isSelected ? 2 : 1.2),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black45,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (pin.isVerifiedSemsar) ...[
                    Icon(
                      Icons.verified_rounded,
                      size: 14,
                      color: isSelected
                          ? ExploreColors.ink
                          : ExploreColors.accent,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    pin.pillLabel,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight:
                          pin.isPrimary ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Number of offers too close to each other to be read at this zoom.
class PinCluster extends StatelessWidget {
  const PinCluster({super.key, required this.markers});

  final List<Marker> markers;

  @override
  Widget build(BuildContext context) {
    final hasPrimary =
        markers.whereType<PinMarker>().any((marker) => marker.pin.isPrimary);
    return Semantics(
      button: true,
      label: '${markers.length} offres, toucher pour agrandir',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hasPrimary ? ExploreColors.accentStrong : ExploreColors.surface,
          border: Border.all(
            color: hasPrimary ? ExploreColors.accent : ExploreColors.outline,
            width: 2,
          ),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8)],
        ),
        child: Center(
          child: Text(
            '${markers.length}',
            style: TextStyle(
              color: hasPrimary ? Colors.white : ExploreColors.mutedText,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../explore_theme.dart';

/// The pin in the middle of the zone, with the name of the zone above and a distance below.
class AnchorPin extends StatelessWidget {
  const AnchorPin({
    super.key,
    required this.title,
    required this.subtitle,
    required this.distance,
    this.placeIcon,
    required this.onTap,
  });

  static const width = 230.0;
  static const height = 134.0;

  /// The tip of the pin, from the top of the widget: it must be on the anchor.
  static const tipFromTop = 104.0;

  /// See `Marker.alignment`: puts the tip of the pin on the position of the marker.
  static const alignment = Alignment(0, 2 * (height - tipFromTop) / height - 1);

  final String title;
  final String subtitle;
  final String distance;

  /// Kind of the place that was searched; null for the middle of a district or of an area.
  final IconData? placeIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 0,
            child: _ZoneTooltip(title: title, subtitle: subtitle, onTap: onTap),
          ),
          Positioned(
            top: tipFromTop - 44,
            child: IgnorePointer(
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Icon(
                    Icons.location_on,
                    size: 48,
                    color: placeIcon == null
                        ? ExploreColors.accentStrong
                        : ExploreColors.place,
                    shadows: const [
                      Shadow(color: Colors.black38, blurRadius: 8),
                    ],
                  ),
                  if (placeIcon != null)
                    Positioned(
                      top: 8,
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: Colors.white,
                        child: Icon(
                          placeIcon,
                          size: 15,
                          color: ExploreColors.place,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            top: tipFromTop + 6,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ExploreColors.background.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Text(
                    distance,
                    style: const TextStyle(
                      color: ExploreColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

class _ZoneTooltip extends StatelessWidget {
  const _ZoneTooltip({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Zone : $title, $subtitle. Choisir une autre zone',
        excludeSemantics: true,
        child: Material(
          color: ExploreColors.surface,
          elevation: 4,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: ExploreColors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: ExploreColors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: ExploreColors.mutedText,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

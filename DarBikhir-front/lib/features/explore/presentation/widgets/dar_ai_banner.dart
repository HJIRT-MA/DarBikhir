import 'package:flutter/material.dart';

import '../explore_theme.dart';

/// Bright card tucked behind the top edge of the sheet.
class DarAiBanner extends StatelessWidget {
  const DarAiBanner({
    super.key,
    required this.onOpen,
    required this.onDismiss,
  });

  /// Part of the card covered by the sheet.
  static const overlap = 22.0;

  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  /// Larger, the card would hide the map; the search sheet says the same without this limit.
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Material(
          color: ExploreColors.accent,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onOpen, child: _buildContent()),
        ),
      );

  Widget _buildContent() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 4, 10 + overlap),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Essayez DarAI',
                    style: TextStyle(
                      color: ExploreColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Décrivez votre logement en français, darija ou anglais',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: ExploreColors.ink, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: onOpen,
                    style: FilledButton.styleFrom(
                      backgroundColor: ExploreColors.ink,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      // The whole card can be touched.
                      minimumSize: const Size(48, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Lancer DarAI'),
                  ),
                ],
              ),
            ),
            const ExcludeSemantics(
              child: CircleAvatar(
                radius: 26,
                backgroundColor: ExploreColors.ink,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: ExploreColors.accent,
                  size: 28,
                ),
              ),
            ),
            IconButton(
              onPressed: onDismiss,
              tooltip: 'Masquer DarAI',
              color: ExploreColors.ink,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
      );
}

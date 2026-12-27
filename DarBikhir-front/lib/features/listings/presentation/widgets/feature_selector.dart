import 'package:flutter/material.dart';

import '../../models/listing.dart';

class FeatureSelector extends StatelessWidget {
  const FeatureSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<ListingFeature> selected;
  final ValueChanged<Set<ListingFeature>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final feature in ListingFeature.values)
          FilterChip(
            label: Text(feature.label),
            selected: selected.contains(feature),
            onSelected: (isSelected) => onChanged(
              isSelected
                  ? {...selected, feature}
                  : selected.difference({feature}),
            ),
          ),
      ],
    );
  }
}

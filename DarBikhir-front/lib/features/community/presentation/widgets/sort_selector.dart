import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../models/community.dart';

class SortSelector extends StatelessWidget {
  const SortSelector({super.key, required this.sort, required this.onChanged});

  final ContributionSort sort;
  final ValueChanged<ContributionSort> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        children: [
          for (final option in ContributionSort.values)
            ChoiceChip(
              label: Text(option.label),
              selected: option == sort,
              onSelected: (_) => onChanged(option),
              selectedColor: DarBikhirColors.lightGreen,
            ),
        ],
      );
}

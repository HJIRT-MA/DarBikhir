import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../models/post.dart';

class SortSelector<T extends SortOption> extends StatelessWidget {
  const SortSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<T> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final option in options)
            ChoiceChip(
              label: Text(option.label),
              selected: option == selected,
              onSelected: (_) => onChanged(option),
              selectedColor: DarBikhirColors.lightGreen,
            ),
        ],
      );
}

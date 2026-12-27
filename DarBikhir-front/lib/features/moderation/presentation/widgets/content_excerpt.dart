import 'package:flutter/material.dart';

import '../../../../app/theme.dart';

/// The content that a moderator has to judge.
class ContentExcerpt extends StatelessWidget {
  const ContentExcerpt({
    super.key,
    required this.title,
    required this.authorName,
    required this.text,
  });

  final String title;
  final String authorName;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: DarBikhirColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('Par $authorName', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(text),
          ],
        ),
      );
}

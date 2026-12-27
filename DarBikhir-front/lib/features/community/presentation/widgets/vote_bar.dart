import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../models/community.dart';

class VoteBar extends StatelessWidget {
  const VoteBar({super.key, required this.votes, this.onVote});

  final VoteResult votes;

  /// Receives 1, -1, or 0 to cancel. Null shows the score only.
  final ValueChanged<int>? onVote;

  @override
  Widget build(BuildContext context) {
    final onVote = this.onVote;
    final score = Text(
      '${votes.score}',
      semanticsLabel: 'Score : ${votes.score}',
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
    if (onVote == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.thumbs_up_down_outlined, size: 18),
          const SizedBox(width: 6),
          score,
        ],
      );
    }

    Widget button(int direction, IconData icon, IconData selected, String tip) {
      final isMine = votes.myVote == direction;
      return IconButton(
        onPressed: () => onVote(isMine ? 0 : direction),
        tooltip: isMine ? 'Annuler mon vote' : tip,
        visualDensity: VisualDensity.compact,
        iconSize: 20,
        color: isMine ? DarBikhirColors.primaryGreen : null,
        icon: Icon(isMine ? selected : icon),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(1, Icons.thumb_up_outlined, Icons.thumb_up_rounded, 'Voter pour'),
        score,
        button(
          -1,
          Icons.thumb_down_outlined,
          Icons.thumb_down_rounded,
          'Voter contre',
        ),
      ],
    );
  }
}

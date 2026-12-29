import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../models/community.dart';

/// A community in a list, with its button to join or leave.
class CommunityCard extends StatelessWidget {
  const CommunityCard({
    super.key,
    required this.community,
    required this.onOpen,
    required this.onToggleMembership,
  });

  final Community community;
  final VoidCallback onOpen;
  final VoidCallback onToggleMembership;

  static IconData iconOf(CommunityKind kind) => switch (kind) {
        CommunityKind.city => Icons.location_city_rounded,
        CommunityKind.district => Icons.holiday_village_outlined,
        CommunityKind.theme => Icons.tag_rounded,
      };

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 8),
          leading: Icon(
            iconOf(community.kind),
            color: DarBikhirColors.primaryGreen,
          ),
          title: Text(community.name),
          subtitle: Text('${community.description}\n${community.memberLabel}'),
          onTap: onOpen,
          trailing: MembershipButton(
            community: community,
            onPressed: onToggleMembership,
          ),
        ),
      );
}

class MembershipButton extends StatelessWidget {
  const MembershipButton({
    super.key,
    required this.community,
    required this.onPressed,
  });

  final Community community;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => community.isBanned
      ? const Text('Exclu')
      : community.isJoined
          ? TextButton(
              onPressed: onPressed,
              child: const Text('Quitter'),
            )
          : FilledButton.tonal(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: DarBikhirColors.lightGreen,
                foregroundColor: DarBikhirColors.primaryGreen,
              ),
              child: const Text('Rejoindre'),
            );
}

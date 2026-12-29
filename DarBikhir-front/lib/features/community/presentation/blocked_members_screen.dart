import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../data/community_repository.dart';
import '../models/community.dart';
import 'community_actions.dart';
import 'community_controllers.dart';

class BlockedMembersScreen extends StatefulWidget {
  const BlockedMembersScreen({super.key, required this.repository});

  final CommunityRepository repository;

  @override
  State<BlockedMembersScreen> createState() => _BlockedMembersScreenState();
}

class _BlockedMembersScreenState extends State<BlockedMembersScreen> {
  late final _members = BlockedMembersController(repository: widget.repository);

  @override
  void initState() {
    super.initState();
    _members.refresh();
  }

  @override
  void dispose() {
    _members.dispose();
    super.dispose();
  }

  Future<void> _unblock(BlockedMember member) async {
    if (await runAction(
      context,
      () => widget.repository.setBlocked(member.id, blocked: false),
      done: 'Membre débloqué.',
    )) {
      _members.remove(member.id);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Membres bloqués'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.community,
            tooltip: 'Toutes les communautés',
          ),
        ),
        body: SafeArea(
          child: PagedListView<BlockedMember>(
            controller: _members,
            moreLabel: 'Afficher plus de membres',
            emptyState: const EmptyState(
              icon: Icons.block_rounded,
              title: 'Aucun membre bloqué',
              message: 'Vous pouvez bloquer un membre depuis ses publications.',
            ),
            itemBuilder: (context, member) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(member.name),
              trailing: TextButton(
                onPressed: () => _unblock(member),
                child: const Text('Débloquer'),
              ),
            ),
          ),
        ),
      );
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../../moderation/data/moderation_repository.dart';
import '../../moderation/models/report.dart';
import '../../moderation/presentation/widgets/hidden_contents_view.dart';
import '../../moderation/presentation/widgets/report_queue_view.dart';
import '../data/community_repository.dart';
import '../models/community.dart';
import 'community_actions.dart';
import 'community_controllers.dart';

/// Work of the moderators of one community. The server checks the role for each request.
class CommunityModerationScreen extends StatelessWidget {
  const CommunityModerationScreen({
    super.key,
    required this.slug,
    required this.repository,
    required this.moderationRepository,
  });

  final String slug;
  final CommunityRepository repository;
  final ModerationRepository moderationRepository;

  @override
  Widget build(BuildContext context) {
    final contents = moderationRepository.ofCommunity(slug);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Modération'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.communityPosts(slug),
            tooltip: 'La communauté',
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Signalements'),
              Tab(text: 'Retirés'),
              Tab(text: 'Membres'),
              Tab(text: 'Exclus'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              ReportQueueView(repository: contents),
              HiddenContentsView(
                repository: contents,
                types: const [ReportTargetType.post, ReportTargetType.comment],
              ),
              _MembersView(slug: slug, repository: repository),
              _BansView(slug: slug, repository: repository),
            ],
          ),
        ),
      ),
    );
  }
}

class _MembersView extends StatefulWidget {
  const _MembersView({required this.slug, required this.repository});

  final String slug;
  final CommunityRepository repository;

  @override
  State<_MembersView> createState() => _MembersViewState();
}

class _MembersViewState extends State<_MembersView> {
  late final _members = CommunityMembersController(
    repository: widget.repository,
    slug: widget.slug,
  );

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

  Future<void> _toggleModerator(CommunityMember member) async {
    if (await runAction(
      context,
      () => widget.repository.setModerator(
        widget.slug,
        member.userId,
        moderator: !member.isModerator,
      ),
      done: member.isModerator ? 'Rôle retiré.' : 'Modérateur ajouté.',
    )) {
      await _members.refresh();
    }
  }

  Future<void> _ban(CommunityMember member) async {
    if (await banMember(
      context,
      repository: widget.repository,
      slug: widget.slug,
      memberId: member.userId,
      name: member.name,
    )) {
      await _members.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => PagedListView<CommunityMember>(
        controller: _members,
        moreLabel: 'Afficher plus de membres',
        autoLoad: true,
        emptyState: const EmptyState(
          icon: Icons.people_outline_rounded,
          title: 'Aucun membre',
          message: 'Les membres de la communauté apparaîtront ici.',
        ),
        itemBuilder: (context, member) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(member.name),
          subtitle: member.isModerator ? const Text('Modérateur') : null,
          onTap: () => context.push(AppRoutes.member(member.userId)),
          trailing: PopupMenuButton<VoidCallback>(
            tooltip: 'Actions sur ${member.name}',
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: () => _toggleModerator(member),
                child: Text(
                  member.isModerator
                      ? 'Retirer le rôle de modérateur'
                      : 'Nommer modérateur',
                ),
              ),
              if (!member.isModerator)
                PopupMenuItem(
                  value: () => _ban(member),
                  child: const Text('Exclure'),
                ),
            ],
          ),
        ),
      );
}

class _BansView extends StatefulWidget {
  const _BansView({required this.slug, required this.repository});

  final String slug;
  final CommunityRepository repository;

  @override
  State<_BansView> createState() => _BansViewState();
}

class _BansViewState extends State<_BansView> {
  late final _bans = CommunityBansController(
    repository: widget.repository,
    slug: widget.slug,
  );

  @override
  void initState() {
    super.initState();
    _bans.refresh();
  }

  @override
  void dispose() {
    _bans.dispose();
    super.dispose();
  }

  Future<void> _unban(CommunityBan ban) async {
    if (await runAction(
      context,
      () => widget.repository.unban(widget.slug, ban.userId),
      done: 'Exclusion annulée.',
    )) {
      _bans.remove(ban.userId);
    }
  }

  @override
  Widget build(BuildContext context) => PagedListView<CommunityBan>(
        controller: _bans,
        moreLabel: 'Afficher plus de membres',
        emptyState: const EmptyState(
          icon: Icons.verified_user_outlined,
          title: 'Aucun membre exclu',
          message: 'Les membres exclus de la communauté apparaîtront ici.',
        ),
        itemBuilder: (context, ban) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(ban.name),
          subtitle: Text('${formatDate(ban.createdAt)} · ${ban.reason}'),
          trailing: TextButton(
            onPressed: () => _unban(ban),
            child: const Text('Annuler'),
          ),
        ),
      );
}

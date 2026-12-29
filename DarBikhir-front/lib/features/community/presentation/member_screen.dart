import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/community_repository.dart';
import '../models/community.dart';
import '../models/post.dart';
import 'community_actions.dart';
import 'community_controllers.dart';
import 'widgets/post_list_view.dart';

/// Public activity of a member: karma, posts and comments.
class MemberScreen extends StatefulWidget {
  const MemberScreen({
    super.key,
    required this.memberId,
    required this.repository,
    required this.authController,
  });

  final String memberId;
  final CommunityRepository repository;
  final AuthController authController;

  @override
  State<MemberScreen> createState() => _MemberScreenState();
}

class _MemberScreenState extends State<MemberScreen> {
  late final _posts = PostListController(
    repository: widget.repository,
    sort: PostSort.newest,
    source: (sort, _, _, page) => widget.repository
        .fetchMemberPosts(widget.memberId, sort: sort, page: page),
  );
  late final _comments = MemberCommentsController(
    repository: widget.repository,
    memberId: widget.memberId,
  );
  MemberProfile? _member;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _posts.dispose();
    _comments.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    MemberProfile? member;
    String? error;
    try {
      member = await widget.repository.fetchMember(widget.memberId);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger ce profil.';
    }
    if (!mounted) return;
    setState(() {
      _member = member ?? _member;
      _errorMessage = error;
    });
    if (member != null) {
      await Future.wait([_posts.refresh(), _comments.refresh()]);
    }
  }

  Future<void> _toggleBlocked(MemberProfile member) async {
    final done = member.isBlocked
        ? await runAction(
            context,
            () => widget.repository.setBlocked(member.id, blocked: false),
            done: 'Membre débloqué.',
          )
        : await blockMember(
            context,
            authController: widget.authController,
            repository: widget.repository,
            memberId: member.id,
            name: member.name,
          );
    if (done && mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = _member;
    final errorMessage = _errorMessage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Membre'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.community,
          tooltip: 'Toutes les communautés',
        ),
      ),
      body: SafeArea(
        child: member == null
            ? errorMessage == null
                ? const Center(child: CircularProgressIndicator())
                : Padding(
                    padding: const EdgeInsets.all(20),
                    child: ErrorMessage(message: errorMessage),
                  )
            : DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    _buildHeader(member),
                    TabBar(
                      tabs: [
                        Tab(text: 'Publications (${member.postCount})'),
                        Tab(text: 'Commentaires (${member.commentCount})'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [_buildPosts(), _buildComments()],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeader(MemberProfile member) {
    final theme = Theme.of(context);
    final isMe = member.id == widget.authController.state.profile?.id;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                member.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: DarBikhirColors.darkGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Karma : ${member.karma} · membre depuis le '
                '${formatDate(member.memberSince)}',
                style: theme.textTheme.bodySmall,
              ),
              Wrap(
                spacing: 8,
                children: [
                  if (member.isVerifiedSemsar)
                    TextButton.icon(
                      onPressed: () => context.push(AppRoutes.semsar(member.id)),
                      icon: const Icon(Icons.verified_rounded, size: 18),
                      label: const Text('Semsar vérifié'),
                    ),
                  if (!isMe)
                    TextButton.icon(
                      onPressed: () => _toggleBlocked(member),
                      icon: const Icon(Icons.block_rounded, size: 18),
                      label: Text(member.isBlocked ? 'Débloquer' : 'Bloquer'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPosts() => PostListView(
        controller: _posts,
        repository: widget.repository,
        authController: widget.authController,
        sorts: const [PostSort.newest, PostSort.top],
        emptyState: const EmptyState(
          icon: Icons.forum_outlined,
          title: 'Aucune publication',
          message: 'Les publications de ce membre apparaîtront ici.',
        ),
      );

  Widget _buildComments() => PagedListView<MemberComment>(
        controller: _comments,
        moreLabel: 'Afficher plus de commentaires',
        autoLoad: true,
        emptyState: const EmptyState(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Aucun commentaire',
          message: 'Les commentaires de ce membre apparaîtront ici.',
        ),
        itemBuilder: (context, comment) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            title: Text(comment.body, maxLines: 4, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${comment.communityName} · ${comment.postTitle}\n'
              '${formatDate(comment.createdAt)} · score ${comment.score}',
            ),
            onTap: () => context.push(AppRoutes.post(comment.postId)),
          ),
        ),
      );
}

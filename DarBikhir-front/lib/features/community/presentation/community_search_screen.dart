import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/community_repository.dart';
import 'community_controllers.dart';
import 'widgets/community_list_view.dart';
import 'widgets/post_list_view.dart';

/// Searches the posts and the communities.
class CommunitySearchScreen extends StatefulWidget {
  const CommunitySearchScreen({
    super.key,
    required this.repository,
    required this.authController,
  });

  final CommunityRepository repository;
  final AuthController authController;

  @override
  State<CommunitySearchScreen> createState() => _CommunitySearchScreenState();
}

class _CommunitySearchScreenState extends State<CommunitySearchScreen> {
  final _queryController = TextEditingController();
  String _query = '';
  late final _posts = PostListController(
    repository: widget.repository,
    source: (sort, period, _, page) => widget.repository.searchPosts(
      query: _query,
      sort: sort,
      period: period,
      page: page,
    ),
  );

  @override
  void dispose() {
    _queryController.dispose();
    _posts.dispose();
    super.dispose();
  }

  void _search() {
    final query = _queryController.text.trim();
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _query = query);
    _posts.refresh();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            leading: backOrHomeButton(
              context,
              route: AppRoutes.community,
              tooltip: 'Toutes les communautés',
            ),
            title: TextField(
              controller: _queryController,
              autofocus: true,
              maxLength: 80,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                hintText: 'Publications et communautés',
                counterText: '',
                border: InputBorder.none,
              ),
            ),
            actions: [
              IconButton(
                onPressed: _search,
                tooltip: 'Lancer la recherche',
                icon: const Icon(Icons.search_rounded),
              ),
            ],
            bottom: const TabBar(
              tabs: [Tab(text: 'Publications'), Tab(text: 'Communautés')],
            ),
          ),
          body: SafeArea(
            child: _query.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: const [
                      EmptyState(
                        icon: Icons.search_rounded,
                        title: 'Que cherchez-vous ?',
                        message:
                            'Un quartier, une question, une arnaque à éviter…',
                      ),
                    ],
                  )
                : TabBarView(
                    children: [
                      PostListView(
                        controller: _posts,
                        repository: widget.repository,
                        authController: widget.authController,
                        emptyState: const EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'Aucune publication trouvée',
                          message: 'Essayez avec moins de mots.',
                        ),
                      ),
                      CommunityListView(
                        key: ValueKey(_query),
                        repository: widget.repository,
                        authController: widget.authController,
                        query: _query,
                      ),
                    ],
                  ),
          ),
        ),
      );
}

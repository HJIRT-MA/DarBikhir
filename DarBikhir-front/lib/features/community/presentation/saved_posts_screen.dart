import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/community_repository.dart';
import 'community_controllers.dart';
import 'widgets/post_list_view.dart';

/// Posts that the member keeps for later.
class SavedPostsScreen extends StatefulWidget {
  const SavedPostsScreen({
    super.key,
    required this.repository,
    required this.authController,
  });

  final CommunityRepository repository;
  final AuthController authController;

  @override
  State<SavedPostsScreen> createState() => _SavedPostsScreenState();
}

class _SavedPostsScreenState extends State<SavedPostsScreen> {
  late final _posts = PostListController(
    repository: widget.repository,
    source: (_, _, _, page) => widget.repository.fetchSaved(page: page),
  );

  @override
  void initState() {
    super.initState();
    _posts.refresh();
  }

  @override
  void dispose() {
    _posts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Publications enregistrées'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.community,
            tooltip: 'Toutes les communautés',
          ),
        ),
        body: SafeArea(
          child: PostListView(
            controller: _posts,
            repository: widget.repository,
            authController: widget.authController,
            sorts: const [],
            emptyState: const EmptyState(
              icon: Icons.bookmark_border_rounded,
              title: 'Rien d’enregistré',
              message: 'Enregistrez une publication pour la retrouver ici.',
            ),
          ),
        ),
      );
}

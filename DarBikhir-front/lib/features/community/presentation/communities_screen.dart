import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../data/community_repository.dart';
import '../models/community.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key, required this.repository});

  final CommunityRepository repository;

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  List<Community>? _communities;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<Community>? communities;
    String? error;
    try {
      communities = await widget.repository.fetchCommunities();
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger les communautés.';
    }
    if (!mounted) return;
    setState(() {
      _communities = communities ?? _communities;
      _errorMessage = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final communities = _communities;
    final errorMessage = _errorMessage;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Communauté')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  if (errorMessage != null) ...[
                    ErrorMessage(message: errorMessage),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Réessayer'),
                    ),
                  ] else if (communities == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (communities != null)
                    for (final kind in CommunityKind.values) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          kind.label,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: DarBikhirColors.darkGreen,
                          ),
                        ),
                      ),
                      for (final community in communities)
                        if (community.kind == kind)
                          Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              leading: Icon(
                                kind == CommunityKind.city
                                    ? Icons.location_city_rounded
                                    : Icons.tag_rounded,
                                color: DarBikhirColors.primaryGreen,
                              ),
                              title: Text(community.name),
                              subtitle: Text(community.description),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => context
                                  .push(AppRoutes.communityPosts(community.slug)),
                            ),
                          ),
                      const SizedBox(height: 14),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../deal/data/deal_repository.dart';
import '../../deal/models/deal.dart' show Conversation;
import '../../listings/data/listing_repository.dart';
import '../../listings/models/listing.dart' show Listing;
import '../data/pro_repository.dart';
import '../models/prospect.dart';
import 'pro_controllers.dart';
import 'prospect_dialog.dart';

/// Dashboard of a semsar: the prospects of each stage.
class ProScreen extends StatefulWidget {
  const ProScreen({
    super.key,
    required this.repository,
    required this.listingRepository,
    required this.dealRepository,
  });

  final ProRepository repository;
  final ListingRepository listingRepository;
  final DealRepository dealRepository;

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  late final _controller =
      ProspectBoardController(repository: widget.repository);
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Returns true when the change succeeded and the screen is still open.
  Future<bool> _run(Future<void> Function() change) async {
    setState(() => _isBusy = true);
    final error = await errorOf(change);
    if (!mounted) return false;
    setState(() => _isBusy = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
    return error == null;
  }

  Future<void> _edit([Prospect? prospect]) async {
    var listings = const <Listing>[];
    var conversations = const <Conversation>[];
    final loaded = await _run(
      () => Future.wait([
        widget.listingRepository
            .fetchMine()
            .then((page) => listings = page.items),
        widget.dealRepository
            .fetchConversations()
            .then((page) => conversations = page.items),
      ]),
    );
    if (!loaded || !mounted) return;
    final draft = await askForProspect(
      context,
      prospect: prospect,
      listings: listings,
      conversations: conversations,
    );
    if (draft == null || !mounted) return;
    final saved = await _run(
      () => prospect == null
          ? widget.repository.addProspect(draft)
          : widget.repository.updateProspect(prospect.id, draft),
    );
    if (saved) {
      // A new prospect starts at the first stage.
      await _controller.show(prospect?.stage ?? ProspectStage.isNew);
    }
  }

  Future<void> _move(Prospect prospect, ProspectStage stage) async {
    if (await _run(() => widget.repository.moveProspect(prospect.id, stage))) {
      await _controller.refresh();
    }
  }

  Future<void> _delete(Prospect prospect) async {
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer ce prospect ?',
      message: 'Les notes sur ${prospect.name} seront perdues.',
      action: 'Supprimer',
    );
    if (confirmed &&
        mounted &&
        await _run(() => widget.repository.deleteProspect(prospect.id))) {
      await _controller.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Espace pro'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.profile,
            tooltip: 'Mon profil',
          ),
          actions: [
            IconButton(
              onPressed: () => context.push(AppRoutes.proProfile),
              tooltip: 'Ma page pro',
              icon: const Icon(Icons.badge_outlined),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _isBusy ? null : _edit,
          icon: const Icon(Icons.person_add_alt_rounded),
          label: const Text('Prospect'),
        ),
        body: SafeArea(
          child: PagedListView<Prospect>(
            controller: _controller,
            moreLabel: 'Afficher plus de prospects',
            header: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => _buildDashboard(context),
            ),
            emptyState: const EmptyState(
              icon: Icons.people_outline_rounded,
              title: 'Aucun prospect à cette étape',
              message: 'Vous seul voyez les prospects que vous ajoutez.',
            ),
            itemBuilder: _buildProspect,
          ),
        ),
      );

  Widget _buildDashboard(BuildContext context) {
    final dashboard = _controller.dashboard;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Annonces publiées : ${dashboard?.publishedListings ?? '…'}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final stage in ProspectStage.values)
                ChoiceChip(
                  label: Text(
                    '${stage.label} (${dashboard?.prospects[stage] ?? '…'})',
                  ),
                  selected: stage == _controller.stage,
                  onSelected: (_) => _controller.show(stage),
                  selectedColor: DarBikhirColors.lightGreen,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProspect(BuildContext context, Prospect prospect) {
    final theme = Theme.of(context);
    final listingId = prospect.listingId;
    final conversationId = prospect.conversationId;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    prospect.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: DarBikhirColors.darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isBusy ? null : () => _edit(prospect),
                  tooltip: 'Modifier',
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  onPressed: _isBusy ? null : () => _delete(prospect),
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            if (prospect.phone case final phone?) SelectableText(phone),
            if (prospect.notes case final notes?) ...[
              const SizedBox(height: 4),
              Text(notes),
            ],
            const SizedBox(height: 4),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<ProspectStage>(
                  enabled: !_isBusy,
                  tooltip: 'Changer d’étape',
                  onSelected: (stage) => _move(prospect, stage),
                  itemBuilder: (_) => [
                    for (final stage in ProspectStage.values)
                      if (stage != prospect.stage)
                        PopupMenuItem(value: stage, child: Text(stage.label)),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: Text(prospect.stage.label),
                    side: BorderSide.none,
                    backgroundColor: DarBikhirColors.lightGreen,
                  ),
                ),
                if (listingId != null)
                  TextButton(
                    onPressed: () => context.push(AppRoutes.listing(listingId)),
                    child: Text(
                      prospect.listingTitle ?? 'Annonce',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (conversationId != null)
                  TextButton(
                    onPressed: () =>
                        context.push(AppRoutes.conversation(conversationId)),
                    child: const Text('Conversation'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

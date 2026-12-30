import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../assistant/presentation/assistant_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../notifications/presentation/notification_controllers.dart';
import '../../notifications/presentation/widgets/member_actions.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import 'listing_filter_sheet.dart';
import 'listing_list_controller.dart';
import 'toggle_favorite.dart';
import 'widgets/listing_card.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.controller,
    required this.repository,
    required this.authController,
    required this.unreadController,
  });

  final ExploreController controller;
  final ListingRepository repository;
  final AuthController authController;
  final UnreadCountController unreadController;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late final TextEditingController _searchController =
      TextEditingController(text: widget.controller.filter.query);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.ensureLoaded();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applyFilter(ListingFilter filter) =>
      widget.controller.applyFilter(filter);

  void _search() =>
      _applyFilter(widget.controller.filter.withQuery(_searchController.text));

  void _clearFilters() {
    _searchController.clear();
    _applyFilter(const ListingFilter());
  }

  Future<void> _openFilters() async {
    final filter = await showModalBottomSheet<ListingFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ListingFilterSheet(
        initial: widget.controller.filter.withQuery(_searchController.text),
      ),
    );
    if (filter != null) {
      _applyFilter(filter);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DarBikhir'),
        actions: [
          AssistantButton(authController: widget.authController),
          MemberActions(
            authController: widget.authController,
            unreadController: widget.unreadController,
          ),
        ],
      ),
      body: SafeArea(
        child: PagedListView<Listing>(
          moreLabel: 'Afficher plus d’annonces',
          controller: widget.controller,
          header: _buildHeader(context),
          emptyState: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => widget.controller.filter.isEmpty
                ? const EmptyState(
                    icon: Icons.apartment_rounded,
                    title: 'Aucune annonce publiée pour le moment',
                    message:
                        'Les nouvelles annonces apparaîtront ici dès leur publication.',
                  )
                : EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Aucune annonce ne correspond',
                    message:
                        'Élargissez votre recherche ou retirez certains filtres.',
                    action: FilledButton(
                      onPressed: _clearFilters,
                      child: const Text('Effacer les filtres'),
                    ),
                  ),
          ),
          itemBuilder: (context, listing) => ListingCard(
            listing: listing,
            repository: widget.repository,
            onTap: () => context.push(AppRoutes.listing(listing.id)),
            onFavoritePressed: () => toggleFavorite(
              context,
              listing: listing,
              authController: widget.authController,
              repository: widget.repository,
              exploreController: widget.controller,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final filter = widget.controller.filter;
        final total = widget.controller.total;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Trouvez votre prochain logement au Maroc',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: DarBikhirColors.darkGreen,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      hintText: 'Ville, quartier ou mot-clé',
                      prefixIcon: IconButton(
                        onPressed: _search,
                        tooltip: 'Rechercher',
                        icon: const Icon(Icons.search_rounded),
                      ),
                      filled: true,
                      fillColor: DarBikhirColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge.count(
                  count: filter.activeSheetFilters,
                  isLabelVisible: filter.activeSheetFilters > 0,
                  child: IconButton.filledTonal(
                    onPressed: _openFilters,
                    tooltip: 'Filtres',
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: () {
                  if (requireSignIn(
                    context,
                    widget.authController,
                    'Connectez-vous pour utiliser la recherche DarAI.',
                  )) {
                    context.push(AppRoutes.aiSearch);
                  }
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Recherche DarAI'),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final type in <PropertyType?>[null, ...PropertyType.values])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(type?.label ?? 'Tout'),
                        selected: filter.propertyType == type,
                        onSelected: (_) => _applyFilter(
                          filter
                              .withPropertyType(type)
                              .withQuery(_searchController.text),
                        ),
                        selectedColor: DarBikhirColors.lightGreen,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (total > 0) ...[
              Text(
                total == 1 ? '1 annonce' : '$total annonces',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: DarBikhirColors.darkGreen,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

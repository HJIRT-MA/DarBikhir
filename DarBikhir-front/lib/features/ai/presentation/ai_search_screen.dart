import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../listings/data/listing_repository.dart';
import '../../listings/models/listing.dart';
import '../../listings/models/listing_filter.dart';
import '../../listings/presentation/listing_filter_sheet.dart';
import '../../listings/presentation/listing_list_controller.dart';
import '../../listings/presentation/toggle_favorite.dart';
import '../../listings/presentation/widgets/listing_card.dart';
import '../data/ai_repository.dart';
import '../models/ai_search.dart';
import 'ai_search_controller.dart';

class AiSearchScreen extends StatefulWidget {
  const AiSearchScreen({
    super.key,
    required this.repository,
    required this.listingRepository,
    required this.authController,
    required this.exploreController,
  });

  final AiRepository repository;
  final ListingRepository listingRepository;
  final AuthController authController;
  final ExploreController exploreController;

  @override
  State<AiSearchScreen> createState() => _AiSearchScreenState();
}

class _AiSearchScreenState extends State<AiSearchScreen> {
  static const _examples = [
    'Appartement meublé à Casablanca moins de 5000 DH avec wifi',
    'Colocation étudiant Rabat près du tram',
    'Studio calme à Tanger courte durée',
    'Dar khawi f Fès max 3000 DH',
  ];

  late final _controller = AiSearchController(repository: widget.repository);
  final _queryController = TextEditingController();

  @override
  void dispose() {
    _queryController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _runSearch([String? suggestion]) {
    if (suggestion != null) {
      _queryController.text = suggestion;
    }
    _controller.search(_queryController.text);
  }

  Future<void> _openFilterSheet(AiCriteria criteria) async {
    final filter = await showModalBottomSheet<ListingFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ListingFilterSheet(initial: criteria.toListingFilter()),
    );
    if (filter != null && mounted) {
      await _controller.applyListingFilter(filter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recherche DarAI'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.explore,
          tooltip: 'Explorer',
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final criteria = _controller.criteria;
            final error = _controller.errorMessage;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'Décrivez le logement recherché en français, darija (latine ou arabe) ou anglais',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: DarBikhirColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _queryController,
                      maxLength: 300,
                      minLines: 2,
                      maxLines: 4,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _runSearch(),
                      decoration: InputDecoration(
                        hintText:
                            'Ex. Appartement meublé à Maârif moins de 5000 DH avec wifi',
                        filled: true,
                        fillColor: DarBikhirColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    PrimaryButton(
                      label: 'Rechercher avec DarAI',
                      icon: Icons.auto_awesome_rounded,
                      isLoading: _controller.isLoading,
                      onPressed: () => _runSearch(),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final example in _examples)
                          ActionChip(
                            label: Text(example),
                            onPressed: _controller.isLoading
                                ? null
                                : () => _runSearch(example),
                          ),
                      ],
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      ErrorMessage(
                        message: error,
                        onDismiss: _controller.clearError,
                      ),
                    ],
                    if (criteria != null) ...[
                      const SizedBox(height: 20),
                      _UnderstoodCriteriaCard(
                        criteria: criteria,
                        engine: _controller.engine,
                        fallbackUsed: _controller.fallbackUsed,
                        ignoredWords: _controller.ignoredWords,
                        onUpdate: _controller.updateCriteria,
                        onEditSheet: () => _openFilterSheet(criteria),
                      ),
                      const SizedBox(height: 16),
                      if (_controller.items.isEmpty && !_controller.isLoading)
                        EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'Aucune annonce ne correspond',
                          message:
                              'Retirez un critère ci-dessus ou ajustez votre budget.',
                          action: OutlinedButton(
                            onPressed: () => _openFilterSheet(criteria),
                            child: const Text('Modifier les filtres'),
                          ),
                        )
                      else ...[
                        Text(
                          _controller.total == 1
                              ? '1 annonce trouvée'
                              : '${_controller.total} annonces trouvées',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: DarBikhirColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final listing in _controller.items) ...[
                          ListingCard(
                            listing: listing,
                            repository: widget.listingRepository,
                            onTap: () =>
                                context.push(AppRoutes.listing(listing.id)),
                            onFavoritePressed: () => toggleFavorite(
                              context,
                              listing: listing,
                              authController: widget.authController,
                              repository: widget.listingRepository,
                              exploreController: widget.exploreController,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_controller.hasMore)
                          OutlinedButton(
                            onPressed: _controller.isLoadingMore
                                ? null
                                : _controller.loadMore,
                            child: _controller.isLoadingMore
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Afficher plus d’annonces'),
                          ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _UnderstoodCriteriaCard extends StatelessWidget {
  const _UnderstoodCriteriaCard({
    required this.criteria,
    required this.engine,
    required this.fallbackUsed,
    required this.ignoredWords,
    required this.onUpdate,
    required this.onEditSheet,
  });

  final AiCriteria criteria;
  final AiEngine? engine;
  final bool fallbackUsed;
  final List<String> ignoredWords;
  final Future<void> Function(AiCriteria) onUpdate;
  final VoidCallback onEditSheet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chips = _buildChips();
    final modeNote = switch ((engine, fallbackUsed)) {
      (_, true) => 'Critères compris par règles (modèle indisponible)',
      (AiEngine.llm, false) => 'Critères compris par le modèle de langage',
      _ => 'Critères compris automatiquement',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: DarBikhirColors.primaryGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    modeNote,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: DarBikhirColors.darkGreen,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onEditSheet,
                  child: const Text('Modifier'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (chips.isEmpty)
              Text(
                'Aucun filtre spécifique détecté : affichage des annonces récentes.',
                style: theme.textTheme.bodySmall,
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final chip in chips)
                    InputChip(
                      label: Text(chip.label),
                      deleteIcon: const Icon(Icons.close_rounded, size: 18),
                      onDeleted: () => onUpdate(chip.onDelete()),
                    ),
                ],
              ),
            if (ignoredWords.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Ignoré, car aucune annonce ne correspond : '
                '${ignoredWords.join(', ')}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<_CriteriaChip> _buildChips() {
    final list = <_CriteriaChip>[];
    if (criteria.city != null) {
      list.add(_CriteriaChip(
        label: 'Ville : ${criteria.city}',
        onDelete: criteria.withoutCity,
      ));
    }
    if (criteria.q != null) {
      list.add(_CriteriaChip(
        label: 'Mot-clé : ${criteria.q}',
        onDelete: criteria.withoutQuery,
      ));
    }
    if (criteria.propertyType != null) {
      list.add(_CriteriaChip(
        label: criteria.propertyType!.label,
        onDelete: criteria.withoutPropertyType,
      ));
    }
    if (criteria.rentalType != null) {
      list.add(_CriteriaChip(
        label: criteria.rentalType!.label,
        onDelete: criteria.withoutRentalType,
      ));
    }
    if (criteria.minPrice != null || criteria.maxPrice != null) {
      list.add(_CriteriaChip(
        label: _priceLabel(criteria.minPrice, criteria.maxPrice),
        onDelete: criteria.withoutPriceRange,
      ));
    }
    if (criteria.minBedrooms != null) {
      list.add(_CriteriaChip(
        label: '${criteria.minBedrooms}+ ch.',
        onDelete: criteria.withoutMinBedrooms,
      ));
    }
    if (criteria.furnished != null) {
      list.add(_CriteriaChip(
        label: criteria.furnished! ? 'Meublé' : 'Non meublé',
        onDelete: criteria.withoutFurnished,
      ));
    }
    if (criteria.availableOn != null) {
      list.add(_CriteriaChip(
        label: 'Dispo : ${formatDate(criteria.availableOn!)}',
        onDelete: criteria.withoutAvailableOn,
      ));
    }
    for (final feature in criteria.features) {
      list.add(_CriteriaChip(
        label: feature.label,
        onDelete: () => criteria.withoutFeature(feature),
      ));
    }
    if (criteria.sort != ListingSort.newest) {
      list.add(_CriteriaChip(
        label: 'Tri : ${criteria.sort.label}',
        onDelete: criteria.withoutSort,
      ));
    }
    return list;
  }

  static String _priceLabel(int? min, int? max) {
    if (min != null && max != null) {
      return '${formatPrice(min.toDouble())} – ${formatPrice(max.toDouble())}';
    }
    if (max != null) {
      return '≤ ${formatPrice(max.toDouble())}';
    }
    return '≥ ${formatPrice(min!.toDouble())}';
  }
}

class _CriteriaChip {
  const _CriteriaChip({required this.label, required this.onDelete});

  final String label;
  final AiCriteria Function() onDelete;
}

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../listings/models/listing.dart';
import '../../../listings/models/listing_filter.dart';
import '../../data/location_source.dart';
import '../../models/explore.dart';
import '../explore_actions.dart';
import '../explore_map_controller.dart';
import '../explore_theme.dart';
import 'offer_views.dart';
import 'place_suggestions.dart';

/// Content of the sheet: search, places, categories, then the offers shown on the map.
class ExploreSheet extends StatelessWidget {
  const ExploreSheet({
    super.key,
    required this.controller,
    required this.scrollController,
    required this.actions,
    required this.onSearch,
    required this.onHandleTap,
    required this.onSelect,
  });

  /// Below this number, the offers around the zone come first.
  static const _sparse = 4;

  final ExploreMapController controller;
  final ScrollController scrollController;
  final ExploreActions actions;
  final VoidCallback onSearch;
  /// Null in the side panel of a computer, which has a fixed height.
  final VoidCallback? onHandleTap;
  final ValueChanged<ExplorePin> onSelect;

  @override
  Widget build(BuildContext context) => Material(
        color: ExploreColors.background,
        elevation: 12,
        borderRadius: onHandleTap == null
            ? null
            : const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        // In a browser, the mouse drags the sheet like a finger.
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
            scrollbars: false,
          ),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => _buildList(context),
          ),
        ),
      );

  Widget _buildList(BuildContext context) {
    final result = controller.result;
    final nearby = _NearbyStrip(
      pins: result.nearby,
      actions: actions,
      onSelect: onSelect,
    );
    final isSparse = result.primary.length < _sparse;
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        SliverList.list(
          children: [
            if (onHandleTap case final onTap?)
              _Handle(onTap: onTap)
            else
              const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _SearchBar(controller: controller, onTap: onSearch),
            ),
            _Criteria(controller: controller),
            _Notices(controller: controller, onChooseZone: onSearch),
            // The choice of the assistant comes first; the search bar still leaves it.
            if (!controller.isShowingSelection) ...[
              _Places(controller: controller),
              _Categories(controller: controller, onBudget: onSearch),
            ],
            if (!isSparse) nearby,
            _ZoneTitle(controller: controller),
            if (!controller.isSearchingArea) _Radius(controller: controller),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: result.primary.length,
            itemBuilder: (context, index) {
              final pin = result.primary[index];
              return OfferTile(
                key: ValueKey('offer-${pin.id}'),
                pin: pin,
                photoUrl: actions.photoUrl(pin),
                onTap: () => onSelect(pin),
                onFavorite: () => actions.toggleFavorite(context, pin),
              );
            },
          ),
        ),
        SliverList.list(
          children: [
            if (!controller.isLoaded && controller.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [OfferSkeleton(), OfferSkeleton(), OfferSkeleton()],
                ),
              ),
            if (controller.isLoaded && result.primary.isEmpty)
              _EmptyZone(controller: controller),
            if (result.hasMore)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: OutlinedButton(
                  onPressed:
                      controller.isLoadingMore ? null : controller.loadMore,
                  child: Text(
                    'Afficher plus d’offres '
                    '(${result.primary.length} sur ${result.totalInZone})',
                  ),
                ),
              ),
            if (isSparse) nearby,
            SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
          ],
        ),
      ],
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Agrandir ou réduire le panneau',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: 26,
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ExploreColors.mutedText,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      );
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.controller, required this.onTap});

  final ExploreMapController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: ExploreColors.surfaceHigh,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: ExploreColors.text),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Où et pour combien ?',
                      style: TextStyle(
                        color: ExploreColors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.tune_rounded, color: ExploreColors.mutedText),
                ],
              ),
            ),
          ),
        ),
      );
}

/// What the map is filtered with, each criterion removable.
class _Criteria extends StatelessWidget {
  const _Criteria({required this.controller});

  final ExploreMapController controller;

  @override
  Widget build(BuildContext context) {
    final criteria = activeCriteria(controller.filter);
    final ignored = controller.ignoredWords;
    if (criteria.isEmpty && ignored.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final criterion in criteria)
                InputChip(
                  label: Text(criterion.label),
                  deleteButtonTooltipMessage: 'Retirer ${criterion.label}',
                  onDeleted: () => controller.applyFilter(criterion.without),
                ),
              if (criteria.length > 1)
                TextButton(
                  onPressed: controller.clearCriteria,
                  child: const Text('Tout effacer'),
                ),
            ],
          ),
          if (ignored.isNotEmpty)
            Text(
              'Ignoré, car aucune offre ne correspond : ${ignored.join(', ')}',
              style: const TextStyle(color: ExploreColors.mutedText),
            ),
        ],
      ),
    );
  }
}

/// Problems that do not stop the use of the map.
class _Notices extends StatelessWidget {
  const _Notices({required this.controller, required this.onChooseZone});

  final ExploreMapController controller;
  final VoidCallback onChooseZone;

  @override
  Widget build(BuildContext context) {
    final error = controller.errorMessage;
    final problem = controller.locationProblem;
    final notice = controller.notice;
    return Column(
      children: [
        if (controller.isShowingSelection)
          _Notice(
            icon: Icons.auto_awesome_rounded,
            text: 'Seules les annonces de l’assistant sont affichées.',
            action: 'Toutes les offres',
            onPressed: controller.showAllOffers,
          ),
        if (error != null)
          _Notice(
            icon: Icons.cloud_off_rounded,
            color: ExploreColors.alert,
            text: error,
            action: 'Réessayer',
            onPressed: controller.refresh,
          ),
        if (notice != null)
          _Notice(
            icon: Icons.info_outline_rounded,
            text: notice,
            action: 'Choisir un quartier',
            onPressed: onChooseZone,
          )
        else if (problem != null && !controller.isShowingSelection)
          _Notice(
            icon: Icons.location_off_outlined,
            text: problem == LocationProblem.denied
                ? 'Position non partagée'
                : 'Position introuvable',
            action: 'Choisir un quartier',
            onPressed: onChooseZone,
          ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    this.color = ExploreColors.accent,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          color: ExploreColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ExploreColors.outline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              // The action goes to the next line on a small phone or with large text.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      text,
                      style: const TextStyle(color: ExploreColors.text),
                    ),
                  ),
                  TextButton(onPressed: onPressed, child: Text(action)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Places extends StatelessWidget {
  const _Places({required this.controller});

  static const _shown = 3;

  final ExploreMapController controller;

  @override
  Widget build(BuildContext context) {
    final recent = controller.recentZones.take(2).toList();
    final suggested = controller.suggestedZones.take(_shown - recent.length);
    return Column(
      children: [
        for (final zone in recent)
          ZoneTile(
            zone: zone,
            isRecent: true,
            onTap: () => controller.chooseZone(zone),
          ),
        for (final zone in suggested)
          ZoneTile(zone: zone, onTap: () => controller.chooseZone(zone)),
      ],
    );
  }
}

/// Shortcuts to the rental and property types of the listings.
class _Categories extends StatelessWidget {
  const _Categories({required this.controller, required this.onBudget});

  static const _height = 148.0;

  final ExploreMapController controller;
  final VoidCallback onBudget;

  void _toggleRental(RentalType type) {
    final filter = controller.filter;
    _apply(
      rentalType: filter.rentalType == type ? null : type,
      propertyType: filter.propertyType,
    );
  }

  void _toggleProperty(PropertyType type) {
    final filter = controller.filter;
    _apply(
      rentalType: filter.rentalType,
      propertyType: filter.propertyType == type ? null : type,
    );
  }

  void _apply({RentalType? rentalType, PropertyType? propertyType}) {
    final filter = controller.filter;
    controller.applyFilter(
      ListingFilter(
        query: filter.query,
        city: filter.city,
        rentalType: rentalType,
        propertyType: propertyType,
        minPrice: filter.minPrice,
        maxPrice: filter.maxPrice,
        minBedrooms: filter.minBedrooms,
        furnished: filter.furnished,
        availableOn: filter.availableOn,
        features: filter.features,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = controller.filter;
    final maxPrice = filter.maxPrice;
    // Large text needs taller cards.
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: SizedBox(
        height: _height * scale.clamp(1, 1.6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _CategoryCard(
                title: 'Longue durée',
                subtitle: maxPrice == null
                    ? 'Fixez votre loyer max'
                    : 'Loyer max ${formatPrice(maxPrice.toDouble())}',
                icon: Icons.key_rounded,
                iconSize: 44,
                isSelected: filter.rentalType == RentalType.longTerm,
                onTap: () => _toggleRental(RentalType.longTerm),
                corner: IconButton(
                  onPressed: onBudget,
                  tooltip: 'Fixer un loyer maximum',
                  color: ExploreColors.accent,
                  icon: const Icon(Icons.payments_outlined),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 6,
                    child: _CategoryCard(
                      title: 'Courte durée',
                      subtitle: 'Prix par nuit',
                      icon: Icons.nights_stay_rounded,
                      isSelected: filter.rentalType == RentalType.shortTerm,
                      onTap: () => _toggleRental(RentalType.shortTerm),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    flex: 5,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _CategoryChip(
                            title: 'Colocation',
                            icon: Icons.groups_rounded,
                            isSelected:
                                filter.rentalType == RentalType.colocation,
                            onTap: () => _toggleRental(RentalType.colocation),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CategoryChip(
                            title: 'Studio',
                            icon: Icons.single_bed_rounded,
                            isSelected:
                                filter.propertyType == PropertyType.studio,
                            onTap: () => _toggleProperty(PropertyType.studio),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategorySurface extends StatelessWidget {
  const _CategorySurface({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: Material(
          color:
              isSelected ? ExploreColors.accentStrong : ExploreColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: isSelected ? ExploreColors.accent : ExploreColors.surface,
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: child),
        ),
      );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.iconSize = 26,
    required this.isSelected,
    required this.onTap,
    this.corner,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final double iconSize;
  final bool isSelected;
  final VoidCallback onTap;
  final Widget? corner;

  @override
  Widget build(BuildContext context) => _CategorySurface(
        label: '$title, $subtitle',
        isSelected: isSelected,
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: 10,
              bottom: 8,
              child: Icon(
                icon,
                size: iconSize,
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.5)
                    : ExploreColors.accent.withValues(alpha: 0.55),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : ExploreColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (corner != null) Positioned(left: 2, bottom: 0, child: corner!),
          ],
        ),
      );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.title,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _CategorySurface(
        label: title,
        isSelected: isSelected,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: isSelected ? Colors.white : ExploreColors.accent,
                  ),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

const _sectionTitleStyle = TextStyle(
  color: ExploreColors.text,
  fontSize: 16,
  fontWeight: FontWeight.w700,
);

class _NearbyStrip extends StatelessWidget {
  const _NearbyStrip({
    required this.pins,
    required this.actions,
    required this.onSelect,
  });

  final List<ExplorePin> pins;
  final ExploreActions actions;
  final ValueChanged<ExplorePin> onSelect;

  @override
  Widget build(BuildContext context) {
    if (pins.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Text('Offres proches aux alentours', style: _sectionTitleStyle),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final pin in pins)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: NearbyOfferCard(
                    key: ValueKey('nearby-${pin.id}'),
                    pin: pin,
                    photoUrl: actions.photoUrl(pin),
                    onTap: () => onSelect(pin),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _ZoneTitle extends StatelessWidget {
  const _ZoneTitle({required this.controller});

  final ExploreMapController controller;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        child: Text(
          controller.isLoaded && controller.result.totalInZone > 0
              ? '${controller.zoneName} · ${offersLabel(controller.result.totalInZone)}'
              : controller.zoneName,
          style: _sectionTitleStyle,
        ),
      );
}

/// How far around the pin the offers are searched.
class _Radius extends StatelessWidget {
  const _Radius({required this.controller});

  final ExploreMapController controller;

  @override
  Widget build(BuildContext context) {
    final smaller = controller.smallerRadiusKm;
    final larger = controller.largerRadiusKm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 10, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Rayon : ${formatDistance(controller.radiusKm * 1000)}',
              style: const TextStyle(color: ExploreColors.mutedText),
            ),
          ),
          IconButton.filledTonal(
            onPressed:
                smaller == null ? null : () => controller.changeRadius(smaller),
            tooltip: 'Réduire le rayon',
            icon: const Icon(Icons.remove_rounded),
          ),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            onPressed:
                larger == null ? null : () => controller.changeRadius(larger),
            tooltip: 'Agrandir le rayon',
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

String offersLabel(int count) => switch (count) {
      0 => 'aucune offre',
      1 => '1 offre',
      _ => '$count offres',
    };

class _EmptyZone extends StatelessWidget {
  const _EmptyZone({required this.controller});

  final ExploreMapController controller;

  @override
  Widget build(BuildContext context) {
    final canWiden =
        !controller.isSearchingArea && controller.radiusKm < 50;
    final wider = (controller.radiusKm * 2).clamp(1, 50) * 1000;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Aucune offre ici pour ces critères.',
            style: TextStyle(color: ExploreColors.mutedText),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canWiden)
                FilledButton(
                  onPressed: controller.widenZone,
                  child: Text('Élargir à ${formatDistance(wider)}'),
                ),
              if (!controller.filter.isEmpty)
                OutlinedButton(
                  onPressed: controller.clearCriteria,
                  child: const Text('Effacer les critères'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

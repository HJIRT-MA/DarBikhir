import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../auth/presentation/auth_controller.dart';

enum VisitorPropertyFilter {
  all('Tout'),
  apartment('Appartement'),
  house('Maison'),
  studio('Studio'),
  room('Chambre');

  const VisitorPropertyFilter(this.label);
  final String label;
}

class VisitorDashboardScreen extends StatefulWidget {
  const VisitorDashboardScreen({
    super.key,
    required this.authController,
  });

  final AuthController authController;

  @override
  State<VisitorDashboardScreen> createState() => _VisitorDashboardScreenState();
}

class _VisitorDashboardScreenState extends State<VisitorDashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  VisitorPropertyFilter _selectedFilter = VisitorPropertyFilter.all;
  int _selectedTab = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAuthOrProfile() {
    final isAuthenticated = widget.authController.state.isAuthenticated;
    context.go(isAuthenticated ? AppRoutes.profile : AppRoutes.welcome);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.authController,
      builder: (context, _) {
        final isAuthenticated = widget.authController.state.isAuthenticated;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: DarBikhirColors.lightGreen,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.home_work_rounded,
                    size: 18,
                    color: DarBikhirColors.primaryGreen,
                  ),
                ),
                const SizedBox(width: 8),
                const Text('DarBikhir'),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: _openAuthOrProfile,
                icon: Icon(
                  isAuthenticated
                      ? Icons.account_circle_outlined
                      : Icons.login_rounded,
                  size: 18,
                ),
                label: Text(isAuthenticated ? 'Mon profil' : 'Connexion'),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: _selectedTab == 0
                ? _ExploreEmptyView(
                    theme: theme,
                    searchController: _searchController,
                    selectedFilter: _selectedFilter,
                    onFilterChanged: (filter) {
                      setState(() => _selectedFilter = filter);
                    },
                    isAuthenticated: isAuthenticated,
                    onAuthAction: _openAuthOrProfile,
                  )
                : _FavoritesEmptyView(
                    theme: theme,
                    isAuthenticated: isAuthenticated,
                    onAuthAction: _openAuthOrProfile,
                  ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedTab,
            onDestinationSelected: (index) {
              if (index == 2) {
                _openAuthOrProfile();
                return;
              }
              setState(() => _selectedTab = index);
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore_rounded),
                label: 'Explorer',
              ),
              const NavigationDestination(
                icon: Icon(Icons.favorite_border_rounded),
                selectedIcon: Icon(Icons.favorite_rounded),
                label: 'Favoris',
              ),
              NavigationDestination(
                icon: Icon(
                  isAuthenticated
                      ? Icons.person_outline_rounded
                      : Icons.login_rounded,
                ),
                selectedIcon: Icon(
                  isAuthenticated
                      ? Icons.person_rounded
                      : Icons.login_rounded,
                ),
                label: isAuthenticated ? 'Profil' : 'Compte',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ExploreEmptyView extends StatelessWidget {
  const _ExploreEmptyView({
    required this.theme,
    required this.searchController,
    required this.selectedFilter,
    required this.onFilterChanged,
    required this.isAuthenticated,
    required this.onAuthAction,
  });

  final ThemeData theme;
  final TextEditingController searchController;
  final VisitorPropertyFilter selectedFilter;
  final ValueChanged<VisitorPropertyFilter> onFilterChanged;
  final bool isAuthenticated;
  final VoidCallback onAuthAction;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  DarBikhirColors.primaryGreen,
                  DarBikhirColors.darkGreen,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isAuthenticated ? 'Mode exploration' : 'Mode visiteur',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Trouvez votre prochain logement au Maroc',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Appartements, maisons, studios et colocations vérifiés.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: searchController,
            decoration: InputDecoration(
              hintText: 'Rechercher une ville ou un quartier...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: DarBikhirColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: DarBikhirColors.primaryGreen.withValues(alpha: 0.18),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: DarBikhirColors.primaryGreen.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: VisitorPropertyFilter.values.map((filter) {
                final selected = filter == selectedFilter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter.label),
                    selected: selected,
                    onSelected: (_) => onFilterChanged(filter),
                    selectedColor: DarBikhirColors.lightGreen,
                    labelStyle: TextStyle(
                      color: selected
                          ? DarBikhirColors.darkGreen
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Annonces à découvrir',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: DarBikhirColors.darkGreen,
                ),
              ),
              Text(
                selectedFilter.label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: DarBikhirColors.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: DarBikhirColors.lightGreen,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.apartment_rounded,
                      size: 32,
                      color: DarBikhirColors.primaryGreen,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Aucune annonce publiée pour le moment',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: DarBikhirColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cette section accueillera prochainement les annonces immobilières (${selectedFilter.label.toLowerCase()}) dès l’activation du module catalogue.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  if (!isAuthenticated) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: onAuthAction,
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: const Text('Se connecter / Créer un compte'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoritesEmptyView extends StatelessWidget {
  const _FavoritesEmptyView({
    required this.theme,
    required this.isAuthenticated,
    required this.onAuthAction,
  });

  final ThemeData theme;
  final bool isAuthenticated;
  final VoidCallback onAuthAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: DarBikhirColors.lightGreen,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.favorite_outline_rounded,
                    size: 32,
                    color: DarBikhirColors.primaryGreen,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Vos favoris sont vides',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: DarBikhirColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isAuthenticated
                      ? 'Enregistrez vos logements préférés ici dès que les annonces seront disponibles.'
                      : 'Connectez-vous à votre compte DarBikhir pour sauvegarder et retrouver vos annonces favorites.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                if (!isAuthenticated) ...[
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onAuthAction,
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: const Text('Se connecter'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

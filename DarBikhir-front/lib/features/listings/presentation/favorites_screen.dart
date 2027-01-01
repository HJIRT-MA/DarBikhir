import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import 'listing_list_controller.dart';
import 'toggle_favorite.dart';
import 'widgets/listing_card.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.repository,
    required this.exploreController,
    required this.authController,
  });

  final ListingRepository repository;
  final ExploreController exploreController;
  final AuthController authController;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final FavoritesController _controller =
      FavoritesController(repository: widget.repository);

  @override
  void initState() {
    super.initState();
    if (widget.authController.state.isAuthenticated) {
      _controller.refresh();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _removeFavorite(Listing listing) async {
    final updated = await toggleFavorite(
      context,
      listing: listing,
      authController: widget.authController,
      repository: widget.repository,
      exploreController: widget.exploreController,
    );
    if (updated != null) {
      _controller.remove(updated.id);
    }
  }

  Future<void> _open(Listing listing) async {
    await context.push(AppRoutes.listing(listing.id));
    // The heart may have been changed on the detail screen.
    if (mounted) {
      await _controller.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes favoris'),
        leading: backOrHomeButton(
          context,
          route: widget.authController.state.isAuthenticated
              ? AppRoutes.profile
              : AppRoutes.explore,
          tooltip: 'Retour',
        ),
      ),
      body: SafeArea(
        child: widget.authController.state.isAuthenticated
            ? PagedListView<Listing>(
                moreLabel: 'Afficher plus d’annonces',
                controller: _controller,
                emptyState: const EmptyState(
                  icon: Icons.favorite_outline_rounded,
                  title: 'Vos favoris sont vides',
                  message:
                      'Touchez le cœur d’une annonce pour la retrouver ici.',
                ),
                itemBuilder: (context, listing) => ListingCard(
                  listing: listing,
                  repository: widget.repository,
                  onTap: () => _open(listing),
                  onFavoritePressed: () => _removeFavorite(listing),
                ),
              )
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: EmptyState(
                    icon: Icons.favorite_outline_rounded,
                    title: 'Vos favoris sont vides',
                    message:
                        'Connectez-vous pour enregistrer des annonces et les retrouver ici.',
                    action: FilledButton.icon(
                      onPressed: () =>
                          context.go(AppRoutes.signIn(AppRoutes.favorites)),
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: const Text('Se connecter'),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

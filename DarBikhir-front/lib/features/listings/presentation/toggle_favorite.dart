import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import 'listing_list_controller.dart';

/// Saves the change, then updates the search results.
/// Returns the updated listing, or null when nothing changed.
Future<Listing?> toggleFavorite(
  BuildContext context, {
  required Listing listing,
  required AuthController authController,
  required ListingRepository repository,
  required ExploreController exploreController,
}) async {
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  final router = GoRouter.of(context);

  if (!authController.state.isAuthenticated) {
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Connectez-vous pour enregistrer des favoris.'),
        action: SnackBarAction(
          label: 'Se connecter',
          onPressed: () => router.go(AppRoutes.welcome),
        ),
      ),
    );
    return null;
  }

  try {
    await repository.setFavorite(listing.id, favorite: !listing.isFavorite);
  } on AppException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
  final updated = listing.withFavorite(!listing.isFavorite);
  exploreController.replace(updated);
  return updated;
}

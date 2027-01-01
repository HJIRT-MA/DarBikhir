import 'package:flutter/material.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_message.dart';
import '../../../listings/data/listing_repository.dart';
import '../../../listings/models/listing.dart';

/// Lets the member choose one of the favorite listings. Returns null when nothing is chosen.
Future<Listing?> chooseListing(
  BuildContext context, {
  required ListingRepository repository,
}) =>
    showModalBottomSheet<Listing>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.7,
        child: _FavoriteListings(repository: repository),
      ),
    );

class _FavoriteListings extends StatefulWidget {
  const _FavoriteListings({required this.repository});

  final ListingRepository repository;

  @override
  State<_FavoriteListings> createState() => _FavoriteListingsState();
}

class _FavoriteListingsState extends State<_FavoriteListings> {
  late Future<ListingPage> _favorites = widget.repository.fetchFavorites();

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _favorites,
        builder: (context, snapshot) {
          final error = snapshot.error;
          final listings =
              snapshot.data?.listings.where((l) => l.isPublished).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text(
                'Vos annonces favorites',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (error != null) ...[
                ErrorMessage(
                  message: error is AppException
                      ? error.message
                      : 'Impossible de charger vos favoris.',
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(
                    () => _favorites = widget.repository.fetchFavorites(),
                  ),
                  child: const Text('Réessayer'),
                ),
              ] else if (listings == null)
                const Center(child: CircularProgressIndicator())
              else if (listings.isEmpty)
                const EmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'Aucune annonce favorite',
                  message: 'Ajoutez une annonce à vos favoris, ou ouvrez-la et '
                      'choisissez « En parler dans la communauté ».',
                )
              else
                for (final listing in listings)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.home_work_outlined),
                    title: Text(listing.title),
                    subtitle: Text(
                      '${listing.district}, ${listing.city} · ${formatPrice(listing.price)}',
                    ),
                    onTap: () => Navigator.of(context).pop(listing),
                  ),
            ],
          );
        },
      );
}

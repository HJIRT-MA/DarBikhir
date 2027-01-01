import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/hidden_notice.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import 'listing_list_controller.dart';
import 'widgets/listing_card.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({
    super.key,
    required this.repository,
    required this.exploreController,
    required this.authController,
  });

  final ListingRepository repository;
  final ExploreController exploreController;
  final AuthController authController;

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  late final MyListingsController _controller =
      MyListingsController(repository: widget.repository);
  String? _busyListingId;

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

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) {
      await _controller.refresh();
    }
  }

  Future<void> _publish(Listing listing) async {
    if (listing.images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ajoutez au moins une photo avant de publier.'),
        ),
      );
      await _open(AppRoutes.editListing(listing.id));
      return;
    }
    await _changeStatus(listing, widget.repository.publish);
  }

  Future<void> _archive(Listing listing) async {
    final confirmed = await confirmAction(
      context,
      title: 'Archiver cette annonce ?',
      message: listing.isHidden
          ? 'Elle est masquée par la modération : vous ne pourrez pas la publier de nouveau tant qu’elle n’est pas rétablie.'
          : 'Elle ne sera plus visible dans les recherches. Vous pourrez la publier de nouveau.',
      action: 'Archiver',
    );
    if (confirmed) {
      await _changeStatus(listing, widget.repository.archive);
    }
  }

  Future<void> _changeStatus(
    Listing listing,
    Future<Listing> Function(String id) action,
  ) async {
    setState(() => _busyListingId = listing.id);
    String? error;
    try {
      _controller.replace(await action(listing.id));
      widget.exploreController.markStale();
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    setState(() => _busyListingId = null);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes annonces'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.profile,
          tooltip: 'Mon compte',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(AppRoutes.newListing),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvelle annonce'),
      ),
      body: SafeArea(
        child: PagedListView<Listing>(
          moreLabel: 'Afficher plus d’annonces',
          controller: _controller,
          emptyState: const EmptyState(
            icon: Icons.add_home_work_outlined,
            title: 'Vous n’avez pas encore d’annonce',
            message:
                'Créez un brouillon, ajoutez vos photos, puis publiez-le quand il est prêt.',
          ),
          itemBuilder: (context, listing) => ListingCard(
            listing: listing,
            repository: widget.repository,
            showStatus: true,
            onTap: () => _open(AppRoutes.listing(listing.id)),
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (listing.isHidden)
                  HiddenNotice(reason: listing.hiddenReason),
                _buildActions(listing),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActions(Listing listing) {
    final isBusy = _busyListingId == listing.id;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed:
                isBusy ? null : () => _open(AppRoutes.editListing(listing.id)),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Modifier'),
          ),
          if (!listing.isPublished && !listing.isHidden)
            TextButton.icon(
              onPressed: isBusy ? null : () => _publish(listing),
              icon: const Icon(Icons.publish_rounded, size: 18),
              label: const Text('Publier'),
            ),
          if (listing.status != ListingStatus.archived)
            TextButton.icon(
              onPressed: isBusy ? null : () => _archive(listing),
              icon: const Icon(Icons.archive_outlined, size: 18),
              label: const Text('Archiver'),
            ),
        ],
      ),
    );
  }
}

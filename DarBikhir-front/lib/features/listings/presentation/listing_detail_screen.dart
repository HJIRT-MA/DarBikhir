import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/hidden_notice.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../deal/data/deal_repository.dart';
import '../../deal/presentation/contact_owner.dart';
import '../../moderation/data/moderation_repository.dart';
import '../../moderation/models/report.dart';
import '../../moderation/presentation/report_dialog.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import 'listing_list_controller.dart';
import 'toggle_favorite.dart';
import 'widgets/listing_card.dart';
import 'widgets/listing_photo.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({
    super.key,
    required this.listingId,
    required this.repository,
    required this.exploreController,
    required this.authController,
    required this.moderationRepository,
    required this.dealRepository,
  });

  final String listingId;
  final ListingRepository repository;
  final ExploreController exploreController;
  final AuthController authController;
  final ModerationRepository moderationRepository;
  final DealRepository dealRepository;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  Listing? _listing;
  String? _errorMessage;
  bool _isContacting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    Listing? listing;
    String? error;
    try {
      listing = await widget.repository.fetch(widget.listingId);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette annonce.';
    }
    if (!mounted) return;
    setState(() {
      _listing = listing ?? _listing;
      _errorMessage = error;
    });
  }

  Future<void> _toggleFavorite(Listing listing) async {
    final updated = await toggleFavorite(
      context,
      listing: listing,
      authController: widget.authController,
      repository: widget.repository,
      exploreController: widget.exploreController,
    );
    if (updated != null && mounted) {
      setState(() => _listing = updated);
    }
  }

  Future<void> _contact(Listing listing) async {
    if (!requireSignIn(
      context,
      widget.authController,
      'Connectez-vous pour contacter l’auteur de l’annonce.',
    )) {
      return;
    }
    setState(() => _isContacting = true);
    String? conversationId;
    String? error;
    try {
      conversationId = await contactOwner(
        context,
        repository: widget.dealRepository,
        listing: listing,
      );
    } on AppException catch (e) {
      // The form is already checked: the server refuses blocked members.
      error = e.type == AppErrorType.unknown
          ? 'Vous ne pouvez pas contacter ce membre.'
          : e.message;
    } catch (_) {
      error = 'Impossible d’envoyer votre message.';
    }
    if (!mounted) return;
    setState(() => _isContacting = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    } else if (conversationId != null) {
      await context.push(AppRoutes.conversation(conversationId));
    }
  }

  Future<void> _edit(Listing listing) async {
    await context.push(AppRoutes.editListing(listing.id));
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = _listing;
    final isOwner = listing != null &&
        listing.ownerId == widget.authController.state.profile?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Annonce'),
        // Opened from a link, the screen has nothing to go back to.
        leading: context.canPop()
            ? null
            : IconButton(
                onPressed: () => context.go(AppRoutes.explore),
                tooltip: 'Explorer les annonces',
                icon: const Icon(Icons.home_outlined),
              ),
        actions: [
          if (listing != null && listing.isPublished)
            IconButton(
              onPressed: () {
                if (requireSignIn(
                  context,
                  widget.authController,
                  'Connectez-vous pour publier.',
                )) {
                  context.push(AppRoutes.newPostAbout(listing.id));
                }
              },
              tooltip: 'En parler dans la communauté',
              icon: const Icon(Icons.forum_outlined),
            ),
          if (isOwner)
            IconButton(
              onPressed: () => _edit(listing),
              tooltip: 'Modifier l’annonce',
              icon: const Icon(Icons.edit_outlined),
            )
          else if (listing != null) ...[
            IconButton(
              onPressed: () => reportContent(
                context,
                authController: widget.authController,
                repository: widget.moderationRepository,
                targetType: ReportTargetType.listing,
                targetId: listing.id,
              ),
              tooltip: 'Signaler l’annonce',
              icon: const Icon(Icons.flag_outlined),
            ),
            FavoriteButton(
              isFavorite: listing.isFavorite,
              onPressed: () => _toggleFavorite(listing),
            ),
          ],
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: listing == null || isOwner || !listing.isPublished
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: PrimaryButton(
                label: 'Contacter',
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: _isContacting ? null : () => _contact(listing),
              ),
            ),
      body: SafeArea(
        child: listing != null
            ? _ListingDetails(listing: listing, repository: widget.repository)
            : _errorMessage != null
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: ErrorMessage(message: _errorMessage!),
                  )
                : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ListingDetails extends StatelessWidget {
  const _ListingDetails({required this.listing, required this.repository});

  final Listing listing;
  final ListingRepository repository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final address = listing.address;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (listing.isHidden) HiddenNotice(reason: listing.hiddenReason),
            _Gallery(
              key: ValueKey(listing.images.map((image) => image.id).join()),
              listing: listing,
              repository: repository,
            ),
            const SizedBox(height: 16),
            Text(
              listing.priceLabel,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: DarBikhirColors.primaryGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              listing.title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: DarBikhirColors.darkGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            _IconLine(icon: Icons.place_outlined, text: listing.location),
            if (address != null)
              _IconLine(
                icon: Icons.lock_outline_rounded,
                text: '$address (visible par vous uniquement)',
              ),
            _IconLine(
              icon: Icons.event_available_outlined,
              text: listing.availabilityLabel,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final fact in [
                  listing.propertyType.label,
                  listing.rentalType.label,
                  '${listing.area} m²',
                  _count(listing.bedrooms, 'chambre', 'chambres'),
                  _count(listing.bathrooms, 'salle de bain', 'salles de bain'),
                  listing.furnished ? 'Meublé' : 'Non meublé',
                ])
                  Chip(label: Text(fact)),
              ],
            ),
            const SizedBox(height: 18),
            Text('Description', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              listing.description,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
            ),
            if (listing.features.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Équipements et préférences',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              for (final feature in ListingFeature.values)
                if (listing.features.contains(feature))
                  _IconLine(icon: Icons.check_rounded, text: feature.label),
            ],
            const SizedBox(height: 18),
            _IconLine(
              icon: Icons.person_outline_rounded,
              text: 'Proposé par ${listing.ownerName}',
            ),
            if (listing.isOwnerVerified)
              TextButton.icon(
                onPressed: () =>
                    context.push(AppRoutes.semsar(listing.ownerId)),
                icon: const Icon(Icons.verified_rounded, size: 18),
                label: const Text('Semsar vérifié : voir sa page'),
              ),
          ],
        ),
      ),
    );
  }

  static String _count(int value, String singular, String plural) =>
      '$value ${value > 1 ? plural : singular}';
}

class _Gallery extends StatefulWidget {
  const _Gallery({
    super.key,
    required this.listing,
    required this.repository,
  });

  final Listing listing;
  final ListingRepository repository;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _show(int index) => _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );

  @override
  Widget build(BuildContext context) {
    final images = widget.listing.images;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (images.isEmpty)
              ListingPhoto(
                repository: widget.repository,
                listing: widget.listing,
                image: null,
              )
            else
              PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _index = index),
                children: [
                  for (final image in images)
                    ListingPhoto(
                      repository: widget.repository,
                      listing: widget.listing,
                      image: image,
                    ),
                ],
              ),
            // A mouse cannot swipe, so the web version needs buttons.
            if (_index > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton.filledTonal(
                  onPressed: () => _show(_index - 1),
                  tooltip: 'Photo précédente',
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              ),
            if (_index < images.length - 1)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton.filledTonal(
                  onPressed: () => _show(_index + 1),
                  tooltip: 'Photo suivante',
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            if (images.length > 1)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.all(10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_index + 1} / ${images.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: DarBikhirColors.primaryGreen),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

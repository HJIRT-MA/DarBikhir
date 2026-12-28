import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../deal/data/deal_repository.dart';
import '../../deal/presentation/contact_owner.dart';
import '../../deal/presentation/offer_dialog.dart';
import '../../deal/presentation/visit_dialog.dart';
import '../../listings/data/listing_repository.dart';
import '../../listings/models/listing.dart';
import '../../listings/presentation/listing_list_controller.dart';
import '../models/explore.dart';
import 'explore_map_controller.dart';

/// What a member does with an offer of the map, with the existing favorites, offers, visits and chat.
class ExploreActions {
  const ExploreActions({
    required this._authController,
    required this._listingRepository,
    required this._dealRepository,
    required this._mapController,
    required this._listController,
  });

  final AuthController _authController;
  final ListingRepository _listingRepository;
  final DealRepository _dealRepository;
  final ExploreMapController _mapController;
  final ExploreController _listController;

  String? photoUrl(ExplorePin pin) {
    final path = pin.thumbnailUrl;
    return path == null
        ? null
        : _listingRepository.publicPhotoUrl(ListingImage(id: pin.id, url: path));
  }

  Future<void> open(BuildContext context, ExplorePin pin) =>
      _visit(context, AppRoutes.listing(pin.id));

  Future<void> openSemsar(BuildContext context, ExplorePin pin) =>
      _visit(context, AppRoutes.semsar(pin.semsarId!));

  /// Hearts, prices and offers may have changed on the other screen.
  Future<void> _visit(BuildContext context, String location) async {
    await context.push(location);
    await _mapController.refresh();
  }

  Future<void> toggleFavorite(BuildContext context, ExplorePin pin) async {
    if (!requireSignIn(
      context,
      _authController,
      'Connectez-vous pour enregistrer des favoris.',
    )) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    try {
      await _listingRepository.setFavorite(pin.id, favorite: !pin.isFavorite);
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    _mapController.showFavorite(pin.id, isFavorite: !pin.isFavorite);
    _listController.markStale();
  }

  Future<void> contact(BuildContext context, ExplorePin pin) => _talk(
        context,
        pin,
        signInMessage: 'Connectez-vous pour contacter l’auteur de l’annonce.',
      );

  Future<void> proposePrice(BuildContext context, ExplorePin pin) async {
    const signInMessage = 'Connectez-vous pour proposer un prix.';
    if (!requireSignIn(context, _authController, signInMessage)) return;
    final draft = await askForOffer(
      context,
      title: 'Proposer un prix',
      priceUnit: pin.rentalType.priceUnit,
    );
    if (draft == null || !context.mounted) return;
    final amount = '${formatPrice(draft.amount)} / ${pin.rentalType.priceUnit}';
    await _talk(
      context,
      pin,
      signInMessage: signInMessage,
      firstMessage: 'Bonjour, je vous propose $amount pour ce logement.',
      then: (conversationId) =>
          _dealRepository.proposeOffer(conversationId, draft),
      conflictMessage:
          'Une offre est déjà en attente dans cette conversation.',
    );
  }

  Future<void> proposeVisit(BuildContext context, ExplorePin pin) async {
    const signInMessage = 'Connectez-vous pour proposer une visite.';
    if (!requireSignIn(context, _authController, signInMessage)) return;
    final messenger = ScaffoldMessenger.of(context);
    final date = await askForVisitDate(context);
    if (date == null || !context.mounted) return;
    if (!date.isAfter(DateTime.now())) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(pastVisitMessage)));
      return;
    }
    await _talk(
      context,
      pin,
      signInMessage: signInMessage,
      firstMessage: 'Bonjour, j’aimerais visiter ce logement.',
      then: (conversationId) =>
          _dealRepository.proposeVisit(conversationId, date),
    );
  }

  /// Finds or opens the conversation, runs [then] in it, and shows it.
  /// The server applies the rules: blocked members, archived listings, one offer at a time.
  Future<void> _talk(
    BuildContext context,
    ExplorePin pin, {
    required String signInMessage,
    String? firstMessage,
    Future<void> Function(String conversationId)? then,
    String? conflictMessage,
  }) async {
    if (!requireSignIn(context, _authController, signInMessage)) return;
    final messenger = ScaffoldMessenger.of(context);
    String? conversationId;
    String? error;
    try {
      final listing = await _listingRepository.fetch(pin.id);
      if (!context.mounted) return;
      conversationId = await (firstMessage == null
          ? contactOwner(context, repository: _dealRepository, listing: listing)
          : contactOwner(
              context,
              repository: _dealRepository,
              listing: listing,
              firstMessage: firstMessage,
            ));
      if (conversationId == null) return;
      await then?.call(conversationId);
    } on AppException catch (e) {
      error = switch (e.type) {
        AppErrorType.unknown => conversationId == null
            ? 'Vous ne pouvez pas contacter ce membre.'
            : 'Ce n’est plus possible dans cette conversation.',
        AppErrorType.conflict => conflictMessage ?? e.message,
        _ => e.message,
      };
    } catch (_) {
      error = 'Impossible d’envoyer votre demande.';
    }
    if (error != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
    if (conversationId != null && context.mounted) {
      await _visit(context, AppRoutes.conversation(conversationId));
    }
  }
}

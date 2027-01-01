import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/explore/models/explore.dart';
import 'package:darbikhir_front/features/listings/data/photo_picker.dart';
import 'package:darbikhir_front/features/listings/models/listing.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';
import 'package:darbikhir_front/features/listings/presentation/listing_form_screen.dart';
import 'package:darbikhir_front/features/listings/presentation/listing_list_controller.dart';

import 'fakes.dart';

Future<void> _openExplore(
  WidgetTester tester,
  FakeListingRepository repository, {
  UserProfile? profile,
  FakeModerationRepository? moderation,
}) async {
  await tester.pumpWidget(
    DarBikhirApp(
      authController:
          AuthController(repository: FakeAuthRepository(profile: profile)),
      listingRepository: repository,
      communityRepository: FakeCommunityRepository(),
      moderationRepository: moderation ?? FakeModerationRepository(),
      dealRepository: FakeDealRepository(),
      notificationRepository: FakeNotificationRepository(),
      proRepository: FakeProRepository(),
      darAiRepository: FakeDarAiRepository(),
      exploreSources: fakeExploreSources(),
    ),
  );
  await tester.pumpAndSettle();
  if (profile == null) {
    await tester.ensureVisible(find.text('Continuer en tant que visiteur'));
    await tester.tap(find.text('Continuer en tant que visiteur'));
    await tester.pumpAndSettle();
  }
  // Everyone arrives on the map; the list is its other view.
  await tester.tap(find.byTooltip('Voir en liste'));
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  // After enterText, the next frame scrolls back to the text field: let it finish first.
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('models', () {
    test('prices and dates use the French format', () {
      expect(formatPrice(4500), '4\u00A0500\u00A0DH');
      expect(formatPrice(1250000.5), '1\u00A0250\u00A0000,50\u00A0DH');
      expect(formatPrice(900), '900\u00A0DH');
      expect(formatDate(DateTime(2027, 6, 1)), '01/06/2027');
      expect(toIsoDate(DateTime(2027, 6, 1)), '2027-06-01');
    });

    test('a listing is read from the API answer', () {
      final listing = Listing.fromJson({
        'id': 'abc',
        'ownerId': 'owner',
        'ownerName': 'Salma',
        'title': 'Chambre calme',
        'description': 'Près de la médina',
        'city': 'Fès',
        'district': 'Médina',
        'address': null,
        'price': 1500.00,
        'propertyType': 'ROOM',
        'rentalType': 'COLOCATION',
        'bedrooms': 1,
        'bathrooms': 1,
        'area': 14,
        'furnished': true,
        'availableFrom': '2999-06-01',
        'features': ['QUIET', 'FEATURE_ADDED_LATER'],
        'status': 'PUBLISHED',
        'images': [
          {'id': 'img', 'url': '/api/v1/listings/abc/images/img'},
        ],
        'favorite': true,
      });

      expect(listing.priceLabel, '1\u00A0500\u00A0DH / mois');
      expect(listing.availabilityLabel, 'Disponible à partir du 01/06/2999');
      expect(listing.features, {ListingFeature.quiet});
      expect(listing.images.single.url, contains('/images/img'));
      expect(listing.isFavorite, isTrue);
    });

    test('only the chosen criteria are sent to the server', () {
      expect(const ListingFilter().toQueryParameters(), {'sort': 'NEWEST'});

      final filter = ListingFilter(
        query: ' maârif ',
        city: 'Casablanca',
        maxPrice: 5000,
        furnishedOnly: true,
        availableOn: DateTime(2027, 2, 1),
        features: const {ListingFeature.wifi, ListingFeature.quiet},
        sort: ListingSort.priceAscending,
      ).withPropertyType(PropertyType.studio);

      expect(filter.toQueryParameters(), {
        'q': 'maârif',
        'propertyType': 'STUDIO',
        'city': 'Casablanca',
        'maxPrice': 5000,
        'furnished': true,
        'availableOn': '2027-02-01',
        'features': 'WIFI,QUIET',
        'sort': 'PRICE_ASC',
      });
      expect(filter.activeSheetFilters, 6);
    });
  });

  testWidgets('A visitor browses and filters the published listings',
      (WidgetTester tester) async {
    final repository = FakeListingRepository([
      testListing(),
      testListing(id: 'draft', title: 'Secret', status: ListingStatus.draft),
    ]);
    await _openExplore(tester, repository);

    expect(find.text('1 annonce'), findsOneWidget);
    expect(find.text('Secret'), findsNothing);

    await tester.tap(find.text('Studio'));
    await tester.pumpAndSettle();
    expect(repository.searches.last.propertyType, PropertyType.studio);
    expect(find.text('Aucune annonce ne correspond'), findsOneWidget);

    await _tapVisible(tester, find.text('Effacer les filtres'));
    expect(find.text('1 annonce'), findsOneWidget);
  });

  testWidgets('The filter sheet applies its criteria',
      (WidgetTester tester) async {
    final repository = FakeListingRepository([testListing()]);
    await _openExplore(tester, repository);

    await tester.tap(find.byTooltip('Filtres'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Budget min (DH)'),
      '6000',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Budget max (DH)'),
      '5000',
    );
    await _tapVisible(tester, find.text('Afficher les annonces'));
    expect(find.text('Inférieur au minimum'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Budget min (DH)'),
      '3000',
    );
    await _tapVisible(tester, find.text('Afficher les annonces'));

    expect(repository.searches.last.minPrice, 3000);
    expect(repository.searches.last.maxPrice, 5000);
    expect(find.text('Filtres'), findsNothing);
  });

  testWidgets('A visitor is invited to sign in to save a favorite',
      (WidgetTester tester) async {
    final repository = FakeListingRepository([testListing()]);
    await _openExplore(tester, repository);

    await _tapVisible(tester, find.byTooltip('Ajouter aux favoris'));

    expect(
      find.text('Connectez-vous pour enregistrer des favoris.'),
      findsOneWidget,
    );
    expect(repository.listings.single.isFavorite, isFalse);

    GoRouter.of(tester.element(find.byType(Scaffold).last))
        .go(AppRoutes.favorites);
    await tester.pumpAndSettle();
    expect(find.text('Vos favoris sont vides'), findsOneWidget);
  });

  testWidgets('A member saves a favorite and finds it in the favorites',
      (WidgetTester tester) async {
    final repository = FakeListingRepository([testListing()]);
    await _openExplore(tester, repository, profile: testProfile());

    await _tapVisible(tester, find.byTooltip('Ajouter aux favoris'));
    expect(repository.listings.single.isFavorite, isTrue);
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

    await openTab(tester, AppRoutes.profile);
    await _tapVisible(tester, find.text('Mes favoris'));
    await _tapVisible(tester, find.byTooltip('Retirer des favoris'));
    expect(find.text('Vos favoris sont vides'), findsOneWidget);
    expect(repository.listings.single.isFavorite, isFalse);
  });

  testWidgets('A connection problem can be retried',
      (WidgetTester tester) async {
    final repository = FakeListingRepository([testListing()])..isOffline = true;
    await _openExplore(tester, repository);
    expect(find.textContaining('Impossible de se connecter'), findsOneWidget);

    repository.isOffline = false;
    await _tapVisible(tester, find.text('Réessayer'));
    expect(find.text('1 annonce'), findsOneWidget);
  });

  testWidgets('An owner archives a published listing',
      (WidgetTester tester) async {
    final profile = testProfile(roles: ['USER', 'OWNER']);
    final repository =
        FakeListingRepository([testListing(ownerId: profile.id)]);
    await _openExplore(tester, repository, profile: profile);

    await openTab(tester, AppRoutes.profile);
    await _tapVisible(tester, find.text('Mes annonces'));
    expect(find.text('Publiée'), findsOneWidget);

    await _tapVisible(tester, find.text('Archiver'));
    await tester.tap(find.widgetWithText(FilledButton, 'Archiver'));
    await tester.pumpAndSettle();

    expect(repository.listings.single.status, ListingStatus.archived);
    expect(find.text('Archivée'), findsOneWidget);
  });

  testWidgets('An owner sees why a listing is hidden and cannot publish it',
      (WidgetTester tester) async {
    final profile = testProfile(roles: ['USER', 'OWNER']);
    final repository = FakeListingRepository([
      testListing(
        ownerId: profile.id,
        status: ListingStatus.archived,
        isHidden: true,
        hiddenReason: 'Photos trompeuses',
      ),
    ]);
    await _openExplore(tester, repository, profile: profile);
    await openTab(tester, AppRoutes.profile);
    await _tapVisible(tester, find.text('Mes annonces'));

    expect(find.text('Masquée'), findsOneWidget);
    expect(find.textContaining('Photos trompeuses'), findsOneWidget);
    expect(find.text('Publier'), findsNothing);
  });

  testWidgets('A member reports a listing', (WidgetTester tester) async {
    final moderation = FakeModerationRepository();
    await _openExplore(
      tester,
      FakeListingRepository([testListing()]),
      profile: testProfile(),
      moderation: moderation,
    );
    await _tapVisible(tester, find.text('Appartement à Maârif'));
    await _tapVisible(tester, find.byTooltip('Signaler l’annonce'));
    await _tapVisible(tester, find.text('Arnaque ou fraude'));
    await _tapVisible(tester, find.text('Envoyer'));

    expect(moderation.sentReports, ['LISTING:listing-1:FRAUD:']);
    expect(find.text('Merci, votre signalement sera examiné.'), findsOneWidget);
  });

  testWidgets('An owner writes a listing, adds a photo and publishes it',
      (WidgetTester tester) async {
    final repository = FakeListingRepository();
    final explore = ExploreController(repository: repository);
    addTearDown(explore.dispose);
    final askedPlaces = <String>[];
    ChosenPlace? chosenPlace;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ListingFormScreen(
            repository: repository,
            exploreController: explore,
            pickPlace: (_, {current, required city, required district}) async {
              askedPlaces.add('$city/$district');
              return chosenPlace;
            },
            pickPhotos: () async =>
                [PickedPhoto(name: 'salon.png', bytes: transparentPng)],
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    // An empty form is refused and nothing is sent.
    await _tapVisible(tester, find.text('Enregistrer le brouillon'));
    expect(find.text('Champ obligatoire'), findsWidgets);
    expect(repository.listings, isEmpty);

    Future<void> fill(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await fill('Titre', 'Studio lumineux');
    await fill('Description', 'Au centre, proche de la gare.');
    await fill('Ville', 'Rabat');
    await fill('Quartier', 'Agdal');
    await fill('Loyer en DH par mois', '3 200,50');
    await fill('Surface m²', '35');
    await tester.pumpAndSettle();

    // The place on the map is required, and going back without choosing changes nothing.
    await _tapVisible(tester, find.text('Enregistrer le brouillon'));
    expect(find.text('Choisissez l’emplacement sur la carte'), findsOneWidget);
    await _tapVisible(tester, find.text('Choisir sur la carte'));
    expect(askedPlaces, ['Rabat/Agdal']);
    await _tapVisible(tester, find.text('Ajouter'));
    expect(repository.listings, isEmpty);

    chosenPlace = const ChosenPlace(LatLng(33.99891, -6.85364));
    await _tapVisible(tester, find.text('Choisir sur la carte'));
    expect(find.text('Choisissez l’emplacement sur la carte'), findsNothing);
    expect(find.text('Lieu choisi sur la carte'), findsOneWidget);

    // Adding a photo first saves the draft.
    await _tapVisible(tester, find.text('Ajouter'));
    expect(repository.lastDraft!.price, 3200.5);
    // Only to about 100 m.
    expect(repository.lastDraft!.toJson()['latitude'], 33.999);
    expect(repository.lastDraft!.toJson()['longitude'], -6.854);
    expect(repository.listings.single.images, hasLength(1));
    expect(repository.listings.single.status, ListingStatus.draft);

    await _tapVisible(tester, find.text('Publier l’annonce'));
    expect(repository.listings.single.status, ListingStatus.published);
  });

  testWidgets('An older listing asks for its place, a recent one shows it',
      (WidgetTester tester) async {
    final profile = testProfile(roles: ['USER', 'OWNER']);
    final repository = FakeListingRepository([
      testListing(id: 'old', ownerId: profile.id),
      testListing(
        id: 'recent',
        ownerId: profile.id,
        position: const LatLng(33.584, -7.637),
      ),
    ]);
    await _openExplore(tester, repository, profile: profile);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).last));

    unawaited(router.push('/my-listings/old/edit'));
    await tester.pumpAndSettle();
    expect(find.text('Choisir sur la carte'), findsOneWidget);
    await _tapVisible(tester, find.text('Enregistrer les modifications'));
    expect(repository.lastDraft, isNull);
    expect(find.text('Choisissez l’emplacement sur la carte'), findsOneWidget);

    // The real map opens at the district of the listing.
    await _tapVisible(tester, find.text('Choisir sur la carte'));
    expect(find.text('Emplacement du logement'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap).last));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await _tapVisible(tester, find.text('Choisir ce lieu'));
    expect(find.text('Secteur : Maârif, Casablanca'), findsOneWidget);
    await _tapVisible(tester, find.text('Enregistrer les modifications'));
    expect(repository.lastDraft!.position.latitude, closeTo(33.5836, 0.001));
    router.pop();
    await tester.pumpAndSettle();

    unawaited(router.push('/my-listings/recent/edit'));
    await tester.pumpAndSettle();
    expect(find.text('Lieu choisi sur la carte'), findsOneWidget);
  });
}

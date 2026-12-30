import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/ai/data/ai_repository.dart';
import 'package:darbikhir_front/features/ai/models/ai_search.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/listings/models/listing.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';

import 'fakes.dart';
import 'scripted_api.dart';

const _listingJson = {
  'id': 'listing-1',
  'ownerId': 'owner-1',
  'ownerName': 'Salma',
  'title': 'Appartement à Maârif',
  'description': 'Proche du tramway et des commerces.',
  'city': 'Casablanca',
  'district': 'Maârif',
  'price': 4500,
  'propertyType': 'APARTMENT',
  'rentalType': 'LONG_TERM',
  'bedrooms': 2,
  'bathrooms': 1,
  'area': 80,
  'furnished': true,
  'features': ['WIFI'],
  'status': 'PUBLISHED',
  'images': <Object>[],
  'favorite': false,
};

Future<void> _openExplore(
  WidgetTester tester, {
  UserProfile? profile,
  FakeAiRepository? ai,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    DarBikhirApp(
      authController:
          AuthController(repository: FakeAuthRepository(profile: profile)),
      listingRepository: FakeListingRepository([testListing()]),
      communityRepository: FakeCommunityRepository(),
      moderationRepository: FakeModerationRepository(),
      dealRepository: FakeDealRepository(),
      notificationRepository: FakeNotificationRepository(),
      proRepository: FakeProRepository(),
      aiRepository: ai ?? FakeAiRepository(),
      assistantRepository: FakeAssistantRepository(),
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

void main() {
  group('AiCriteria & AiRepository', () {
    test('parses criteria response and ignores unknown features safely', () {
      final result = AiSearchResult.fromJson({
        'criteria': {
          'q': 'maarif',
          'city': 'Casablanca',
          'maxPrice': 5000,
          'propertyType': 'APARTMENT',
          'rentalType': 'LONG_TERM',
          'minBedrooms': 2,
          'furnished': false,
          'features': ['WIFI', 'UNKNOWN_FUTURE_FEATURE'],
          'sort': 'PRICE_ASC',
        },
        'engine': 'LLM',
        'fallbackUsed': false,
        'ignoredWords': ['piscine'],
        'results': {
          'content': [_listingJson],
          'page': 0,
          'size': 20,
          'totalElements': 1,
          'totalPages': 1,
          'last': true,
        },
      });

      expect(result.engine, AiEngine.llm);
      expect(result.ignoredWords, ['piscine']);
      expect(result.fallbackUsed, isFalse);
      expect(result.criteria.city, 'Casablanca');
      expect(result.criteria.q, 'maarif');
      expect(result.criteria.maxPrice, 5000);
      expect(result.criteria.furnished, isFalse);
      expect(result.criteria.features, [ListingFeature.wifi]);
      expect(result.criteria.sort, ListingSort.priceAscending);
      expect(result.criteria.toQueryParameters(), {
        'q': 'maarif',
        'city': 'Casablanca',
        'maxPrice': 5000,
        'propertyType': 'APARTMENT',
        'rentalType': 'LONG_TERM',
        'minBedrooms': 2,
        'furnished': false,
        'features': 'WIFI',
        'sort': 'PRICE_ASC',
      });
      expect(result.results.listings.single.title, 'Appartement à Maârif');
    });

    test('repository calls POST /api/v1/ai/search and J2 GET /api/v1/listings',
        () async {
      final adapter = ScriptedAdapter([200], {
        'criteria': {'city': 'Rabat', 'sort': 'NEWEST', 'features': <String>[]},
        'engine': 'RULE_BASED',
        'fallbackUsed': true,
        'results': {
          'content': [_listingJson],
          'page': 0,
          'size': 20,
          'totalElements': 1,
          'totalPages': 1,
          'last': true,
        },
      });
      final repo = AiRepository(apiClient: apiClientWith(adapter));

      final aiResult = await repo.search('Studio Rabat');
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.uri.path, '/api/v1/ai/search');
      expect(aiResult.fallbackUsed, isTrue);

      final followUp = ScriptedAdapter([200], {
        'content': <Object>[],
        'page': 1,
        'size': 20,
        'totalElements': 0,
        'totalPages': 0,
        'last': true,
      });
      final followRepo = AiRepository(apiClient: apiClientWith(followUp));
      await followRepo.searchWithCriteria(
        const AiCriteria(city: 'Rabat', maxPrice: 4000),
        page: 1,
      );
      expect(followUp.requests.single.method, 'GET');
      expect(followUp.requests.single.uri.path, '/api/v1/listings');
      expect(followUp.requests.single.uri.queryParameters, {
        'city': 'Rabat',
        'maxPrice': '4000',
        'sort': 'NEWEST',
        'page': '1',
      });
    });
  });

  group('AiSearchScreen', () {
    testWidgets('visitor tapping Recherche DarAI is invited to sign in',
        (tester) async {
      await _openExplore(tester);

      await tester.tap(find.text('Recherche DarAI'));
      await tester.pumpAndSettle();

      expect(
        find.text('Connectez-vous pour utiliser la recherche DarAI.'),
        findsOneWidget,
      );
      expect(find.text('Se connecter'), findsOneWidget);
    });

    testWidgets(
        'member submits natural-language search, inspects chips and removes one',
        (tester) async {
      final ai = FakeAiRepository(
        listings: [
          testListing(id: 'l-1', title: 'Appartement à Maârif'),
          testListing(id: 'l-2', title: 'Studio à Rabat'),
        ],
      );
      await _openExplore(tester, profile: testProfile(), ai: ai);

      await tester.tap(find.text('Recherche DarAI'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Appartement meublé à Casablanca moins de 5000 DH avec wifi',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rechercher avec DarAI'));
      await tester.pumpAndSettle();

      expect(ai.queries, [
        'Appartement meublé à Casablanca moins de 5000 DH avec wifi',
      ]);
      await tester.scrollUntilVisible(
        find.text('Critères compris automatiquement'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Critères compris automatiquement'), findsOneWidget);
      expect(find.text('Ville : Casablanca'), findsOneWidget);
      expect(find.text('Meublé'), findsOneWidget);
      expect(find.text('Wi-Fi'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Appartement à Maârif'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Appartement à Maârif'), findsOneWidget);

      final cityChip = find.widgetWithText(InputChip, 'Ville : Casablanca');
      await tester.scrollUntilVisible(
        cityChip,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final deleteButton = find.descendant(
        of: cityChip,
        matching: find.byIcon(Icons.close_rounded),
      );
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      expect(ai.lastCriteriaSearch, isNotNull);
      expect(ai.lastCriteriaSearch!.city, isNull);
      expect(find.text('Ville : Casablanca'), findsNothing);
    });

    testWidgets('shows fallback note and validates short query',
        (tester) async {
      final ai = FakeAiRepository(
        engine: AiEngine.ruleBased,
        fallbackUsed: true,
      );
      await _openExplore(tester, profile: testProfile(), ai: ai);

      await tester.tap(find.text('Recherche DarAI'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rechercher avec DarAI'));
      await tester.pumpAndSettle();
      expect(
        find.text('Décrivez votre recherche en quelques mots.'),
        findsOneWidget,
      );
      expect(ai.queries, isEmpty);

      await tester.enterText(find.byType(TextField), 'Studio Rabat');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rechercher avec DarAI'));
      await tester.pumpAndSettle();

      expect(
        find.text('Critères compris par règles (modèle indisponible)'),
        findsOneWidget,
      );

      ai.error = AppException(
        type: AppErrorType.unknown,
        message: 'Trop de requêtes',
      );
      await tester.enterText(find.byType(TextField), 'Autre recherche');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rechercher avec DarAI'));
      await tester.pumpAndSettle();

      expect(find.text('Trop de requêtes'), findsOneWidget);
    });

    testWidgets('ignored words are shown until the member changes a criterion',
        (tester) async {
      final ai = FakeAiRepository(ignoredWords: ['salon', 'piscine']);
      await _openExplore(tester, profile: testProfile(), ai: ai);
      await tester.tap(find.text('Recherche DarAI'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Appartement avec salon');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rechercher avec DarAI'));
      await tester.pumpAndSettle();

      final notice = find.textContaining('salon, piscine');
      await tester.scrollUntilVisible(
        notice,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(notice, findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      expect(ai.lastCriteriaSearch, isNotNull);
      expect(notice, findsNothing);
    });

    testWidgets('Modifier sheet preserves Non meuble filter when applied',
        (tester) async {
      final ai = FakeAiRepository(
        criteria: const AiCriteria(
          city: 'Rabat',
          furnished: false,
        ),
      );
      await _openExplore(tester, profile: testProfile(), ai: ai);

      await tester.tap(find.text('Recherche DarAI'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Appartement non meublé à Rabat',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rechercher avec DarAI'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Modifier'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Non meublé'), findsOneWidget);

      await tester.tap(find.text('Modifier'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Afficher les annonces'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afficher les annonces'));
      await tester.pumpAndSettle();

      expect(ai.lastCriteriaSearch, isNotNull);
      expect(ai.lastCriteriaSearch!.furnished, isFalse);
      expect(find.text('Non meublé'), findsOneWidget);
    });
  });
}

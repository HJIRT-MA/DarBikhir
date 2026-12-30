import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/ai/models/ai_search.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/deal/models/deal.dart';
import 'package:darbikhir_front/features/explore/data/explore_repository.dart';
import 'package:darbikhir_front/features/explore/data/location_source.dart';
import 'package:darbikhir_front/features/explore/models/explore.dart';
import 'package:darbikhir_front/features/explore/models/travel_route.dart';
import 'package:darbikhir_front/features/explore/presentation/explore_map_controller.dart';
import 'package:darbikhir_front/features/explore/presentation/explore_theme.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/anchor_pin.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/explore_sheet.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/pin_preview_card.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/price_marker.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/route_panel.dart';
import 'package:darbikhir_front/features/listings/models/listing.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';
import 'package:darbikhir_front/features/notifications/models/app_notification.dart';

import 'fakes.dart';
import 'scripted_api.dart';

const _maarif = LatLng(33.5836, -7.6367);
const _rabat = LatLng(34.0209, -6.8416);

const _rabatZone = ExploreZone(
  key: 'rabat',
  name: 'Rabat',
  city: 'Rabat',
  kind: ZoneKind.city,
  center: _rabat,
  names: ['rabat', 'الرباط'],
);
const _agdalRabat = ExploreZone(
  key: 'rabat/agdal',
  name: 'Agdal',
  city: 'Rabat',
  kind: ZoneKind.district,
  center: LatLng(33.9989, -6.8536),
  names: ['agdal'],
);
const _agdalFes = ExploreZone(
  key: 'fes/agdal',
  name: 'Agdal',
  city: 'Fès',
  kind: ZoneKind.district,
  center: LatLng(34.0416, -4.9956),
  names: ['agdal'],
);
const _zones = [...casablancaZones, _rabatZone, _agdalRabat, _agdalFes];

final _school = ExploreZone.fromPlaceJson(const {
  'name': 'École Hassania',
  'kind': 'SCHOOL',
  'address': 'Hay Hassani, Casablanca',
  'lat': 33.5486,
  'lng': -7.6503,
});

final _visibleArea =
    LatLngBounds(const LatLng(33.4, -7.8), const LatLng(33.8, -7.4));

UserProfile _suspendedProfile() => UserProfile(
      id: testProfile().id,
      keycloakId: 'kc-1',
      fullName: 'Amina El Fassi',
      email: 'amina@darbikhir.ma',
      status: 'SUSPENDED',
      roles: const ['USER'],
    );

class _Controllers {
  _Controllers({
    FakeExploreRepository? repository,
    FakeLocationSource? location,
    FakeRecentPlaces? recent,
    FakeAiRepository? ai,
  })  : repository = repository ?? FakeExploreRepository(zones: _zones),
        location = location ?? FakeLocationSource(),
        recent = recent ?? FakeRecentPlaces(),
        ai = ai ?? FakeAiRepository() {
    map = ExploreMapController(
      sources: fakeExploreSources(
        repository: this.repository,
        location: this.location,
        recentPlaces: this.recent,
      ),
      aiRepository: this.ai,
    );
    addTearDown(map.dispose);
  }

  final FakeExploreRepository repository;
  final FakeLocationSource location;
  final FakeRecentPlaces recent;
  final FakeAiRepository ai;
  late final ExploreMapController map;
}

class _App {
  _App({
    FakeExploreRepository? explore,
    FakeDealRepository? deals,
    FakeListingRepository? listings,
    FakeAiRepository? ai,
    FakeNotificationRepository? notifications,
    FakeLocationSource? location,
    FakeRouteSource? routes,
    FakePlaceRepository? places,
  })  : explore = explore ??
            FakeExploreRepository(primary: [testPin()], zones: _zones),
        deals = deals ?? FakeDealRepository(isStarted: false),
        listings = listings ?? FakeListingRepository([testListing()]),
        ai = ai ?? FakeAiRepository(),
        notifications = notifications ?? FakeNotificationRepository(),
        location = location ?? FakeLocationSource(),
        routes = routes ?? FakeRouteSource(),
        places = places ?? FakePlaceRepository();

  final FakeRouteSource routes;
  final FakePlaceRepository places;
  final FakeExploreRepository explore;
  final FakeDealRepository deals;
  final FakeListingRepository listings;
  final FakeAiRepository ai;
  final FakeNotificationRepository notifications;
  final FakeLocationSource location;
  final recent = FakeRecentPlaces();
  late final AuthController auth;

  /// Opens the map; without a profile, as a visitor.
  Future<void> open(
    WidgetTester tester, {
    UserProfile? profile,
    Size size = const Size(360, 740),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    auth = AuthController(repository: FakeAuthRepository(profile: profile));
    await tester.pumpWidget(
      DarBikhirApp(
        authController: auth,
        listingRepository: listings,
        communityRepository: FakeCommunityRepository(),
        moderationRepository: FakeModerationRepository(),
        dealRepository: deals,
        notificationRepository: notifications,
        proRepository: FakeProRepository(),
        aiRepository: ai,
        assistantRepository: FakeAssistantRepository(),
        exploreSources: fakeExploreSources(
          repository: explore,
          location: location,
          recentPlaces: recent,
          routes: routes,
          places: places,
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (profile == null) {
      await _tap(tester, find.text('Continuer en tant que visiteur'));
    }
  }
}

Finder _routeButton(Finder place) =>
    find.descendant(of: place, matching: find.text('Itinéraire'));

List<Polyline> _routeLines(WidgetTester tester) => tester
    .widget<PolylineLayer>(find.byWidgetPredicate((w) => w is PolylineLayer))
    .polylines;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  if (finder.evaluate().isEmpty) {
    // Further in the sheet, which only builds what is close to the screen.
    final sheet = find.byType(Scrollable).first;
    final position = tester.state<ScrollableState>(sheet).position;
    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 100, scrollable: sheet);
    }
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _pill([String id = 'listing-1']) => find.byWidgetPredicate(
      (widget) => widget is PricePill && widget.pin.id == id,
    );

String _location(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).last))
        .state
        .uri
        .toString();

double _contrast(Color a, Color b) {
  final lighter = math.max(a.computeLuminance(), b.computeLuminance());
  final darker = math.min(a.computeLuminance(), b.computeLuminance());
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('models', () {
    test('an answer of the server is read', () {
      final result = ExploreResult.fromJson({
        'primaryOffers': [
          {
            'id': 'a',
            'title': 'Studio',
            'lat': 33.58,
            'lng': -7,
            'isDistrictKnown': false,
            'city': 'Casablanca',
            'district': 'Maârif',
            'price': 350,
            'currency': 'MAD',
            'rentalPeriod': 'NIGHT',
            'propertyType': 'STUDIO',
            'rentalType': 'SHORT_TERM',
            'bedrooms': 0,
            'area': 30,
            'furnished': true,
            'thumbnailUrl': '/photo',
            'distanceMeters': 1234,
            'isVerifiedSemsar': true,
            'semsarPublicId': 'semsar-1',
            'isPrimaryMatch': true,
            'isMine': false,
            'isFavorited': null,
          },
        ],
        'nearbyOffers': <Object>[],
        'totalInZone': 7,
        'suggestedZoneName': 'Maârif',
      });
      final pin = result.primary.single;
      expect(pin.position, const LatLng(33.58, -7));
      expect(pin.pillLabel, '350\u00A0DH\u00A0/\u00A0nuit');
      expect(pin.specs, 'Studio · 30 m² · Meublé');
      expect(pin.semsarId, 'semsar-1');
      expect(pin.isFavorite, isFalse);
      expect(pin.isDistrictKnown, isFalse);
      expect(result.hasMore, isTrue);
    });

    test('the public page is only linked for a verified semsar', () {
      expect(testPin().isVerifiedSemsar, isFalse);
      expect(testPin(semsarId: 'x').isVerifiedSemsar, isTrue);
    });

    test('distances are short and rounded', () {
      expect(formatDistance(448), '450\u00A0m');
      expect(formatDistance(3000), '3\u00A0km');
      expect(formatDistance(3240), '3,2\u00A0km');
      expect(formatDistance(3990), '4\u00A0km');
      expect(formatDistance(23400), '23\u00A0km');
    });

    test('a place is found by its start, without accents', () {
      const directory = ZoneDirectory(_zones);
      expect(directory.matching('MAÂ').single.name, 'Maârif');
      expect(directory.matching('center').single.name, 'Twin Center');
      expect(directory.matching('  '), isEmpty);
      expect(directory.matching('paris'), isEmpty);
    });

    test('a district is separated from the other words of a sentence', () {
      const directory = ZoneDirectory(_zones);
      final inCasablanca =
          directory.extract('terrasse lissassfa', around: casablancaCenter);
      expect(inCasablanca.zone?.name, 'Lissasfa');
      expect(inCasablanca.rest, 'terrasse');

      // The same name in two cities: the city of the sentence, else the closest.
      expect(
        directory.extract('agdal', city: 'Fès', around: _rabat).zone,
        _agdalFes,
      );
      expect(directory.extract('agdal', around: _rabat).zone, _agdalRabat);
      expect(
        directory.extract('', city: 'Rabat', around: casablancaCenter).zone,
        _rabatZone,
      );
      // Part of a word is not a place.
      expect(
        directory.extract('anfaoui', around: casablancaCenter).zone,
        isNull,
      );
    });

    test('each active criterion can be removed alone', () {
      const filter = ListingFilter(
        maxPrice: 4000,
        propertyType: PropertyType.studio,
        furnished: false,
        features: {ListingFeature.wifi},
      );
      final criteria = activeCriteria(filter);
      expect(criteria.map((criterion) => criterion.label), [
        'Studio',
        'Max 4\u00A0000\u00A0DH',
        'Non meublé',
        'Wi-Fi',
      ]);
      expect(criteria[1].without.maxPrice, isNull);
      expect(criteria[1].without.propertyType, PropertyType.studio);
      expect(criteria[3].without.features, isEmpty);
      expect(criteria[3].without.maxPrice, 4000);
    });

    test('every text of the map screen is readable', () {
      for (final (text, background) in const [
        (ExploreColors.text, ExploreColors.background),
        (ExploreColors.text, ExploreColors.surface),
        (ExploreColors.text, ExploreColors.surfaceHigh),
        (ExploreColors.mutedText, ExploreColors.background),
        (ExploreColors.mutedText, ExploreColors.surface),
        (ExploreColors.mutedText, ExploreColors.surfaceHigh),
        (ExploreColors.accent, ExploreColors.surface),
        (ExploreColors.ink, ExploreColors.accent),
        (ExploreColors.ink, ExploreColors.alert),
        (ExploreColors.alert, ExploreColors.surface),
        (Colors.white, ExploreColors.accentStrong),
        (Colors.white, ExploreColors.place),
        (Colors.white, ExploreColors.ink),
      ]) {
        expect(_contrast(text, background), greaterThanOrEqualTo(4.5));
      }
      expect(ExploreColors.accent, Colors.teal.shade200);
      expect(ExploreColors.accentStrong, Colors.teal.shade800);
    });
  });

  group('repository', () {
    const answer = {
      'primaryOffers': <Object>[],
      'nearbyOffers': <Object>[],
      'totalInZone': 0,
    };

    test('asks for a circle, or for the visible area', () async {
      final adapter = ScriptedAdapter([200, 200], answer);
      final repository = ExploreRepository(apiClient: apiClientWith(adapter));
      await repository.explore(
        anchor: const LatLng(33.583612, -7.636749),
        radiusKm: 3,
        filter: const ListingFilter(maxPrice: 4000),
      );
      await repository.explore(
        anchor: _maarif,
        radiusKm: 3,
        visibleArea: _visibleArea,
        filter: const ListingFilter(),
        page: 1,
      );
      expect(adapter.requests.first.uri.path, '/api/v1/listings/explore');
      expect(adapter.requests.first.uri.queryParameters, {
        'lat': '33.5836',
        'lng': '-7.6367',
        'radiusKm': '3.0',
        'maxPrice': '4000',
        'page': '0',
      });
      expect(adapter.requests.last.uri.queryParameters, {
        'minLat': '33.4',
        'maxLat': '33.8',
        'minLng': '-7.8',
        'maxLng': '-7.4',
        'anchorLat': '33.5836',
        'anchorLng': '-7.6367',
        'page': '1',
      });
    });

    test('a cancelled request never reaches the screen as an answer', () async {
      final repository = ExploreRepository(
        apiClient: apiClientWith(ScriptedAdapter([200], answer)),
      );
      await expectLater(
        repository.explore(
          anchor: _maarif,
          radiusKm: 3,
          filter: const ListingFilter(),
          cancelToken: CancelToken()..cancel(),
        ),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('controller', () {
    test('starts in Casablanca when the position is refused', () async {
      final app = _Controllers();
      await app.map.start();
      expect(app.map.locationProblem, LocationProblem.denied);
      expect(app.map.anchor.value, casablancaCenter);
      expect(app.repository.requests.single.radiusKm, 3);
      expect(app.map.isLoaded, isTrue);
    });

    test('moves to the member, without sending the exact position', () async {
      final app = _Controllers(
        location: FakeLocationSource(const LatLng(33.583612, -7.636749)),
      );
      await app.map.start();
      expect(app.map.userPosition, const LatLng(33.583612, -7.636749));
      expect(app.repository.requests.last.anchor, const LatLng(33.584, -7.637));
    });

    test('stays in Casablanca for a member who is abroad', () async {
      final app =
          _Controllers(location: FakeLocationSource(const LatLng(48.85, 2.35)));
      await app.map.start();
      expect(app.map.anchor.value, casablancaCenter);
      expect(app.map.notice, contains('Casablanca'));

      await app.map.recenter();
      expect(app.map.anchor.value, const LatLng(48.85, 2.35));
      expect(app.map.notice, isNull);
    });

    test('a late position does not take the member away from their choice',
        () async {
      final position = Completer<LatLng>();
      final repository = FakeExploreRepository(zones: _zones);
      final map = ExploreMapController(
        sources: fakeExploreSources(
          repository: repository,
          location: _SlowLocation(position.future),
        ),
        aiRepository: FakeAiRepository(),
      );
      addTearDown(map.dispose);
      final started = map.start();
      await map.chooseZone(casablancaZones.first);
      position.complete(_rabat);
      await started;
      expect(map.anchor.value, _maarif);
      expect(map.userPosition, _rabat);
    });

    test('moving the map searches only when it is asked', () async {
      final app = _Controllers();
      await app.map.start();
      app.repository.requests.clear();
      expect(app.map.canSearchShownArea, isFalse);
      await app.map.searchShownArea();

      app.map
        ..onMapMoved(LatLngBounds(_rabat, const LatLng(34.1, -6.7)))
        ..onMapMoved(_visibleArea);
      expect(app.map.canSearchShownArea, isTrue);
      expect(app.map.anchor.value, casablancaCenter);
      expect(app.repository.requests, isEmpty);

      await app.map.searchShownArea();
      expect(app.repository.requests.single.visibleArea, _visibleArea);
      expect(app.repository.requests.single.anchor, _visibleArea.center);
      expect(app.map.zoneName, 'Zone affichée');
      expect(app.map.isAnchorShown, isFalse);
      expect(app.map.canSearchShownArea, isFalse);
      expect(app.map.lastTarget.center, _visibleArea.center);
    });

    test('a chosen place keeps its pin while its surroundings are searched',
        () async {
      final app = _Controllers();
      await app.map.chooseZone(_school);
      app.map.onMapMoved(_visibleArea);
      await app.map.searchShownArea();
      expect(app.map.anchor.value, _school.center);
      expect(app.map.chosenZone, _school);
      expect(app.map.isAnchorShown, isTrue);
      expect(app.map.canShowRouteToZone, isTrue);

      app.map.onMapMoved(LatLngBounds(_rabat, const LatLng(34.1, -6.7)));
      await app.map.searchShownArea();
      expect(app.map.chosenZone, isNull);
      expect(app.map.canShowRouteToZone, isFalse);
    });

    test('the radius changes around the same place', () async {
      final app = _Controllers();
      await app.map.chooseZone(_school);
      await app.map.changeRadius(app.map.smallerRadiusKm!);
      expect(app.repository.requests.last.radiusKm, 2);
      expect(app.repository.requests.last.anchor, _school.center);
      expect(app.map.chosenZone, _school);
      await app.map.changeRadius(50);
      expect(app.map.largerRadiusKm, isNull);
      await app.map.changeRadius(0.5);
      expect(app.map.smallerRadiusKm, isNull);
    });

    test('a long press puts the pin anywhere, to about 100 m', () async {
      final app = _Controllers();
      await app.map.choosePoint(const LatLng(33.583612, -7.636749));
      expect(app.repository.requests.last.anchor, const LatLng(33.584, -7.637));
      expect(app.map.canShowRouteToZone, isTrue);
      await app.map.changeRadius(5);
      expect(app.map.canShowRouteToZone, isTrue);
    });

    test('a found place is kept in the recent places', () async {
      final app = _Controllers();
      await app.map.start();
      await app.map.chooseZone(_school);
      final again = _Controllers(recent: FakeRecentPlaces(app.recent.keys));
      await again.map.start();
      final zone = again.map.recentZones.single;
      expect(zone.name, _school.name);
      expect(zone.type, PlaceType.school);
      expect(zone.center, _school.center);
      expect(ExploreZone.fromKey('{broken'), isNull);
      expect(ExploreZone.fromKey('rabat'), isNull);
    });

    test('an older answer is cancelled and ignored', () async {
      final app = _Controllers();
      final answers = <Completer<ExploreResult>>[];
      app.repository.answer = (_) {
        answers.add(Completer());
        return answers.last.future;
      };
      final first = app.map.refresh();
      final second = app.map.refresh();
      expect(app.repository.requests.first.cancelToken!.isCancelled, isTrue);
      answers[1].complete(ExploreResult(primary: [testPin(id: 'new')]));
      answers[0].complete(ExploreResult(primary: [testPin(id: 'old')]));
      await Future.wait([first, second]);
      expect(app.map.result.primary.single.id, 'new');
    });

    test('a failure keeps the pins already shown', () async {
      final app = _Controllers(
        repository: FakeExploreRepository(primary: [testPin()]),
      );
      await app.map.refresh();
      app.repository.error = AppException.network();
      await app.map.refresh();
      expect(app.map.result.primary, hasLength(1));
      expect(app.map.errorMessage, AppException.network().message);

      app.repository.error = null;
      await app.map.refresh();
      expect(app.map.errorMessage, isNull);
    });

    test('the next page is added without repeating an offer', () async {
      final app = _Controllers();
      app.repository.answer = (request) async => ExploreResult(
            primary: request.page == 0
                ? [testPin(id: 'a'), testPin(id: 'b')]
                : [testPin(id: 'b'), testPin(id: 'c')],
            totalInZone: 3,
          );
      await app.map.refresh();
      await app.map.loadMore();
      expect(app.map.result.primary.map((pin) => pin.id), ['a', 'b', 'c']);
      expect(app.map.result.hasMore, isFalse);
      await app.map.loadMore();
      expect(app.repository.requests, hasLength(2));
    });

    test('a whole city uses a wider circle, and widening doubles it', () async {
      final app = _Controllers();
      await app.map.chooseZone(_rabatZone);
      expect(app.repository.requests.last.radiusKm, 10);
      await app.map.chooseZone(_agdalRabat);
      expect(app.repository.requests.last.radiusKm, 3);
      await app.map.widenZone();
      expect(app.repository.requests.last.radiusKm, 6);
      expect(app.repository.requests.last.anchor, _agdalRabat.center);
    });

    test('the last places are kept once each, without the position', () async {
      final app = _Controllers(location: FakeLocationSource(_maarif));
      await app.map.start();
      expect(app.recent.keys, isEmpty);
      for (final zone in [...casablancaZones, casablancaZones[2]]) {
        await app.map.chooseZone(zone);
      }
      expect(app.recent.keys, hasLength(ExploreMapController.maxRecentPlaces));
      expect(app.recent.keys.first, casablancaZones[2].key);
      expect(app.recent.keys.toSet(), hasLength(app.recent.keys.length));
      expect(app.map.recentZones.first.name, 'Lissasfa');
      expect(
        app.map.suggestedZones.map((zone) => zone.key),
        isNot(contains(casablancaZones[2].key)),
      );
    });

    test('nothing of the member stays after signing out', () async {
      final app = _Controllers(
        repository: FakeExploreRepository(primary: [testPin()], zones: _zones),
        location: FakeLocationSource(_rabat),
      );
      await app.map.start();
      await app.map.chooseZone(_agdalRabat);
      await app.map.applyFilter(const ListingFilter(maxPrice: 4000));
      app.map.select(testPin());

      await app.map.onSessionChanged(wasSignedIn: true);
      expect(app.map.filter.isEmpty, isTrue);
      expect(app.map.selected, isNull);
      expect(app.map.userPosition, isNull);
      expect(app.map.anchor.value, casablancaCenter);
      expect(app.map.result.primary, isEmpty);
      expect(app.map.recentZones, isEmpty);
      expect(app.recent.keys, isEmpty);
    });

    test('DarAI moves the map instead of searching the name of the district',
        () async {
      final app = _Controllers(
        ai: FakeAiRepository(
          criteria: const AiCriteria(
            q: 'lissassfa',
            maxPrice: 3500,
            propertyType: PropertyType.apartment,
          ),
        ),
      );
      await app.map.start();
      expect(
        await app.map.askDarAi(' chi appartement f Lissassfa b 3500 dh '),
        isNull,
      );
      expect(app.ai.queries, ['chi appartement f Lissassfa b 3500 dh']);
      final request = app.repository.requests.last;
      expect(request.anchor, casablancaZones[2].center);
      expect(request.filter.toQueryParameters()..remove('sort'), {
        'propertyType': 'APARTMENT',
        'maxPrice': 3500,
      });
      expect(app.map.zoneName, 'Lissasfa');
    });

    test('DarAI: a district without offers is an ignored word, still found',
        () async {
      final app = _Controllers(
        ai: FakeAiRepository(
          criteria: const AiCriteria(city: 'Rabat'),
          ignoredWords: ['agdal', 'piscine'],
        ),
      );
      await app.map.start();
      await app.map.askDarAi('agdal rabat piscine');
      expect(app.map.anchor.value, _agdalRabat.center);
      expect(app.map.ignoredWords, ['piscine']);
      expect(app.map.filter.city, isEmpty);
    });

    test('DarAI: an unknown place is said, and the map does not move', () async {
      final app = _Controllers(
        ai: FakeAiRepository(criteria: const AiCriteria(q: 'bayt al maarifa')),
      );
      await app.map.start();
      await app.map.askDarAi('bayt al maarifa');
      expect(app.map.anchor.value, casablancaCenter);
      expect(app.map.notice, contains('« bayt al maarifa »'));
      expect(app.map.ignoredWords, isEmpty);
      expect(app.map.filter.isEmpty, isTrue);

      await app.map.chooseZone(_rabatZone);
      expect(app.map.notice, isNull);
    });

    test('DarAI: a city out of the map stays a criterion', () async {
      final app = _Controllers(
        ai: FakeAiRepository(criteria: const AiCriteria(city: 'Tiznit')),
      );
      await app.map.start();
      await app.map.askDarAi('maison à Tiznit', maxPrice: 6000);
      expect(app.map.filter.city, 'Tiznit');
      expect(app.map.filter.maxPrice, 6000);
    });

    test('DarAI: the price of the sentence is stronger than the form',
        () async {
      final app = _Controllers(
        ai: FakeAiRepository(criteria: const AiCriteria(maxPrice: 4000)),
      );
      await app.map.askDarAi('studio 4000 dh', minPrice: 5000, maxPrice: 9000);
      expect(app.map.filter.minPrice, isNull);
      expect(app.map.filter.maxPrice, 4000);
    });

    test('DarAI: a failure is explained and changes nothing', () async {
      final app = _Controllers();
      app.ai.error = AppException.network();
      expect(
        await app.map.askDarAi('studio à Maârif'),
        AppException.network().message,
      );
      expect(await app.map.askDarAi('a'), isNotNull);
      expect(app.ai.queries, hasLength(1));
      expect(app.map.filter.isEmpty, isTrue);
      expect(app.repository.requests, isEmpty);
    });
  });

  group('screen', () {
    testWidgets('a member lands on the map after signing in', (tester) async {
      final app = _App(
        location: FakeLocationSource(casablancaCenter),
        explore: FakeExploreRepository(
          primary: [testPin()],
          nearby: [
            testPin(
              id: 'near',
              title: 'Studio voisin',
              price: 3200,
              position: const LatLng(33.565, -7.58),
              isPrimary: false,
            ),
          ],
          zones: _zones,
        ),
      );
      await app.open(tester, profile: testProfile());

      expect(_location(tester), AppRoutes.explore);
      expect(find.text('Où et pour combien ?'), findsOneWidget);
      expect(find.text('Essayez DarAI'), findsOneWidget);
      expect(find.text('© Contributeurs OpenStreetMap'), findsOneWidget);
      expect(_pill(), findsOneWidget);
      expect(_pill('near'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Offres proches aux alentours'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Studio voisin'), findsOneWidget);
      expect(find.text('Position non partagée'), findsNothing);
    });

    testWidgets('a suspended member first sees the status of the account',
        (tester) async {
      await _App().open(tester, profile: _suspendedProfile());
      expect(_location(tester), AppRoutes.profile);
    });

    testWidgets('the screen has no overflow with large text or on a computer',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      expect(find.text('Voir l’offre'), findsOneWidget);
      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpAndSettle();
      expect(find.text('Voir l’offre'), findsOneWidget);
    });

    testWidgets('a price opens a preview, then the offer', (tester) async {
      final app = _App(
        explore: FakeExploreRepository(
          primary: [testPin(semsarId: 'semsar-1')],
          zones: _zones,
        ),
      );
      await app.open(tester, profile: testProfile());
      final place = tester.getCenter(_pill());
      await _tap(tester, _pill());

      // The map stays still when the price is already well visible.
      expect(tester.getCenter(_pill()), place);
      expect(find.text('Semsar vérifié : voir sa page'), findsOneWidget);
      expect(
        tester.widget<PricePill>(find.byType(PricePill)).isSelected,
        isTrue,
      );
      // The preview does not hide the price.
      expect(
        tester.getBottomLeft(_pill()).dy,
        lessThan(tester.getTopLeft(find.text('Voir l’offre')).dy),
      );

      await _tap(tester, find.text('Voir l’offre'));
      expect(_location(tester), AppRoutes.listing('listing-1'));
      await _tap(tester, find.byTooltip('Retour'));
      expect(find.text('Voir l’offre'), findsOneWidget);

      await _tap(tester, find.byTooltip('Fermer l’aperçu'));
      expect(find.text('Voir l’offre'), findsNothing);
    });

    testWidgets('the route to an offer opens from its preview',
        (tester) async {
      final app = _App(location: FakeLocationSource(const LatLng(33.57312, -7.58984)));
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      await _tap(tester, _routeButton(find.byType(PinPreviewCard)));

      expect(app.routes.requests.single.to, testPin().position);
      // The exact position of the member is not sent.
      expect(app.routes.requests.single.from, const LatLng(33.573, -7.59));
      expect(find.text('Vers ${testPin().title}'), findsOneWidget);
      expect(find.text('9\u00A0min · 6,1\u00A0km'), findsOneWidget);
      expect(_routeLines(tester), hasLength(1));
      expect(find.text('Voir l’offre'), findsNothing);

      // Both ends are visible, above the panel and under the buttons.
      final panel = tester.getTopLeft(find.byType(RoutePanel)).dy;
      final camera = MapCamera.of(tester.element(find.byType(MarkerLayer).first));
      for (final end in [const LatLng(33.573, -7.59), testPin().position]) {
        final place = camera.latLngToScreenOffset(end);
        expect(place.dx, inInclusiveRange(0, 360));
        expect(place.dy, inInclusiveRange(60, panel));
      }

      await _tap(tester, find.text('À pied'));
      expect(app.routes.requests.last.mode, TravelMode.foot);
      expect(find.text('1\u00A0h\u00A014 · 6,1\u00A0km'), findsOneWidget);

      // Closing the route goes back to the offer.
      await _tap(tester, find.byTooltip('Fermer l’itinéraire'));
      expect(_routeLines(tester), isEmpty);
      expect(find.text('Voir l’offre'), findsOneWidget);
    });

    testWidgets('the route to an offer without known district says so',
        (tester) async {
      final app = _App(
        location: FakeLocationSource(casablancaCenter),
        explore: FakeExploreRepository(
          primary: [testPin(isDistrictKnown: false)],
          zones: _zones,
        ),
      );
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      await _tap(tester, _routeButton(find.byType(PinPreviewCard)));
      expect(
        find.textContaining('mène seulement vers la ville'),
        findsOneWidget,
      );
    });

    testWidgets('a visitor sees the route to the chosen zone', (tester) async {
      final app = _App();
      await app.open(tester);
      // Nothing is chosen yet.
      expect(find.text('Itinéraire'), findsNothing);
      app.location.position = casablancaCenter;
      await _tap(tester, find.text('Où et pour combien ?'));
      await tester.enterText(find.byType(TextField).first, 'Anfa');
      await _tap(tester, find.text('Voir les offres'));
      await _tap(tester, find.text('Itinéraire'));

      expect(find.text('Vers Anfa'), findsOneWidget);
      expect(
        app.routes.requests.single.to,
        casablancaZones.firstWhere((zone) => zone.name == 'Anfa').center,
      );
      expect(_routeLines(tester), hasLength(1));

      // An offer touched on the map replaces the route.
      await _tap(tester, _pill());
      expect(find.text('Vers Anfa'), findsNothing);
      expect(find.text('Voir l’offre'), findsOneWidget);
    });

    testWidgets('a route without position or without service can be retried',
        (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      await _tap(tester, _routeButton(find.byType(PinPreviewCard)));
      expect(find.textContaining('Autorisez l’accès'), findsOneWidget);
      expect(app.routes.requests, isEmpty);

      app.location.position = casablancaCenter;
      app.routes.error = AppException.network();
      await _tap(tester, find.text('Réessayer'));
      expect(find.textContaining('Vérifiez votre connexion'), findsOneWidget);

      app.routes.error = null;
      await _tap(tester, find.text('Réessayer'));
      expect(_routeLines(tester), hasLength(1));
    });

    testWidgets('the clock of the phone is dark on the map, light on the menu',
        (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
      await _tap(tester, find.byTooltip('Menu'));
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );
    });

    testWidgets('a price is proposed from the map', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      await _tap(tester, find.text('Proposer un prix').last);
      await tester.enterText(find.byType(TextFormField).first, '4000');
      await _tap(tester, find.text('Envoyer l’offre'));
      // A first contact needs a message, already written.
      expect(find.textContaining('je vous propose'), findsOneWidget);
      await _tap(tester, find.text('Envoyer'));

      expect(app.deals.actions, ['contact:listing-1', 'offer:4000.0']);
      expect(_location(tester), AppRoutes.conversation(conversationId));
    });

    testWidgets('a refused offer is explained in the conversation',
        (tester) async {
      final app = _App(
        deals: FakeDealRepository()
          ..nextError = const AppException(
            type: AppErrorType.conflict,
            message: 'conflict',
          ),
      );
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      await _tap(tester, find.text('Proposer un prix').last);
      await tester.enterText(find.byType(TextFormField).first, '4000');
      await _tap(tester, find.text('Envoyer l’offre'));
      expect(
        find.text('Une offre est déjà en attente dans cette conversation.'),
        findsOneWidget,
      );
      expect(app.deals.entries.whereType<Offer>(), isEmpty);
    });

    testWidgets('visitors look around but must sign in to act', (tester) async {
      final app = _App();
      await app.open(tester);
      await _tap(tester, _pill());
      await _tap(tester, find.text('Proposer un prix').last);
      expect(
        find.text('Connectez-vous pour proposer un prix.'),
        findsOneWidget,
      );
      await _tap(tester, find.byTooltip('Ajouter aux favoris').first);
      expect(
        find.text('Connectez-vous pour enregistrer des favoris.'),
        findsOneWidget,
      );
      expect(app.deals.actions, isEmpty);
      expect(app.listings.listings.single.isFavorite, isFalse);
    });

    testWidgets('an owner cannot make an offer on their own listing',
        (tester) async {
      final app = _App(
        explore: FakeExploreRepository(primary: [testPin(isMine: true)]),
      );
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      expect(find.textContaining('C’est votre annonce'), findsOneWidget);
      expect(find.text('Proposer un prix'), findsNothing);
      expect(find.byTooltip('Envoyer un message'), findsNothing);
    });

    testWidgets('the heart is saved and shown everywhere', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, _pill());
      await _tap(tester, find.byTooltip('Ajouter aux favoris').first);
      expect(app.listings.listings.single.isFavorite, isTrue);
      expect(find.byTooltip('Ajouter aux favoris'), findsNothing);
      expect(find.byTooltip('Retirer des favoris'), findsWidgets);
    });

    testWidgets('a category filters the map in place', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, find.text('Colocation'));
      expect(
        app.explore.requests.last.filter.rentalType,
        RentalType.colocation,
      );
      expect(_location(tester), AppRoutes.explore);
      await _tap(tester, find.byTooltip('Retirer Colocation'));
      expect(app.explore.requests.last.filter.isEmpty, isTrue);
    });

    testWidgets('a place, a budget and a radius are searched', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, find.text('Où et pour combien ?'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Budget min'),
        '6000',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Budget max'),
        '4000',
      );
      await _tap(tester, find.text('Voir les offres'));
      expect(
        find.text('Le budget minimum dépasse le budget maximum.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Budget min'),
        '',
      );
      await tester.enterText(find.byType(TextField).first, 'anfa');
      await _tap(tester, find.text('Voir les offres'));

      final request = app.explore.requests.last;
      expect(request.anchor, casablancaZones[3].center);
      expect(request.filter.maxPrice, 4000);
      expect(app.ai.queries, isEmpty);
      expect(app.recent.keys, ['casablanca/anfa']);
      expect(find.text('Max 4\u00A0000\u00A0DH'), findsOneWidget);
    });

    testWidgets('a sentence goes to DarAI, only for members', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      await _tap(tester, find.text('Lancer DarAI'));
      app.ai.error = AppException.network();
      await tester.enterText(
        find.byType(TextField).first,
        'chi appartement f Lissasfa',
      );
      await _tap(tester, find.text('Voir les offres'));
      expect(find.text(AppException.network().message), findsOneWidget);

      app.ai.error = null;
      await _tap(tester, find.text('Voir les offres'));
      expect(app.ai.queries, hasLength(2));
      expect(find.text('Voir les offres'), findsNothing);
      expect(app.explore.requests.last.filter.maxPrice, 5000);
    });

    testWidgets('a visitor is invited to sign in for DarAI', (tester) async {
      final app = _App();
      await app.open(tester);
      await _tap(tester, find.text('Lancer DarAI'));
      await _tap(tester, find.text('studio Maârif 4000 DH'));
      expect(
        find.text('Connectez-vous pour utiliser la recherche DarAI.'),
        findsOneWidget,
      );
      expect(app.ai.queries, isEmpty);
    });

    testWidgets('an empty zone is widened with one touch', (tester) async {
      final app = _App(explore: FakeExploreRepository(zones: _zones));
      await app.open(tester, profile: testProfile());
      await tester.scrollUntilVisible(
        find.text('Élargir à 6\u00A0km'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.text('Élargir à 6\u00A0km'));
      expect(app.explore.requests.last.radiusKm, 6);
    });

    testWidgets('without network, the prices stay and can be retried',
        (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      app.explore.error = AppException.network();
      await _tap(tester, find.text('Studio'));
      expect(find.text(AppException.network().message), findsOneWidget);
      expect(_pill(), findsOneWidget);
      app.explore.error = null;
      await _tap(tester, find.text('Réessayer'));
      expect(find.text(AppException.network().message), findsNothing);
    });

    testWidgets('a refused position offers a district', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      expect(find.text('Choisir un quartier'), findsOneWidget);
      app.location.position = _maarif;
      await _tap(tester, find.byTooltip('Revenir à ma position'));
      expect(app.explore.requests.last.anchor.latitude, closeTo(33.584, 1e-6));
      expect(find.text('Choisir un quartier'), findsNothing);
    });

    testWidgets('moving the map offers to search the new area', (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      final before = app.explore.requests.length;
      expect(find.text('Rechercher dans cette zone'), findsNothing);
      await tester.dragFrom(const Offset(60, 200), const Offset(0, 90));
      await tester.pumpAndSettle();
      expect(app.explore.requests, hasLength(before));
      final button = find.text('Rechercher dans cette zone');
      expect(tester.getCenter(button).dy, lessThan(70));
      await _tap(tester, button);
      expect(app.explore.requests, hasLength(before + 1));
      final request = app.explore.requests.last;
      expect(request.anchor.latitude, greaterThan(casablancaCenter.latitude));
      expect(request.visibleArea!.contains(request.anchor), isTrue);
      expect(find.text('Rechercher dans cette zone'), findsNothing);
      expect(find.byType(AnchorPin), findsNothing);
    });

    testWidgets('the wheel of a mouse zooms without moving the zone',
        (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      final before = app.explore.requests.length;
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(const Offset(180, 200)));
      for (var i = 0; i < 6; i++) {
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 200)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(app.explore.requests, hasLength(before));
      expect(find.byType(AnchorPin), findsOneWidget);
      expect(find.text('Rechercher dans cette zone'), findsOneWidget);
    });

    testWidgets('a real place is found, marked and surrounded by offers',
        (tester) async {
      final app = _App(
        places: FakePlaceRepository(PlaceSearchResult(places: [_school])),
      );
      await app.open(tester, profile: testProfile());
      await _tap(tester, find.text('Où et pour combien ?'));
      await tester.enterText(find.byType(TextField).first, 'ecole hass');
      await tester.pumpAndSettle();
      expect(app.places.requests.single.text, 'ecole hass');
      expect(find.byIcon(Icons.school_outlined), findsOneWidget);
      expect(
        find.text('Enseignement · Hay Hassani, Casablanca'),
        findsOneWidget,
      );
      await tester.tap(find.text('École Hassania'));
      await tester.pumpAndSettle();

      expect(app.explore.requests.last.anchor, _school.center);
      expect(app.ai.queries, isEmpty);
      final pin = tester.widget<AnchorPin>(find.byType(AnchorPin));
      expect(pin.title, 'École Hassania');
      expect(pin.placeIcon, Icons.school_outlined);

      await _tap(tester, find.byTooltip('Réduire le rayon'));
      expect(app.explore.requests.last.radiusKm, 2);
      expect(app.explore.requests.last.anchor, _school.center);
    });

    testWidgets('a typed name opens its place, a sentence goes to DarAI',
        (tester) async {
      final app = _App(
        places: FakePlaceRepository(PlaceSearchResult(places: [_school])),
      );
      await app.open(tester, profile: testProfile());
      await _tap(tester, find.text('Où et pour combien ?'));
      await tester.enterText(find.byType(TextField).first, 'ecole hassania');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(app.explore.requests.last.anchor, _school.center);
      expect(app.ai.queries, isEmpty);

      await _tap(tester, find.text('Où et pour combien ?'));
      await tester.enterText(find.byType(TextField).first, 'villa calme');
      await _tap(tester, find.text('Voir les offres'));
      expect(app.ai.queries, ['villa calme']);
    });

    testWidgets('a visitor searches the known districts only', (tester) async {
      final app = _App();
      await app.open(tester);
      await _tap(tester, find.text('Où et pour combien ?'));
      await tester.enterText(find.byType(TextField).first, 'anf');
      await tester.pumpAndSettle();
      expect(find.text('Anfa'), findsWidgets);
      expect(find.textContaining('Connectez-vous pour chercher'), findsOneWidget);
      expect(app.places.requests, isEmpty);
    });

    testWidgets('on a computer the offers are in a side panel', (tester) async {
      final app = _App();
      await app.open(
        tester,
        profile: testProfile(),
        size: const Size(1280, 800),
      );
      expect(find.byType(DraggableScrollableSheet), findsNothing);
      expect(tester.getTopRight(find.byType(ExploreSheet)).dx, 400);
      await _tap(tester, _pill());
      final preview = tester.getRect(find.byType(PinPreviewCard));
      expect(preview.right, lessThanOrEqualTo(400));
      expect(tester.getCenter(_pill()).dx, greaterThan(400));

      // Back to the size of a phone, the preview returns above the sheet.
      tester.view.physicalSize = const Size(360, 740);
      await tester.pumpAndSettle();
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.byType(PinPreviewCard), findsOneWidget);
    });

    testWidgets('a mouse opens the sheet, and the banner steps aside',
        (tester) async {
      final app = _App();
      await app.open(tester, profile: testProfile());
      final closed = tester.getTopLeft(find.text('Où et pour combien ?')).dy;
      await tester.dragFrom(
        tester.getCenter(find.text('Où et pour combien ?')),
        const Offset(0, -400),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Où et pour combien ?')).dy,
        lessThan(closed - 150),
      );
      final banner = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.text('Essayez DarAI'),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(banner.opacity, 0);
    });

    testWidgets('the banner can be dismissed', (tester) async {
      await _App().open(tester, profile: testProfile());
      await _tap(tester, find.byTooltip('Masquer DarAI'));
      expect(find.text('Essayez DarAI'), findsNothing);
    });

    testWidgets('close prices are grouped, and the group opens',
        (tester) async {
      final app = _App(
        explore: FakeExploreRepository(
          primary: [
            for (var i = 0; i < 12; i++)
              testPin(
                id: 'pin-$i',
                position: LatLng(33.5731 + i * 0.0002, -7.5898),
              ),
          ],
          zones: _zones,
        ),
      );
      await app.open(tester, profile: testProfile());
      expect(find.byType(PricePill), findsNothing);
      await _tap(tester, find.text('12'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('12'), findsNothing);
    });

    testWidgets('the menu follows the roles and shows the unread badge',
        (tester) async {
      final app = _App(
        notifications: FakeNotificationRepository([
          testNotification(NotificationType.visitProposed),
        ]),
      );
      await app.open(tester, profile: testProfile());
      await _tap(tester, find.byTooltip('Menu (1 notification non lue)'));
      expect(find.text('Amina El Fassi'), findsOneWidget);
      expect(find.text('Vérification semsar'), findsOneWidget);
      for (final reserved in [
        'Mes annonces',
        'Espace pro et prospects',
        'Modération',
        'Vérifications des semsars',
      ]) {
        expect(find.text(reserved), findsNothing);
      }
      await _tap(tester, find.text('Messages, offres et visites'));
      expect(_location(tester), AppRoutes.messages);
    });

    testWidgets('an administrator and a semsar find their spaces',
        (tester) async {
      await _App().open(
        tester,
        profile: testProfile(roles: ['USER', 'SEMSAR', 'ADMIN']),
        size: const Size(360, 1200),
      );
      await _tap(tester, find.byTooltip('Menu'));
      expect(find.text('Mes annonces'), findsOneWidget);
      expect(find.text('Espace pro et prospects'), findsOneWidget);
      await _tap(tester, find.text('Modération'));
      expect(_location(tester), AppRoutes.moderation);
    });

    testWidgets('signing out from the menu forgets the search', (tester) async {
      final app = _App();
      await app.open(
        tester,
        profile: testProfile(),
        size: const Size(360, 1000),
      );
      await _tap(tester, find.text('Colocation'));
      await _tap(tester, find.byTooltip('Menu'));
      await _tap(tester, find.text('Se déconnecter'));
      expect(find.text('Créer un compte'), findsOneWidget);

      await _tap(tester, find.text('Continuer en tant que visiteur'));
      expect(app.explore.requests.last.filter.isEmpty, isTrue);
      expect(find.byTooltip('Retirer Colocation'), findsNothing);
    });
  });
}

class _SlowLocation implements LocationSource {
  _SlowLocation(this._position);

  final Future<LatLng> _position;

  @override
  Future<LatLng> currentPosition() => _position;
}

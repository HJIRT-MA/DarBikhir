import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/explore/data/place_repository.dart';
import 'package:darbikhir_front/features/explore/models/explore.dart';
import 'package:darbikhir_front/features/explore/presentation/place_search_controller.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/place_suggestions.dart';

import 'fakes.dart';
import 'scripted_api.dart';

ExploreZone _place(String name, {String kind = 'SHOP', String? zoneKey}) =>
    ExploreZone.fromPlaceJson({
      'name': name,
      'kind': kind,
      'address': 'Casablanca',
      'lat': 33.57,
      'lng': -7.7,
      'zoneKey': zoneKey,
    });

void main() {
  late FakePlaceRepository repository;

  PlaceSearchController build({bool isSignedIn = true}) {
    final controller = PlaceSearchController(
      repository: repository,
      directory: () => const ZoneDirectory(casablancaZones),
      near: () => const LatLng(33.583612, -7.636749),
      isSignedIn: isSignedIn,
      debounce: const Duration(milliseconds: 20),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 50));

  setUp(() => repository = FakePlaceRepository());

  test('the server is asked with an approximate position', () async {
    final adapter = ScriptedAdapter([200], {
      'places': [
        {
          'name': 'Morocco Mall',
          'kind': 'NEW_KIND',
          'address': '',
          'lat': 33,
          'lng': -7.7,
          'zoneKey': null,
        },
      ],
      'ignoredWords': ['12'],
      'isComplete': false,
    });
    final result = await PlaceRepository(apiClient: apiClientWith(adapter))
        .search('mall & co', near: const LatLng(33.583612, -7.636749));
    expect(adapter.requests.single.uri.path, '/api/v1/places/search');
    expect(adapter.requests.single.uri.queryParameters, {
      'q': 'mall & co',
      'lat': '33.58',
      'lng': '-7.64',
    });
    expect(result.places.single.type, PlaceType.other);
    expect(result.places.single.subtitle, 'Lieu');
    expect(result.ignoredWords, ['12']);
    expect(result.isComplete, isFalse);
  });

  test('one request after the last letter', () async {
    final controller = build();
    for (final text in ['m', 'mo', 'mor', 'morocco', 'morocco ']) {
      controller.change(text);
    }
    expect(controller.isLoading, isTrue);
    await wait();
    expect(repository.requests.single.text, 'morocco');
    expect(controller.isLoading, isFalse);
  });

  test('a late answer never replaces a newer one', () async {
    final answers = <String, Completer<PlaceSearchResult>>{};
    repository.answer = (text) => (answers[text] = Completer()).future;
    final controller = build()..change('gare');
    await wait();
    controller.change('mall');
    await wait();
    expect(repository.requests.first.token!.isCancelled, isTrue);
    answers['mall']!.complete(PlaceSearchResult(places: [_place('Mall')]));
    answers['gare']!.complete(PlaceSearchResult(places: [_place('Gare')]));
    await wait();
    expect(controller.suggestions.map((place) => place.name), ['Mall']);
  });

  test('a known district is shown at once, and only once', () async {
    repository.result = PlaceSearchResult(
      places: [
        _place('Anfa', kind: 'DISTRICT', zoneKey: 'casablanca/anfa'),
        _place('Anfa Place'),
      ],
    );
    final controller = build()..change('anfa');
    expect(controller.suggestions.map((place) => place.name), ['Anfa']);
    await wait();
    expect(
      controller.suggestions.map((place) => place.name),
      ['Anfa', 'Anfa Place'],
    );
    expect(controller.suggestions.first.kind, ZoneKind.district);
  });

  test('a typed name waits for its place, a long sentence does not', () async {
    repository.result = PlaceSearchResult(places: [_place('Morocco Mall')]);
    final controller = build()..change('morocco mall');
    expect((await controller.exactMatch())?.name, 'Morocco Mall');
    controller.change('mall');
    expect(await controller.exactMatch(), isNull);
    controller.change('chi appartement f anfa b 3000');
    expect(await controller.exactMatch(), isNull);
    expect(repository.requests, hasLength(2));
  });

  test('neither a visitor nor a paragraph is sent to the server', () async {
    build(isSignedIn: false).change('morocco mall');
    build()
      ..change('un deux trois quatre cinq six sept huit neuf')
      ..change('m')
      ..change('');
    await wait();
    expect(repository.requests, isEmpty);
  });

  group('suggestions', () {
    Future<PlaceSearchController> open(
      WidgetTester tester,
      String text, {
      bool settle = true,
    }) async {
      final controller = build();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlaceSuggestions(controller: controller, onChoose: (_) {}),
            ),
          ),
        ),
      );
      controller.change(text);
      await tester.pump(const Duration(milliseconds: 30));
      if (settle) await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('loading, then nothing found', (tester) async {
      final answer = Completer<PlaceSearchResult>();
      repository.answer = (_) => answer.future;
      await open(tester, 'xyz', settle: false);
      expect(find.text('Recherche des lieux…'), findsOneWidget);
      answer.complete(const PlaceSearchResult());
      await tester.pumpAndSettle();
      expect(find.textContaining('Aucun lieu trouvé'), findsOneWidget);
      expect(find.text('Recherche des lieux…'), findsNothing);
    });

    testWidgets('a failure can be retried', (tester) async {
      repository.error = AppException.network();
      await open(tester, 'morocco');
      expect(find.text(AppException.network().message), findsOneWidget);
      repository
        ..error = null
        ..result = PlaceSearchResult(places: [_place('Morocco Mall')]);
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Morocco Mall'), findsOneWidget);
      expect(find.text('Réessayer'), findsNothing);
    });

    testWidgets('the member knows what was not found', (tester) async {
      repository.result = PlaceSearchResult(
        places: [_place('EMSI Rabat', kind: 'SCHOOL')],
        ignoredWords: const ['orangers'],
      );
      final controller = await open(tester, 'emsi orangers');
      expect(find.textContaining('« orangers »'), findsOneWidget);
      expect(find.text('EMSI Rabat'), findsOneWidget);

      repository.result = PlaceSearchResult(
        places: [_place('Rue Ibn Batouta', kind: 'STREET')],
        ignoredWords: const ['12'],
      );
      controller.change('12 rue ibn batouta');
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpAndSettle();
      expect(find.textContaining('Le numéro 12'), findsOneWidget);
    });

    testWidgets('the member knows when the service is down', (tester) async {
      repository.result = const PlaceSearchResult(isComplete: false);
      await open(tester, 'anfa');
      expect(find.text('Anfa'), findsOneWidget);
      expect(find.textContaining('ne répond pas'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/features/explore/models/explore.dart';
import 'package:darbikhir_front/features/explore/presentation/place_picker_screen.dart';

import 'fakes.dart';

const _rabat = ExploreZone(
  key: 'rabat',
  name: 'Rabat',
  city: 'Rabat',
  kind: ZoneKind.city,
  center: LatLng(34.0209, -6.8416),
  names: ['rabat'],
);
const _agdal = ExploreZone(
  key: 'rabat/agdal',
  name: 'Agdal',
  city: 'Rabat',
  kind: ZoneKind.district,
  center: LatLng(33.9989, -6.8536),
  names: ['agdal'],
);
const _zones = [...casablancaZones, _rabat, _agdal];

void main() {
  late FakeLocationSource location;
  ChosenPlace? chosen;
  var isClosed = false;

  Future<void> open(
    WidgetTester tester, {
    LatLng? current,
    String city = '',
    String district = '',
    Size size = const Size(360, 740),
    FakePlaceRepository? places,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    location = FakeLocationSource();
    chosen = null;
    isClosed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              chosen = await Navigator.of(context).push<ChosenPlace>(
                MaterialPageRoute(
                  builder: (_) => PlacePickerScreen(
                    sources: fakeExploreSources(
                      repository: FakeExploreRepository(zones: _zones),
                      location: location,
                      places: places,
                    ),
                    current: current,
                    city: city,
                    district: district,
                  ),
                ),
              );
              isClosed = true;
            },
            child: const Text('Ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('Choisir ce lieu'));
    await tester.pumpAndSettle();
  }

  testWidgets('the owner must choose, not only open the map', (tester) async {
    await open(tester, city: 'Rabat', district: 'Agdal');
    expect(find.text('Déplacez la carte jusqu’au logement'), findsOneWidget);
    await confirm(tester);
    expect(isClosed, isFalse);

    // The map opened at the typed district; it is dragged a little.
    await tester.drag(find.byType(FlutterMap), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(find.text('Secteur : Agdal, Rabat'), findsOneWidget);
    await confirm(tester);
    expect(chosen!.zone, _agdal);
    expect(chosen!.position.latitude, greaterThan(_agdal.center.latitude));
    expect(chosen!.position.latitude, closeTo(_agdal.center.latitude, 0.01));
  });

  testWidgets('a place is found by its name', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'agd');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agdal'));
    await tester.pumpAndSettle();
    await confirm(tester);
    expect(chosen!.position, _agdal.center);
  });

  testWidgets('any real place can be found, close to the map first',
      (tester) async {
    final places = FakePlaceRepository(
      PlaceSearchResult(
        places: [
          ExploreZone.fromPlaceJson(const {
            'name': 'Rue Ibn Batouta',
            'kind': 'STREET',
            'address': 'Casablanca',
            'lat': 33.5936,
            'lng': -7.6128,
          }),
        ],
      ),
    );
    await open(tester, places: places);
    await tester.enterText(find.byType(TextField), 'ibn batouta');
    await tester.pumpAndSettle();
    expect(places.requests.single.near, casablancaCenter);
    await tester.tap(find.text('Rue Ibn Batouta'));
    await tester.pumpAndSettle();
    await confirm(tester);
    expect(chosen!.position, const LatLng(33.5936, -7.6128));
    // The city and the district of the form still come from the known places.
    expect(chosen!.zone!.kind, isNot(ZoneKind.place));
  });

  testWidgets('the position of the phone is only read when asked',
      (tester) async {
    await open(tester);
    expect(location.requests, 0);
    await tester.tap(find.byTooltip('Utiliser ma position'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Position refusée'), findsOneWidget);

    location.position = const LatLng(34.0212, -6.8411);
    await tester.tap(find.byTooltip('Utiliser ma position'));
    await tester.pumpAndSettle();
    await confirm(tester);
    expect(chosen!.position, location.position);
  });

  testWidgets('the earlier place is kept, and going back changes nothing',
      (tester) async {
    const place = LatLng(33.584, -7.637);
    await open(tester, current: place, city: 'Rabat');
    expect(find.text('Secteur : Maârif, Casablanca'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(isClosed, isTrue);
    expect(chosen, isNull);
  });

  testWidgets('large text and a computer have no overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, current: casablancaCenter);
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(find.text('Choisir ce lieu'), findsOneWidget);
  });
}

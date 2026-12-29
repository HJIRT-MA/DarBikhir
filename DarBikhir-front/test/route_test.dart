import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/explore/data/location_source.dart';
import 'package:darbikhir_front/features/explore/data/route_source.dart';
import 'package:darbikhir_front/features/explore/models/travel_route.dart';
import 'package:darbikhir_front/features/explore/presentation/route_controller.dart';

import 'fakes.dart';
import 'scripted_api.dart';

const _home = LatLng(33.57312, -7.58984);
const _maarif = RouteDestination(
  name: 'Maârif',
  position: LatLng(33.5836, -7.6367),
);

const _answer = {
  'code': 'Ok',
  'routes': [
    {
      'distance': 6095.5,
      'duration': 528.4,
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          [-7.589971, 33.573011],
          [-7.594037, 33.572689],
        ],
      },
    },
  ],
};

void main() {
  test('durations are written in hours and minutes', () {
    expect(formatDuration(const Duration(seconds: 10)), '1\u00A0min');
    expect(formatDuration(const Duration(seconds: 528)), '9\u00A0min');
    expect(formatDuration(const Duration(minutes: 65)), '1\u00A0h\u00A005');
    expect(formatDuration(const Duration(seconds: 3590)), '1\u00A0h\u00A000');
  });

  group('OSRM', () {
    ({OsrmRouteSource source, ScriptedAdapter adapter}) server(
      int status,
      Object? body,
    ) {
      final adapter = ScriptedAdapter([status], body);
      final dio = Dio()..httpClientAdapter = adapter;
      return (
        source: OsrmRouteSource(
          dio: dio,
          url: 'https://routes.test/{mode}/route/v1/driving',
        ),
        adapter: adapter,
      );
    }

    test('reads the line, the distance and the duration', () async {
      final osrm = server(200, _answer);
      final route = await osrm.source.fetch(
        from: _home,
        to: _maarif.position,
        mode: TravelMode.foot,
      );

      expect(route.points.first, const LatLng(33.573011, -7.589971));
      expect(route.distanceMeters, 6095.5);
      expect(route.duration, const Duration(seconds: 528));
      final request = osrm.adapter.requests.single;
      expect(
        request.uri.toString(),
        'https://routes.test/foot/route/v1/driving/'
        '-7.5898,33.5731;-7.6367,33.5836?overview=full&geometries=geojson',
      );
      // This server is not ours.
      expect(
        request.headers.keys.map((name) => name.toLowerCase()),
        isNot(contains('authorization')),
      );
    });

    test('explains a place without road and a broken service', () async {
      for (final (status, message) in [
        (400, 'Aucun itinéraire trouvé'),
        (503, 'indisponible'),
      ]) {
        await expectLater(
          server(status, {'code': 'NoRoute'}).source.fetch(
                from: _home,
                to: _maarif.position,
                mode: TravelMode.car,
              ),
          throwsA(
            isA<AppException>()
                .having((e) => e.message, 'message', contains(message)),
          ),
        );
      }
    });
  });

  group('controller', () {
    late FakeLocationSource location;
    late FakeRouteSource source;
    late RouteController controller;

    setUp(() {
      location = FakeLocationSource(_home);
      source = FakeRouteSource();
      controller = RouteController(location: location, source: source);
      addTearDown(controller.dispose);
    });

    test('changing the mode does not read the position again', () async {
      await controller.show(_maarif);
      await controller.changeMode(TravelMode.foot);
      expect(source.requests.map((request) => request.mode),
          [TravelMode.car, TravelMode.foot]);
      expect(location.requests, 1);

      await controller.show(_maarif);
      expect(location.requests, 2);
      expect(controller.mode, TravelMode.foot);
    });

    test('a closed route forgets the position and ignores a late answer',
        () async {
      final late = Completer<TravelRoute>();
      source.answer = () => late.future;
      final asked = controller.show(_maarif);
      await pumpEventQueue();
      controller.close();
      expect(source.requests.single.token!.isCancelled, isTrue);
      late.complete(TravelRoute.fromOsrm(_answer));
      await asked;

      expect(controller.isActive, isFalse);
      expect(controller.route, isNull);
      expect(controller.origin, isNull);
      expect(controller.isLoading, isFalse);
    });

    test('a refused position sends nothing', () async {
      location
        ..position = null
        ..problem = LocationProblem.unavailable;
      await controller.show(_maarif);
      expect(controller.errorMessage, contains('Activez la localisation'));
      expect(source.requests, isEmpty);
    });

    test('an unexpected answer is explained', () async {
      source.answer = () async => TravelRoute.fromOsrm(const {'code': 'Ok'});
      await controller.show(_maarif);
      expect(controller.errorMessage, 'Impossible de calculer l’itinéraire.');
      expect(controller.isLoading, isFalse);
    });
  });
}

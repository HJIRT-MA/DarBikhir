import 'dart:convert';

import 'package:latlong2/latlong.dart';

import '../../listings/models/listing.dart';

/// Public preview of a listing on the map. Its position is approximate, to about 100 m.
class ExplorePin {
  const ExplorePin({
    required this.id,
    required this.title,
    required this.position,
    this.isDistrictKnown = true,
    required this.city,
    required this.district,
    required this.price,
    required this.propertyType,
    required this.rentalType,
    required this.bedrooms,
    required this.area,
    this.isFurnished = false,
    this.thumbnailUrl,
    required this.distanceMeters,
    this.semsarId,
    required this.isPrimary,
    this.isMine = false,
    this.isFavorite = false,
  });

  factory ExplorePin.fromJson(Map<String, dynamic> json) => ExplorePin(
        id: json['id'] as String,
        title: json['title'] as String,
        position: LatLng(
          (json['lat'] as num).toDouble(),
          (json['lng'] as num).toDouble(),
        ),
        isDistrictKnown: json['isDistrictKnown'] != false,
        city: json['city'] as String,
        district: json['district'] as String,
        price: (json['price'] as num).toDouble(),
        propertyType: PropertyType.values
            .firstWhere((type) => type.code == json['propertyType']),
        rentalType: RentalType.values
            .firstWhere((type) => type.code == json['rentalType']),
        bedrooms: (json['bedrooms'] as num).toInt(),
        area: (json['area'] as num).toInt(),
        isFurnished: json['furnished'] == true,
        thumbnailUrl: json['thumbnailUrl'] as String?,
        distanceMeters: (json['distanceMeters'] as num).toInt(),
        semsarId: json['isVerifiedSemsar'] == true
            ? json['semsarPublicId'] as String?
            : null,
        isPrimary: json['isPrimaryMatch'] == true,
        isMine: json['isMine'] == true,
        isFavorite: json['isFavorited'] == true,
      );

  final String id;
  final String title;
  final LatLng position;

  /// False when the listing could only be placed in its city.
  final bool isDistrictKnown;
  final String city;
  final String district;
  final double price;
  final PropertyType propertyType;
  final RentalType rentalType;
  final int bedrooms;
  final int area;
  final bool isFurnished;

  /// Path on the API server.
  final String? thumbnailUrl;
  final int distanceMeters;

  /// Id of the public page of a verified semsar; null for the other owners.
  final String? semsarId;

  /// Inside the zone; the others are close alternatives.
  final bool isPrimary;
  final bool isMine;
  final bool isFavorite;

  bool get isVerifiedSemsar => semsarId != null;

  String get location => '$district, $city';

  /// `4 500 DH`, or `350 DH / nuit` because a price per night is not comparable.
  String get pillLabel => rentalType == RentalType.shortTerm
      ? '${formatPrice(price)}\u00A0/\u00A0${rentalType.priceUnit}'
      : formatPrice(price);

  String get priceLabel => '${formatPrice(price)} / ${rentalType.priceUnit}';

  String get specs => [
        propertyType.label,
        '$area m²',
        if (bedrooms > 0) '$bedrooms ch.',
        if (isFurnished) 'Meublé',
      ].join(' · ');

  ExplorePin withFavorite(bool value) => ExplorePin(
        id: id,
        title: title,
        position: position,
        isDistrictKnown: isDistrictKnown,
        city: city,
        district: district,
        price: price,
        propertyType: propertyType,
        rentalType: rentalType,
        bedrooms: bedrooms,
        area: area,
        isFurnished: isFurnished,
        thumbnailUrl: thumbnailUrl,
        distanceMeters: distanceMeters,
        semsarId: semsarId,
        isPrimary: isPrimary,
        isMine: isMine,
        isFavorite: value,
      );
}

class ExploreResult {
  const ExploreResult({
    this.primary = const [],
    this.nearby = const [],
    this.totalInZone = 0,
    this.zoneName,
  });

  factory ExploreResult.fromJson(Map<String, dynamic> json) {
    List<ExplorePin> pins(String field) => (json[field] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ExplorePin.fromJson)
        .toList(growable: false);
    return ExploreResult(
      primary: pins('primaryOffers'),
      nearby: pins('nearbyOffers'),
      totalInZone: (json['totalInZone'] as num).toInt(),
      zoneName: json['suggestedZoneName'] as String?,
    );
  }

  final List<ExplorePin> primary;
  final List<ExplorePin> nearby;
  final int totalInZone;
  final String? zoneName;

  bool get hasMore => primary.length < totalInZone;

  ExploreResult withMore(ExploreResult next) {
    final known = primary.map((pin) => pin.id).toSet();
    return ExploreResult(
      primary: [
        ...primary,
        ...next.primary.where((pin) => !known.contains(pin.id)),
      ],
      nearby: nearby,
      // An empty page means that listings disappeared meanwhile: stop asking.
      totalInZone: next.primary.isEmpty ? primary.length : next.totalInZone,
      zoneName: zoneName,
    );
  }

  ExploreResult mapPins(ExplorePin Function(ExplorePin pin) change) =>
      ExploreResult(
        primary: primary.map(change).toList(growable: false),
        nearby: nearby.map(change).toList(growable: false),
        totalInZone: totalInZone,
        zoneName: zoneName,
      );
}

/// The first three are known by the app; a [place] was found by the search.
enum ZoneKind { city, district, landmark, place }

/// Same values as `PlaceKind` on the server.
enum PlaceType {
  city('CITY', 'Ville'),
  district('DISTRICT', 'Quartier'),
  street('STREET', 'Rue'),
  address('ADDRESS', 'Adresse'),
  school('SCHOOL', 'Enseignement'),
  library('LIBRARY', 'Bibliothèque'),
  health('HEALTH', 'Santé'),
  publicOffice('PUBLIC_OFFICE', 'Administration'),
  shop('SHOP', 'Commerce'),
  station('STATION', 'Transport'),
  worship('WORSHIP', 'Lieu de culte'),
  food('FOOD', 'Restaurant'),
  landmark('LANDMARK', 'Lieu connu'),
  other('OTHER', 'Lieu');

  const PlaceType(this.code, this.label);

  final String code;
  final String label;

  static PlaceType fromCode(Object? code) =>
      values.firstWhere((type) => type.code == code, orElse: () => other);
}

/// A place where the map can go.
class ExploreZone {
  const ExploreZone({
    required this.key,
    required this.name,
    required this.city,
    required this.kind,
    required this.center,
    PlaceType? type,
    this.names = const [],
    this.listings,
    this.minMonthlyPrice,
  }) : type = type ??
            (kind == ZoneKind.city
                ? PlaceType.city
                : kind == ZoneKind.district
                    ? PlaceType.district
                    : PlaceType.landmark);

  factory ExploreZone.fromJson(Map<String, dynamic> json) => ExploreZone(
        key: json['key'] as String,
        name: json['name'] as String,
        city: json['city'] as String,
        kind: switch (json['kind']) {
          'CITY' => ZoneKind.city,
          'LANDMARK' => ZoneKind.landmark,
          _ => ZoneKind.district,
        },
        center: LatLng(
          (json['lat'] as num).toDouble(),
          (json['lng'] as num).toDouble(),
        ),
        names: (json['names'] as List? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        listings: (json['listings'] as num?)?.toInt(),
        minMonthlyPrice: (json['minMonthlyPrice'] as num?)?.toDouble(),
      );

  /// A place found by the search. Its key holds the place itself: no list knows it.
  factory ExploreZone.fromPlaceJson(Map<String, dynamic> json) {
    final name = json['name'] as String;
    final address = json['address'] as String? ?? '';
    final center = LatLng(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    );
    final type = PlaceType.fromCode(json['kind']);
    return ExploreZone(
      key: json['zoneKey'] as String? ??
          jsonEncode({
            'name': name,
            'address': address,
            'kind': type.code,
            'lat': center.latitude,
            'lng': center.longitude,
          }),
      name: name,
      city: address,
      kind: ZoneKind.place,
      type: type,
      center: center,
      names: [ZoneDirectory.normalize(name)],
    );
  }

  /// The place kept in a key by [ExploreZone.fromPlaceJson], or null for any other key.
  static ExploreZone? fromKey(String key) {
    if (!key.startsWith('{')) return null;
    try {
      return ExploreZone.fromPlaceJson(jsonDecode(key) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  final String key;
  final String name;

  /// The whole address for a [ZoneKind.place].
  final String city;
  final ZoneKind kind;
  final PlaceType type;
  final LatLng center;

  /// Every name of the place, in lower case and without accents.
  final List<String> names;

  /// Null when unknown, and for a landmark.
  final int? listings;
  final double? minMonthlyPrice;

  /// A whole city needs a wider circle than a district.
  double? get suggestedRadiusKm => type == PlaceType.city ? 10 : null;

  /// Found by the search or a landmark: its pin is different from the middle of a known district.
  bool get isExactPlace =>
      kind == ZoneKind.place || kind == ZoneKind.landmark;

  String get subtitle {
    final count = listings;
    final price = minMonthlyPrice;
    return [
      if (kind == ZoneKind.place) type.label,
      if (kind != ZoneKind.city && city.isNotEmpty) city,
      if (count != null && count > 0) count == 1 ? '1 offre' : '$count offres',
      if (price != null) 'dès ${formatPrice(price)}',
      if (kind == ZoneKind.city && (count ?? 0) == 0) 'Toute la ville',
    ].join(' · ');
  }
}

/// Shown when the server does not answer, and in this order when it does.
const casablancaZones = [
  ExploreZone(
    key: 'casablanca/maarif',
    name: 'Maârif',
    city: 'Casablanca',
    kind: ZoneKind.district,
    center: LatLng(33.5836, -7.6367),
    names: ['maarif'],
  ),
  ExploreZone(
    key: 'casablanca/twin center',
    name: 'Twin Center',
    city: 'Casablanca',
    kind: ZoneKind.landmark,
    center: LatLng(33.5867, -7.6326),
    names: ['twin center'],
  ),
  ExploreZone(
    key: 'casablanca/lissasfa',
    name: 'Lissasfa',
    city: 'Casablanca',
    kind: ZoneKind.district,
    center: LatLng(33.5315, -7.6724),
    names: ['lissasfa', 'lissassfa'],
  ),
  ExploreZone(
    key: 'casablanca/anfa',
    name: 'Anfa',
    city: 'Casablanca',
    kind: ZoneKind.district,
    center: LatLng(33.5786, -7.6906),
    names: ['anfa'],
  ),
  ExploreZone(
    key: 'casablanca/ain diab',
    name: 'Aïn Diab',
    city: 'Casablanca',
    kind: ZoneKind.district,
    center: LatLng(33.5812, -7.6844),
    names: ['ain diab'],
  ),
  ExploreZone(
    key: 'casablanca/bourgogne',
    name: 'Bourgogne',
    city: 'Casablanca',
    kind: ZoneKind.district,
    center: LatLng(33.5986, -7.6419),
    names: ['bourgogne'],
  ),
];

const casablancaCenter = LatLng(33.5731, -7.5898);

/// Finds the known places by name, on the phone: nothing is sent.
class ZoneDirectory {
  const ZoneDirectory(this.zones);

  final List<ExploreZone> zones;

  /// Same rule as `SearchText.normalize` on the server.
  static String normalize(String value) {
    final buffer = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final letter = String.fromCharCode(rune);
      buffer.write(_withoutAccent[letter] ?? letter);
    }
    return buffer.toString().replaceAll(RegExp(r"[\s'’,.-]+"), ' ').trim();
  }

  static const _withoutAccent = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', //
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', 'ó': 'o',
    'û': 'u', 'ù': 'u', 'ü': 'u', 'ú': 'u', 'ç': 'c',
    'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ى': 'ي', 'ئ': 'ي',
  };

  /// Suggestions while typing: the names that start with the text come first.
  List<ExploreZone> matching(String text, {int limit = 6}) {
    final wanted = normalize(text);
    if (wanted.isEmpty) return const [];
    final starting = <ExploreZone>[];
    final containing = <ExploreZone>[];
    for (final zone in zones) {
      if (zone.names.any((name) => name.startsWith(wanted))) {
        starting.add(zone);
      } else if (zone.names.any((name) => name.contains(' $wanted'))) {
        containing.add(zone);
      }
    }
    return [...starting, ...containing].take(limit).toList(growable: false);
  }

  /// The place named in the words that DarAI understood, and the words that remain.
  ///
  /// [city] is the city of the sentence. Without it, the place closest to [around] wins,
  /// because several cities have an "Agdal" or a "Médina".
  ({ExploreZone? zone, String rest}) extract(
    String words, {
    String? city,
    required LatLng around,
  }) {
    final text = normalize(words);
    final cityName = city == null ? null : normalize(city);
    ({ExploreZone zone, String found})? best;
    for (final zone in zones) {
      if (zone.kind == ZoneKind.city ||
          (cityName != null && normalize(zone.city) != cityName)) {
        continue;
      }
      for (final name in zone.names) {
        final found = _wordsOf(name).firstMatch(text)?.group(0);
        if (found == null) continue;
        final current = best;
        if (current == null ||
            found.trim().length > current.found.trim().length ||
            (found.trim().length == current.found.trim().length &&
                _distance(zone.center, around) <
                    _distance(current.zone.center, around))) {
          best = (zone: zone, found: found);
        }
      }
    }
    if (best != null) {
      return (
        zone: best.zone,
        rest: normalize(text.replaceFirst(best.found, ' ')),
      );
    }
    return (
      zone: cityName == null
          ? null
          : zones
              .where(
                (zone) =>
                    zone.kind == ZoneKind.city && zone.names.contains(cityName),
              )
              .firstOrNull,
      rest: text,
    );
  }

  /// Arabic joins some small words to the next one: "فالمعاريف" is "in Maârif".
  static RegExp _wordsOf(String name) =>
      RegExp('(?<=^| )[وبفل]?${RegExp.escape(name)}(?= |\$)');

  static double _distance(LatLng a, LatLng b) =>
      const Distance().as(LengthUnit.Meter, a, b);

  ExploreZone? closestTo(LatLng point) {
    ExploreZone? closest;
    for (final zone in zones) {
      if (zone.kind != ZoneKind.city &&
          (closest == null ||
              _distance(zone.center, point) < _distance(closest.center, point))) {
        closest = zone;
      }
    }
    return closest;
  }

  /// Same rule as `PlaceDirectory.nearest` on the server: a close district, otherwise the city.
  ExploreZone? around(LatLng point) {
    final district = closestTo(point);
    if (district != null && _distance(district.center, point) <= 3000) {
      return district;
    }
    ExploreZone? city;
    var shortest = 40000.0;
    for (final zone in zones.where((zone) => zone.kind == ZoneKind.city)) {
      final distance = _distance(zone.center, point);
      if (distance <= shortest) {
        city = zone;
        shortest = distance;
      }
    }
    return city;
  }

  /// The district typed in a form, or its city when the district is unknown.
  ExploreZone? locate(String city, String district) {
    final cityName = normalize(city);
    final districtName = normalize(district);
    final cityZone = zones
        .where(
          (zone) => zone.kind == ZoneKind.city && zone.names.contains(cityName),
        )
        .firstOrNull;
    return zones
            .where(
              (zone) =>
                  zone.kind != ZoneKind.city &&
                  zone.names.contains(districtName) &&
                  (zone.city == cityZone?.city ||
                      normalize(zone.city) == cityName),
            )
            .firstOrNull ??
        cityZone;
  }

  ExploreZone? byKey(String key) =>
      zones.where((zone) => zone.key == key).firstOrNull;
}

class PlaceSearchResult {
  const PlaceSearchResult({
    this.places = const [],
    this.ignoredWords = const [],
    this.isComplete = true,
  });

  factory PlaceSearchResult.fromJson(Map<String, dynamic> json) =>
      PlaceSearchResult(
        places: (json['places'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ExploreZone.fromPlaceJson)
            .toList(growable: false),
        ignoredWords: (json['ignoredWords'] as List? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        isComplete: json['isComplete'] != false,
      );

  final List<ExploreZone> places;
  final List<String> ignoredWords;
  final bool isComplete;
}

/// A place chosen on the map, with the known place around it.
class ChosenPlace {
  const ChosenPlace(this.position, [this.zone]);

  final LatLng position;
  final ExploreZone? zone;
}

String placeLabel(ExploreZone? zone) => switch (zone) {
      null => 'Lieu choisi sur la carte',
      ExploreZone(kind: ZoneKind.city) => 'Secteur : ${zone.name}',
      _ => 'Secteur : ${zone.name}, ${zone.city}',
    };

/// Three decimals, about 100 m: enough to search or to start a route, without the exact position.
LatLng roundedPosition(LatLng position) => LatLng(
      double.parse(position.latitude.toStringAsFixed(3)),
      double.parse(position.longitude.toStringAsFixed(3)),
    );

/// `450 m` or `3,2 km`.
String formatDistance(num meters) {
  if (meters < 1000) {
    return '${(meters / 10).round() * 10}\u00A0m';
  }
  final kilometers = meters / 1000;
  final text = kilometers < 10 && kilometers != kilometers.roundToDouble()
      ? kilometers.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')
      : kilometers.round().toString();
  return '${text.replaceFirst('.', ',')}\u00A0km';
}

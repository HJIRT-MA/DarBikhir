import '../../listings/models/listing.dart';
import '../../listings/models/listing_filter.dart';

enum AiEngine {
  ruleBased('RULE_BASED'),
  llm('LLM'),
  unknown('');

  const AiEngine(this.code);
  final String code;

  static AiEngine fromCode(Object? code) =>
      values.where((value) => value.code == code).firstOrNull ?? unknown;
}

class AiCriteria {
  const AiCriteria({
    this.q,
    this.city,
    this.minPrice,
    this.maxPrice,
    this.propertyType,
    this.rentalType,
    this.minBedrooms,
    this.furnished,
    this.availableOn,
    this.features = const [],
    this.sort = ListingSort.newest,
  });

  factory AiCriteria.fromJson(Map<String, dynamic> json) => AiCriteria(
        q: _nonEmpty(json['q']),
        city: _nonEmpty(json['city']),
        minPrice: _toInt(json['minPrice']),
        maxPrice: _toInt(json['maxPrice']),
        propertyType: _enumByCode(PropertyType.values, json['propertyType'], (e) => e.code),
        rentalType: _enumByCode(RentalType.values, json['rentalType'], (e) => e.code),
        minBedrooms: (json['minBedrooms'] as num?)?.toInt(),
        furnished: json['furnished'] is bool ? json['furnished'] as bool : null,
        availableOn: json['availableOn'] is String
            ? DateTime.tryParse(json['availableOn'] as String)
            : null,
        features: (json['features'] as List? ?? const [])
            .map((raw) => _enumByCode(ListingFeature.values, raw, (e) => e.code))
            .whereType<ListingFeature>()
            .toList(growable: false),
        sort: _enumByCode(ListingSort.values, json['sort'], (e) => e.code) ??
            ListingSort.newest,
      );

  factory AiCriteria.fromListingFilter(ListingFilter filter) => AiCriteria(
        q: _nonEmpty(filter.query),
        city: _nonEmpty(filter.city),
        minPrice: filter.minPrice,
        maxPrice: filter.maxPrice,
        propertyType: filter.propertyType,
        rentalType: filter.rentalType,
        minBedrooms: filter.minBedrooms,
        furnished: filter.furnished,
        availableOn: filter.availableOn,
        features: filter.features.toList(growable: false),
        sort: filter.sort,
      );

  final String? q;
  final String? city;
  final int? minPrice;
  final int? maxPrice;
  final PropertyType? propertyType;
  final RentalType? rentalType;
  final int? minBedrooms;
  final bool? furnished;
  final DateTime? availableOn;
  final List<ListingFeature> features;
  final ListingSort sort;

  bool get hasAnyFilter =>
      q != null ||
      city != null ||
      minPrice != null ||
      maxPrice != null ||
      propertyType != null ||
      rentalType != null ||
      minBedrooms != null ||
      furnished != null ||
      availableOn != null ||
      features.isNotEmpty ||
      sort != ListingSort.newest;

  ListingFilter toListingFilter() => ListingFilter(
        query: q ?? '',
        city: city ?? '',
        minPrice: minPrice,
        maxPrice: maxPrice,
        propertyType: propertyType,
        rentalType: rentalType,
        minBedrooms: minBedrooms,
        furnished: furnished,
        availableOn: availableOn,
        features: features.toSet(),
        sort: sort,
      );

  Map<String, dynamic> toQueryParameters() => {
        if (q != null) 'q': q,
        if (city != null) 'city': city,
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
        if (propertyType != null) 'propertyType': propertyType!.code,
        if (rentalType != null) 'rentalType': rentalType!.code,
        if (minBedrooms != null) 'minBedrooms': minBedrooms,
        if (furnished != null) 'furnished': furnished,
        if (availableOn != null) 'availableOn': toIsoDate(availableOn!),
        if (features.isNotEmpty)
          'features': features.map((feature) => feature.code).join(','),
        'sort': sort.code,
      };

  AiCriteria withoutQuery() => _copy(clearQ: true);
  AiCriteria withoutCity() => _copy(clearCity: true);
  AiCriteria withoutPriceRange() => _copy(clearPrice: true);
  AiCriteria withoutPropertyType() => _copy(clearPropertyType: true);
  AiCriteria withoutRentalType() => _copy(clearRentalType: true);
  AiCriteria withoutMinBedrooms() => _copy(clearBedrooms: true);
  AiCriteria withoutFurnished() => _copy(clearFurnished: true);
  AiCriteria withoutAvailableOn() => _copy(clearAvailableOn: true);
  AiCriteria withoutSort() => _copy(sort: ListingSort.newest);
  AiCriteria withoutFeature(ListingFeature feature) => _copy(
        features: features.where((item) => item != feature).toList(growable: false),
      );

  AiCriteria _copy({
    bool clearQ = false,
    bool clearCity = false,
    bool clearPrice = false,
    bool clearPropertyType = false,
    bool clearRentalType = false,
    bool clearBedrooms = false,
    bool clearFurnished = false,
    bool clearAvailableOn = false,
    List<ListingFeature>? features,
    ListingSort? sort,
  }) =>
      AiCriteria(
        q: clearQ ? null : q,
        city: clearCity ? null : city,
        minPrice: clearPrice ? null : minPrice,
        maxPrice: clearPrice ? null : maxPrice,
        propertyType: clearPropertyType ? null : propertyType,
        rentalType: clearRentalType ? null : rentalType,
        minBedrooms: clearBedrooms ? null : minBedrooms,
        furnished: clearFurnished ? null : furnished,
        availableOn: clearAvailableOn ? null : availableOn,
        features: features ?? this.features,
        sort: sort ?? this.sort,
      );

  static String? _nonEmpty(Object? raw) {
    final value = raw?.toString().trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  static int? _toInt(Object? raw) => (raw as num?)?.round();

  static T? _enumByCode<T>(
    List<T> values,
    Object? raw,
    String Function(T) codeOf,
  ) {
    if (raw == null) return null;
    for (final value in values) {
      if (codeOf(value) == raw) return value;
    }
    return null;
  }
}

class AiSearchResult {
  const AiSearchResult({
    required this.criteria,
    required this.engine,
    required this.fallbackUsed,
    this.ignoredWords = const [],
    required this.results,
  });

  factory AiSearchResult.fromJson(Map<String, dynamic> json) => AiSearchResult(
        criteria: AiCriteria.fromJson(json['criteria'] as Map<String, dynamic>),
        engine: AiEngine.fromCode(json['engine']),
        fallbackUsed: json['fallbackUsed'] == true,
        ignoredWords: (json['ignoredWords'] as List? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        results: ListingPage.fromJson(json['results'] as Map<String, dynamic>),
      );

  final AiCriteria criteria;
  final AiEngine engine;
  final bool fallbackUsed;

  /// Words that matched no listing, so the search was done without them.
  final List<String> ignoredWords;
  final ListingPage results;
}

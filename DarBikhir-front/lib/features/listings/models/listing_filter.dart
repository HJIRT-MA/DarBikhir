import 'listing.dart';

enum ListingSort {
  newest('NEWEST', 'Plus récentes'),
  priceAscending('PRICE_ASC', 'Prix croissant'),
  priceDescending('PRICE_DESC', 'Prix décroissant');

  const ListingSort(this.code, this.label);
  final String code;
  final String label;
}

class ListingFilter {
  const ListingFilter({
    this.query = '',
    this.propertyType,
    this.city = '',
    this.minPrice,
    this.maxPrice,
    this.rentalType,
    this.minBedrooms,
    this.furnishedOnly = false,
    this.availableOn,
    this.features = const {},
    this.sort = ListingSort.newest,
  });

  final String query;
  final PropertyType? propertyType;
  final String city;
  final int? minPrice;
  final int? maxPrice;
  final RentalType? rentalType;
  final int? minBedrooms;
  final bool furnishedOnly;
  final DateTime? availableOn;
  final Set<ListingFeature> features;
  final ListingSort sort;

  /// Criteria chosen in the filter sheet; the search text and the property type are always visible.
  int get activeSheetFilters => [
        city.trim().isNotEmpty,
        minPrice != null || maxPrice != null,
        rentalType != null,
        minBedrooms != null,
        furnishedOnly,
        availableOn != null,
        features.isNotEmpty,
        sort != ListingSort.newest,
      ].where((active) => active).length;

  bool get isEmpty =>
      activeSheetFilters == 0 && query.trim().isEmpty && propertyType == null;

  ListingFilter withQuery(String value) =>
      _copy(query: value, propertyType: propertyType);

  ListingFilter withPropertyType(PropertyType? value) =>
      _copy(query: query, propertyType: value);

  ListingFilter _copy({
    required String query,
    required PropertyType? propertyType,
  }) =>
      ListingFilter(
        query: query,
        propertyType: propertyType,
        city: city,
        minPrice: minPrice,
        maxPrice: maxPrice,
        rentalType: rentalType,
        minBedrooms: minBedrooms,
        furnishedOnly: furnishedOnly,
        availableOn: availableOn,
        features: features,
        sort: sort,
      );

  Map<String, dynamic> toQueryParameters() => {
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (propertyType != null) 'propertyType': propertyType!.code,
        if (city.trim().isNotEmpty) 'city': city.trim(),
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
        if (rentalType != null) 'rentalType': rentalType!.code,
        if (minBedrooms != null) 'minBedrooms': minBedrooms,
        if (furnishedOnly) 'furnished': true,
        if (availableOn != null) 'availableOn': toIsoDate(availableOn!),
        if (features.isNotEmpty)
          'features': features.map((feature) => feature.code).join(','),
        'sort': sort.code,
      };
}

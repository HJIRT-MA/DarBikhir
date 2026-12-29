import 'package:latlong2/latlong.dart';

import '../../../shared/paging/result_page.dart';

enum PropertyType {
  apartment('APARTMENT', 'Appartement'),
  house('HOUSE', 'Maison'),
  studio('STUDIO', 'Studio'),
  room('ROOM', 'Chambre');

  const PropertyType(this.code, this.label);
  final String code;
  final String label;
}

enum RentalType {
  longTerm('LONG_TERM', 'Longue durée', 'mois'),
  shortTerm('SHORT_TERM', 'Courte durée', 'nuit'),
  colocation('COLOCATION', 'Colocation', 'mois');

  const RentalType(this.code, this.label, this.priceUnit);
  final String code;
  final String label;
  final String priceUnit;
}

enum ListingStatus {
  draft('DRAFT', 'Brouillon'),
  published('PUBLISHED', 'Publiée'),
  archived('ARCHIVED', 'Archivée');

  const ListingStatus(this.code, this.label);
  final String code;
  final String label;
}

enum ListingFeature {
  wifi('WIFI', 'Wi-Fi'),
  parking('PARKING', 'Parking'),
  elevator('ELEVATOR', 'Ascenseur'),
  airConditioning('AIR_CONDITIONING', 'Climatisation'),
  heating('HEATING', 'Chauffage'),
  balcony('BALCONY', 'Balcon'),
  equippedKitchen('EQUIPPED_KITCHEN', 'Cuisine équipée'),
  washingMachine('WASHING_MACHINE', 'Machine à laver'),
  security('SECURITY', 'Résidence sécurisée'),
  accessible('ACCESSIBLE', 'Accessible PMR'),
  nearTransport('NEAR_TRANSPORT', 'Proche des transports'),
  petsAllowed('PETS_ALLOWED', 'Animaux acceptés'),
  nonSmoking('NON_SMOKING', 'Non-fumeur'),
  quiet('QUIET', 'Environnement calme');

  const ListingFeature(this.code, this.label);
  final String code;
  final String label;
}

class ListingImage {
  const ListingImage({required this.id, required this.url});

  factory ListingImage.fromJson(Map<String, dynamic> json) => ListingImage(
        id: json['id'].toString(),
        url: json['url'].toString(),
      );

  final String id;

  /// Path on the API server, for example `/api/v1/listings/…/images/…`.
  final String url;
}

class Listing {
  const Listing({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    this.isOwnerVerified = false,
    required this.title,
    required this.description,
    required this.city,
    required this.district,
    this.address,
    this.position,
    required this.price,
    required this.propertyType,
    required this.rentalType,
    required this.bedrooms,
    required this.bathrooms,
    required this.area,
    required this.furnished,
    this.availableFrom,
    this.features = const {},
    required this.status,
    this.images = const [],
    this.isFavorite = false,
    this.isHidden = false,
    this.hiddenReason,
  });

  factory Listing.fromJson(Map<String, dynamic> json) {
    final featureCodes = (json['features'] as List? ?? const []).toSet();
    return Listing(
      id: json['id'].toString(),
      ownerId: json['ownerId'].toString(),
      ownerName: json['ownerName']?.toString() ?? '',
      isOwnerVerified: json['ownerVerified'] == true,
      title: json['title'].toString(),
      description: json['description'].toString(),
      city: json['city'].toString(),
      district: json['district'].toString(),
      address: json['address']?.toString(),
      position: json['latitude'] == null || json['longitude'] == null
          ? null
          : LatLng(
              (json['latitude'] as num).toDouble(),
              (json['longitude'] as num).toDouble(),
            ),
      price: (json['price'] as num).toDouble(),
      propertyType: PropertyType.values
          .firstWhere((type) => type.code == json['propertyType']),
      rentalType: RentalType.values
          .firstWhere((type) => type.code == json['rentalType']),
      bedrooms: (json['bedrooms'] as num).toInt(),
      bathrooms: (json['bathrooms'] as num).toInt(),
      area: (json['area'] as num).toInt(),
      furnished: json['furnished'] == true,
      availableFrom: DateTime.tryParse(json['availableFrom']?.toString() ?? ''),
      features: ListingFeature.values
          .where((feature) => featureCodes.contains(feature.code))
          .toSet(),
      status: ListingStatus.values
          .firstWhere((status) => status.code == json['status']),
      images: (json['images'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ListingImage.fromJson)
          .toList(growable: false),
      isFavorite: json['favorite'] == true,
      isHidden: json['hidden'] == true,
      hiddenReason: json['hiddenReason']?.toString(),
    );
  }

  final String id;
  final String ownerId;
  final String ownerName;

  /// The owner is a semsar whose documents were checked, with a public page.
  final bool isOwnerVerified;
  final String title;
  final String description;
  final String city;
  final String district;

  /// Only sent by the server to the owner of the listing.
  final String? address;

  /// Chosen on the map by the owner, and only sent to them; null for an older listing.
  final LatLng? position;
  final double price;
  final PropertyType propertyType;
  final RentalType rentalType;
  final int bedrooms;
  final int bathrooms;
  final int area;
  final bool furnished;
  final DateTime? availableFrom;
  final Set<ListingFeature> features;
  final ListingStatus status;
  final List<ListingImage> images;
  final bool isFavorite;

  /// Hidden by a moderator; only the owner still receives the listing, with the reason.
  final bool isHidden;
  final String? hiddenReason;

  bool get isPublished => status == ListingStatus.published;

  String get location => '$district, $city';

  String get priceLabel => '${formatPrice(price)} / ${rentalType.priceUnit}';

  String get availabilityLabel {
    final date = availableFrom;
    if (date == null || !date.isAfter(DateTime.now())) {
      return 'Disponible immédiatement';
    }
    return 'Disponible à partir du ${formatDate(date)}';
  }

  Listing withFavorite(bool value) => Listing(
        id: id,
        ownerId: ownerId,
        ownerName: ownerName,
        isOwnerVerified: isOwnerVerified,
        title: title,
        description: description,
        city: city,
        district: district,
        address: address,
        position: position,
        price: price,
        propertyType: propertyType,
        rentalType: rentalType,
        bedrooms: bedrooms,
        bathrooms: bathrooms,
        area: area,
        furnished: furnished,
        availableFrom: availableFrom,
        features: features,
        status: status,
        images: images,
        isFavorite: value,
        isHidden: isHidden,
        hiddenReason: hiddenReason,
      );
}

class ListingPage extends ResultPage<Listing> {
  const ListingPage({
    required List<Listing> listings,
    required super.page,
    required super.total,
    required super.isLast,
  }) : super(items: listings);

  factory ListingPage.fromJson(Map<String, dynamic> json) {
    final result = ResultPage.fromJson(json, Listing.fromJson);
    return ListingPage(
      listings: result.items,
      page: result.page,
      total: result.total,
      isLast: result.isLast,
    );
  }

  List<Listing> get listings => items;
}

/// What the owner types in the form; the status and the photos are managed separately.
class ListingDraft {
  const ListingDraft({
    required this.title,
    required this.description,
    required this.city,
    required this.district,
    required this.address,
    required this.position,
    required this.price,
    required this.propertyType,
    required this.rentalType,
    required this.bedrooms,
    required this.bathrooms,
    required this.area,
    required this.furnished,
    required this.availableFrom,
    required this.features,
  });

  final String title;
  final String description;
  final String city;
  final String district;
  final String address;
  final LatLng position;
  final double price;
  final PropertyType propertyType;
  final RentalType rentalType;
  final int bedrooms;
  final int bathrooms;
  final int area;
  final bool furnished;
  final DateTime? availableFrom;
  final Set<ListingFeature> features;

  Map<String, dynamic> toJson() => {
        'title': title.trim(),
        'description': description.trim(),
        'city': city.trim(),
        'district': district.trim(),
        'address': address.trim(),
        // The exact building does not even leave the phone.
        'latitude': double.parse(position.latitude.toStringAsFixed(3)),
        'longitude': double.parse(position.longitude.toStringAsFixed(3)),
        'price': price,
        'propertyType': propertyType.code,
        'rentalType': rentalType.code,
        'bedrooms': bedrooms,
        'bathrooms': bathrooms,
        'area': area,
        'furnished': furnished,
        'availableFrom':
            availableFrom == null ? null : toIsoDate(availableFrom!),
        'features': features.map((feature) => feature.code).toList(),
      };
}

/// `4500.0` becomes `4 500 DH`, with non-breaking spaces.
String formatPrice(double price) {
  final hasCents = price != price.roundToDouble();
  final parts = price.toStringAsFixed(hasCents ? 2 : 0).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '\u00A0',
  );
  return '$whole${hasCents ? ',${parts.last}' : ''}\u00A0DH';
}

String formatDate(DateTime date) =>
    '${_twoDigits(date.day)}/${_twoDigits(date.month)}/${date.year}';

String toIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${_twoDigits(date.month)}-${_twoDigits(date.day)}';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

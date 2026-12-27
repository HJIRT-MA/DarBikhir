import 'dart:convert';
import 'dart:typed_data';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/listings/data/listing_repository.dart';
import 'package:darbikhir_front/features/listings/models/listing.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';

UserProfile testProfile({List<String> roles = const ['USER']}) => UserProfile(
      id: '11111111-1111-1111-1111-111111111111',
      keycloakId: 'kc-1',
      fullName: 'Amina El Fassi',
      email: 'amina@darbikhir.ma',
      status: 'ACTIVE',
      roles: roles,
    );

Listing testListing({
  String id = 'listing-1',
  String ownerId = 'someone-else',
  String title = 'Appartement à Maârif',
  ListingStatus status = ListingStatus.published,
  List<ListingImage> images = const [],
}) =>
    Listing(
      id: id,
      ownerId: ownerId,
      ownerName: 'Salma Idrissi',
      title: title,
      description: 'Proche du tramway et des commerces.',
      city: 'Casablanca',
      district: 'Maârif',
      price: 4500,
      propertyType: PropertyType.apartment,
      rentalType: RentalType.longTerm,
      bedrooms: 2,
      bathrooms: 1,
      area: 80,
      furnished: false,
      features: const {ListingFeature.wifi},
      status: status,
      images: images,
    );

class FakeAuthService implements AuthService {
  @override
  Future<TokenBundle?> completePendingAuth() async => null;

  @override
  Future<TokenBundle> login() => throw UnimplementedError();

  @override
  Future<void> logout({String? idToken}) async {}

  @override
  Future<TokenBundle> refresh(String refreshToken) =>
      throw UnimplementedError();

  @override
  Future<TokenBundle> register() => throw UnimplementedError();
}

class InMemoryTokenStorage implements TokenStorage {
  TokenBundle? _bundle;

  @override
  Future<void> clearTokens() async {
    _bundle = null;
  }

  @override
  Future<TokenBundle?> readTokens() async => _bundle;

  @override
  Future<void> saveTokens(TokenBundle tokens) async {
    _bundle = tokens;
  }
}

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository({this.profile})
      : super(
          authService: FakeAuthService(),
          tokenStorage: InMemoryTokenStorage(),
          apiClientProvider: () =>
              throw StateError('ApiClient not used in widget tests'),
        );

  UserProfile? profile;

  @override
  Future<UserProfile?> restoreSession() async => profile;

  @override
  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
    String? city,
  }) async {
    final current = profile!;
    return profile = UserProfile(
      id: current.id,
      keycloakId: current.keycloakId,
      fullName: fullName.trim(),
      email: current.email,
      phone: phone?.trim().isNotEmpty == true ? phone!.trim() : null,
      city: city?.trim().isNotEmpty == true ? city!.trim() : null,
      status: current.status,
      roles: current.roles,
    );
  }

  @override
  Future<UserProfile> becomeOwner() async =>
      profile = testProfile(roles: [...profile!.roles, 'OWNER']);
}

/// Keeps the listings in memory and applies the rules that the screens rely on.
class FakeListingRepository implements ListingRepository {
  FakeListingRepository([List<Listing> listings = const []])
      : listings = [...listings];

  final List<Listing> listings;
  final List<ListingFilter> searches = [];
  ListingDraft? lastDraft;
  bool isOffline = false;

  Listing _find(String id) =>
      listings.firstWhere((listing) => listing.id == id);

  Listing _store(Listing updated) {
    listings.removeWhere((listing) => listing.id == updated.id);
    listings.add(updated);
    return updated;
  }

  ListingPage _page(Iterable<Listing> content) => ListingPage(
        listings: content.toList(),
        page: 0,
        total: content.length,
        isLast: true,
      );

  @override
  Future<ListingPage> search(ListingFilter filter, {int page = 0}) async {
    searches.add(filter);
    if (isOffline) {
      throw AppException.network();
    }
    return _page(
      listings.where(
        (listing) =>
            listing.isPublished &&
            (filter.propertyType == null ||
                listing.propertyType == filter.propertyType),
      ),
    );
  }

  @override
  Future<ListingPage> fetchMine({int page = 0}) async => _page(listings);

  @override
  Future<ListingPage> fetchFavorites({int page = 0}) async =>
      _page(listings.where((listing) => listing.isFavorite));

  @override
  Future<Listing> fetch(String id) async => _find(id);

  @override
  Future<Listing> create(ListingDraft draft) async {
    lastDraft = draft;
    return _store(
      testListing(
        id: 'created',
        ownerId: testProfile().id,
        title: draft.title,
        status: ListingStatus.draft,
      ),
    );
  }

  @override
  Future<Listing> update(String id, ListingDraft draft) async {
    lastDraft = draft;
    return _find(id);
  }

  @override
  Future<Listing> publish(String id) async =>
      _withStatus(id, ListingStatus.published);

  @override
  Future<Listing> archive(String id) async =>
      _withStatus(id, ListingStatus.archived);

  Listing _withStatus(String id, ListingStatus status) {
    final current = _find(id);
    return _store(
      testListing(
        id: id,
        ownerId: current.ownerId,
        title: current.title,
        status: status,
        images: current.images,
      ),
    );
  }

  @override
  Future<Listing> addPhoto(String id, Uint8List bytes, String filename) async {
    final current = _find(id);
    return _store(
      testListing(
        id: id,
        ownerId: current.ownerId,
        title: current.title,
        status: current.status,
        images: [
          ...current.images,
          ListingImage(id: filename, url: '/photos/$filename'),
        ],
      ),
    );
  }

  @override
  Future<Listing> removePhoto(String id, String imageId) =>
      throw UnimplementedError();

  @override
  Future<void> setFavorite(String id, {required bool favorite}) async {
    _store(_find(id).withFavorite(favorite));
  }

  @override
  String publicPhotoUrl(ListingImage image) => 'http://localhost${image.url}';

  @override
  Future<Uint8List> fetchPrivatePhoto(ListingImage image) async =>
      transparentPng;
}

final Uint8List transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

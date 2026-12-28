import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/listings/data/listing_repository.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';

import 'fakes.dart';
import 'scripted_api.dart';

ListingRepository _repositoryWith(ScriptedAdapter adapter) =>
    ListingRepository(apiClient: apiClientWith(adapter));

const _listingJson = {
  'id': 'abc',
  'ownerId': 'owner',
  'ownerName': 'Salma',
  'title': 'Chambre calme',
  'description': 'Près de la médina',
  'city': 'Fès',
  'district': 'Médina',
  'price': 1500,
  'propertyType': 'ROOM',
  'rentalType': 'COLOCATION',
  'bedrooms': 1,
  'bathrooms': 1,
  'area': 14,
  'furnished': true,
  'features': <String>[],
  'status': 'DRAFT',
  'images': <Object>[],
  'favorite': false,
};

void main() {
  test('search reads one page of results', () async {
    final adapter = ScriptedAdapter([200], {
      'content': [_listingJson],
      'page': 1,
      'size': 20,
      'totalElements': 21,
      'totalPages': 2,
      'last': true,
    });

    final page = await _repositoryWith(adapter)
        .search(const ListingFilter(query: 'fès'), page: 1);

    expect(adapter.requests.single.uri.path, '/api/v1/listings');
    expect(adapter.requests.single.uri.queryParameters,
        {'q': 'fès', 'sort': 'NEWEST', 'page': '1'});
    expect(page.listings.single.title, 'Chambre calme');
    expect(page.total, 21);
    expect(page.isLast, isTrue);
  });

  test('only a request with a body has a time limit to send it', () async {
    final adapter = ScriptedAdapter([200, 200], _listingJson);
    final api = apiClientWith(adapter);

    await api.getJson('/api/v1/listings/abc');
    await api.putJson('/api/v1/listings/abc', const {'price': 1600});

    expect(adapter.requests.first.sendTimeout, isNull);
    expect(adapter.requests.last.sendTimeout, const Duration(seconds: 10));
  });

  test('a photo upload is sent again after the token was renewed', () async {
    final adapter = ScriptedAdapter([401, 201], _listingJson);

    await _repositoryWith(adapter)
        .addPhoto('abc', transparentPng, 'salon.png');

    expect(adapter.requests, hasLength(2));
    expect(adapter.contentTypes, everyElement(startsWith('multipart/form-data')));
    expect(adapter.requests.last.headers['Authorization'], 'Bearer new-token');
  });

  test('favorites use PUT and DELETE without a response body', () async {
    final adapter = ScriptedAdapter([204, 204], null);
    final repository = _repositoryWith(adapter);

    await repository.setFavorite('abc', favorite: true);
    await repository.setFavorite('abc', favorite: false);

    expect(adapter.requests.map((request) => request.method), ['PUT', 'DELETE']);
    expect(adapter.requests.first.uri.path, '/api/v1/listings/abc/favorite');
  });

  test('a listing that disappeared is reported as not found', () async {
    final repository = _repositoryWith(ScriptedAdapter([404], const {}));

    await expectLater(
      repository.fetch('abc'),
      throwsA(
        isA<AppException>()
            .having((e) => e.type, 'type', AppErrorType.notFound),
      ),
    );
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/config/app_config.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/core/network/api_client.dart';
import 'package:darbikhir_front/features/listings/data/listing_repository.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';

import 'fakes.dart';

/// Answers with the given status codes, in order, and records the requests.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this._statusCodes, this._body);

  final List<int> _statusCodes;
  final Object? _body;
  final List<RequestOptions> requests = [];
  final List<String> contentTypes = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final statusCode = _statusCodes[requests.length];
    requests.add(options);
    contentTypes.add('${options.headers[Headers.contentTypeHeader]}');
    await requestStream?.drain<void>();
    return ResponseBody.fromString(
      _body == null ? '' : jsonEncode(_body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

ListingRepository _repositoryWith(HttpClientAdapter adapter) {
  const baseUrl = 'http://localhost:8081';
  return ListingRepository(
    apiClient: ApiClient(
      config: const AppConfig(
        keycloakIssuer: 'http://localhost:8080/realms/darbikhir',
        keycloakClientId: 'darbikhir-mobile',
        keycloakRedirectUri: 'com.darbikhir.app://login-callback',
        keycloakPostLogoutRedirectUri: 'com.darbikhir.app://logout-callback',
        apiBaseUrl: baseUrl,
      ),
      tokenStorage: InMemoryTokenStorage(),
      onRefreshToken: () async => 'new-token',
      dio: Dio(
        BaseOptions(
          baseUrl: baseUrl,
          headers: const {'Content-Type': 'application/json'},
        ),
      )..httpClientAdapter = adapter,
    ),
  );
}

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
    final adapter = _ScriptedAdapter([200], {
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

  test('a photo upload is sent again after the token was renewed', () async {
    final adapter = _ScriptedAdapter([401, 201], _listingJson);

    await _repositoryWith(adapter)
        .addPhoto('abc', transparentPng, 'salon.png');

    expect(adapter.requests, hasLength(2));
    expect(adapter.contentTypes, everyElement(startsWith('multipart/form-data')));
    expect(adapter.requests.last.headers['Authorization'], 'Bearer new-token');
  });

  test('favorites use PUT and DELETE without a response body', () async {
    final adapter = _ScriptedAdapter([204, 204], null);
    final repository = _repositoryWith(adapter);

    await repository.setFavorite('abc', favorite: true);
    await repository.setFavorite('abc', favorite: false);

    expect(adapter.requests.map((request) => request.method), ['PUT', 'DELETE']);
    expect(adapter.requests.first.uri.path, '/api/v1/listings/abc/favorite');
  });

  test('a listing that disappeared is reported as not found', () async {
    final repository = _repositoryWith(_ScriptedAdapter([404], const {}));

    await expectLater(
      repository.fetch('abc'),
      throwsA(
        isA<AppException>()
            .having((e) => e.type, 'type', AppErrorType.notFound),
      ),
    );
  });
}

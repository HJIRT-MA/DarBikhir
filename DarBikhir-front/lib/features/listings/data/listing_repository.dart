import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';

class ListingRepository {
  ListingRepository({required this._apiClient});

  static const _path = '/api/v1/listings';

  final ApiClient _apiClient;

  Future<ListingPage> search(ListingFilter filter, {int page = 0}) =>
      _fetchPage(_path, page, filter.toQueryParameters());

  Future<ListingPage> fetchMine({int page = 0}) =>
      _fetchPage('$_path/mine', page);

  Future<ListingPage> fetchFavorites({int page = 0}) =>
      _fetchPage('$_path/favorites', page);

  Future<Listing> fetch(String id) async =>
      Listing.fromJson(await _apiClient.getJson('$_path/$id'));

  Future<Listing> create(ListingDraft draft) async =>
      Listing.fromJson(await _apiClient.postJson(_path, draft.toJson()));

  Future<Listing> update(String id, ListingDraft draft) async =>
      Listing.fromJson(await _apiClient.putJson('$_path/$id', draft.toJson()));

  Future<Listing> publish(String id) async =>
      Listing.fromJson(await _apiClient.postJson('$_path/$id/publish'));

  Future<Listing> archive(String id) async =>
      Listing.fromJson(await _apiClient.postJson('$_path/$id/archive'));

  Future<Listing> addPhoto(String id, Uint8List bytes, String filename) async =>
      Listing.fromJson(
        await _apiClient.uploadFile('$_path/$id/images', bytes, filename),
      );

  Future<Listing> removePhoto(String id, String imageId) async =>
      Listing.fromJson(
        await _apiClient.deleteJson('$_path/$id/images/$imageId'),
      );

  Future<void> setFavorite(String id, {required bool favorite}) =>
      _apiClient.sendWithoutBody(favorite ? 'PUT' : 'DELETE', '$_path/$id/favorite');

  /// Address of a photo that everyone can see.
  String publicPhotoUrl(ListingImage image) => _apiClient.absoluteUrl(image.url);

  /// Photos of drafts and archives need the token of their owner.
  Future<Uint8List> fetchPrivatePhoto(ListingImage image) =>
      _apiClient.getBytes(image.url);

  Future<ListingPage> _fetchPage(
    String path,
    int page, [
    Map<String, dynamic> query = const {},
  ]) async =>
      ListingPage.fromJson(
        await _apiClient.getJson(path, query: {...query, 'page': page}),
      );
}

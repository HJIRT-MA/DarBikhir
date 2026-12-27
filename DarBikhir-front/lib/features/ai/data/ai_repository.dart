import '../../../core/network/api_client.dart';
import '../../listings/models/listing.dart';
import '../models/ai_search.dart';

class AiRepository {
  AiRepository({required this._apiClient});

  static const _aiSearchPath = '/api/v1/ai/search';
  static const _listingsPath = '/api/v1/listings';

  final ApiClient _apiClient;

  Future<AiSearchResult> search(String query, {int page = 0}) async =>
      AiSearchResult.fromJson(
        await _apiClient.postJson(
          _aiSearchPath,
          {'query': query, 'page': page},
        ),
      );

  /// Runs the standard J2 listing search when the member removes a chip or loads another page.
  Future<ListingPage> searchWithCriteria(
    AiCriteria criteria, {
    int page = 0,
  }) async =>
      ListingPage.fromJson(
        await _apiClient.getJson(
          _listingsPath,
          query: {...criteria.toQueryParameters(), 'page': page},
        ),
      );
}

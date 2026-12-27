import '../../../core/network/api_client.dart';
import '../../../shared/paging/result_page.dart';
import '../models/deal.dart';

class DealRepository {
  DealRepository({required this._apiClient});

  static const _conversations = '/api/v1/conversations';

  final ApiClient _apiClient;

  Future<ResultPage<Conversation>> fetchConversations({
    String? listingId,
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(
          _conversations,
          query: {'page': page, 'listingId': ?listingId},
        ),
        Conversation.fromJson,
      );

  /// Writes to the owner of a listing. Returns the id of the conversation.
  Future<String> contact(String listingId, String message) async {
    final json = await _apiClient.postJson(
      _conversations,
      {'listingId': listingId, 'message': message},
    );
    return json['id'] as String;
  }

  /// With [after], only the messages that follow this number.
  Future<ConversationThread> fetchThread(String id, {int? after}) async =>
      ConversationThread.fromJson(
        await _apiClient.getJson(
          '$_conversations/$id/thread',
          query: {'after': ?after},
        ),
      );

  Future<MessagePage> fetchOlderMessages(
    String id, {
    required int before,
  }) async =>
      MessagePage.fromJson(
        await _apiClient.getJson(
          '$_conversations/$id/messages',
          query: {'before': before},
        ),
      );

  Future<void> send(String id, String body) =>
      _apiClient.postJson('$_conversations/$id/messages', {'body': body});

  Future<void> markRead(String id, int number) => _apiClient
      .sendWithoutBody('PUT', '$_conversations/$id/read', {'number': number});

  Future<void> setBlocked(String id, {required bool blocked}) =>
      _apiClient.sendWithoutBody(
        blocked ? 'PUT' : 'DELETE',
        '$_conversations/$id/block',
      );

  Future<void> proposeOffer(String id, OfferDraft draft) =>
      _apiClient.postJson('$_conversations/$id/offers', draft.toJson());

  Future<void> counterOffer(String id, String offerId, OfferDraft draft) =>
      _apiClient.postJson(
        '$_conversations/$id/offers/$offerId/counter',
        draft.toJson(),
      );

  Future<void> answerOffer(String id, String offerId, OfferAnswer answer) =>
      _apiClient.postJson('$_conversations/$id/offers/$offerId/${answer.path}');

  Future<void> proposeVisit(String id, DateTime scheduledAt) =>
      _apiClient.postJson(
        '$_conversations/$id/visits',
        {'scheduledAt': scheduledAt.toUtc().toIso8601String()},
      );

  Future<void> confirmVisit(String id, String visitId) =>
      _apiClient.postJson('$_conversations/$id/visits/$visitId/confirm');

  Future<void> cancelVisit(String id, String visitId) =>
      _apiClient.postJson('$_conversations/$id/visits/$visitId/cancel');
}

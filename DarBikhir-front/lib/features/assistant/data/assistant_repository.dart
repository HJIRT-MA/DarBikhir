import 'package:dio/dio.dart' show CancelToken;

import '../../../core/network/api_client.dart';
import '../models/assistant.dart';

class AssistantRepository {
  AssistantRepository({required this._apiClient});

  static const _path = '/api/v1/chat';

  final ApiClient _apiClient;

  /// Without [conversationId], a new conversation starts.
  ///
  /// [isSuggested] is for the buttons of the app: their French does not change the language of the answers.
  Stream<AssistantEvent> ask(
    String text, {
    String? conversationId,
    bool isSuggested = false,
    CancelToken? cancelToken,
  }) =>
      _apiClient
          .postForEvents(
            '$_path/messages',
            {
              'conversationId': ?conversationId,
              'text': text,
              'suggested': isSuggested,
            },
            cancelToken: cancelToken,
          )
          .map((event) => AssistantEvent.fromJson(event.name, event.data))
          .where((event) => event != null)
          .cast<AssistantEvent>();

  /// Returns the conversation with the owner when a message was sent.
  Future<String?> decide(
    String conversationId,
    String confirmationId, {
    required bool isAccepted,
    String? message,
  }) async {
    final answer = await _apiClient.postJson(
      '$_path/conversations/$conversationId/confirmations/$confirmationId',
      {'accepted': isAccepted, 'message': ?message},
    );
    return answer['dealConversationId'] as String?;
  }

  Future<void> forget(String conversationId) => _apiClient.sendWithoutBody(
        'DELETE',
        '$_path/conversations/$conversationId',
      );
}

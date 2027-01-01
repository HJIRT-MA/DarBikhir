import 'package:dio/dio.dart' show CancelToken;

import '../../../core/network/api_client.dart';
import '../models/dar_ai.dart';

class DarAiRepository {
  DarAiRepository({required this._apiClient});

  static const _path = '/api/v1/chat';

  final ApiClient _apiClient;

  /// Without [conversationId], a new conversation starts.
  ///
  /// [isSuggested] is for the buttons of the app: their French does not change the language of the answers.
  Stream<DarAiEvent> ask(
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
          .map((event) => DarAiEvent.fromJson(event.name, event.data))
          .where((event) => event != null)
          .cast<DarAiEvent>();

  Future<DarAiOutcome> decide(
    String conversationId,
    String confirmationId, {
    required bool isAccepted,
  }) async =>
      DarAiOutcome.fromJson(
        await _apiClient.postJson(
          _confirmation(conversationId, confirmationId),
          {'accepted': isAccepted},
        ),
      );

  /// Other details, by name of field. The new card replaces the old one, unless a value is refused.
  Future<({ConfirmationPart? card, Map<String, String> problems})> edit(
    String conversationId,
    String confirmationId,
    Map<String, String> values,
  ) async {
    final answer = await _apiClient.putJson(
      _confirmation(conversationId, confirmationId),
      {'values': values},
    );
    final card = answer['confirmation'] as Map<String, dynamic>?;
    return (
      card: card == null ? null : ConfirmationPart.fromJson(card),
      problems: (answer['problems'] as Map? ?? const {}).cast<String, String>(),
    );
  }

  static String _confirmation(String conversationId, String confirmationId) =>
      '$_path/conversations/$conversationId/confirmations/$confirmationId';

  Future<void> forget(String conversationId) => _apiClient.sendWithoutBody(
        'DELETE',
        '$_path/conversations/$conversationId',
      );
}

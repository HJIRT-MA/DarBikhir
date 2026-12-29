import '../../../core/network/api_client.dart';
import '../../../shared/paging/result_page.dart';
import '../models/hidden_content.dart';
import '../models/report.dart';

class ModerationRepository {
  /// For administrators: the contents of the whole platform.
  ModerationRepository({required ApiClient apiClient})
      : this._(
          apiClient,
          '/api/v1/admin/reports',
          '/api/v1/admin/hidden-contents',
        );

  ModerationRepository._(this._apiClient, this._queue, this._hidden);

  final ApiClient _apiClient;
  final String _queue;
  final String _hidden;

  /// For the moderators of a community: only its contents.
  ModerationRepository ofCommunity(String slug) => ModerationRepository._(
        _apiClient,
        '/api/v1/communities/$slug/reports',
        '/api/v1/communities/$slug/removed',
      );

  Future<void> report({
    required ReportTargetType targetType,
    required String targetId,
    required ReportReason reason,
    required String details,
  }) =>
      _apiClient.postJson('/api/v1/reports', {
        'targetType': targetType.code,
        'targetId': targetId,
        'reason': reason.code,
        'details': details,
      });

  Future<ResultPage<Report>> fetchOpenReports({int page = 0}) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(_queue, query: {'page': page}),
        Report.fromJson,
      );

  /// Settles every open report about the same content.
  Future<void> decide(
    String reportId, {
    required bool hide,
    required String note,
  }) =>
      _apiClient.postJson('$_queue/$reportId/decision', {
        'action': hide ? 'HIDE' : 'DISMISS',
        'note': note,
      });

  Future<ResultPage<HiddenContent>> fetchHidden(
    ReportTargetType type, {
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient
            .getJson('$_hidden/${type.code}', query: {'page': page}),
        HiddenContent.fromJson,
      );

  Future<void> restore(ReportTargetType type, String id) =>
      _apiClient.sendWithoutBody('POST', '$_hidden/${type.code}/$id/restore');
}

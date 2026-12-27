import '../../../core/network/api_client.dart';
import '../../../shared/paging/result_page.dart';
import '../models/app_notification.dart';

class NotificationRepository {
  NotificationRepository({required this._apiClient});

  static const _notifications = '/api/v1/notifications';

  final ApiClient _apiClient;

  Future<ResultPage<AppNotification>> fetchPage({int page = 0}) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(_notifications, query: {'page': page}),
        AppNotification.fromJson,
      );

  Future<int> countUnread() async {
    final json = await _apiClient.getJson('$_notifications/unread-count');
    return (json['count'] as num).toInt();
  }

  Future<void> markRead(String id) =>
      _apiClient.sendWithoutBody('PUT', '$_notifications/$id/read');

  Future<void> markAllRead() =>
      _apiClient.sendWithoutBody('PUT', '$_notifications/read-all');
}

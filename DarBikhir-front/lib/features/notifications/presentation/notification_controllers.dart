import 'package:flutter/foundation.dart';

import '../../../shared/paging/paged_list_controller.dart';
import '../../../shared/paging/result_page.dart';
import '../../../shared/periodic_refresh.dart';
import '../data/notification_repository.dart';
import '../models/app_notification.dart';

class NotificationListController extends PagedListController<AppNotification> {
  NotificationListController({required this._repository});

  final NotificationRepository _repository;

  void showAllRead() => replaceAll((notification) => notification.asRead());

  @override
  Future<ResultPage<AppNotification>> fetchPage(int page) =>
      _repository.fetchPage(page: page);

  @override
  String idOf(AppNotification item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger vos notifications.';
}

/// The number shown on the badge, refreshed while a member is signed in.
class UnreadCountController extends ChangeNotifier {
  UnreadCountController({required this._repository});

  final NotificationRepository _repository;
  late final _periodicRefresh =
      PeriodicRefresh(interval: const Duration(seconds: 30), onTick: refresh);
  int _count = 0;
  int _requestId = 0;
  bool _isSignedIn = false;
  bool _isDisposed = false;

  int get count => _count;

  void onSessionChanged({required bool isSignedIn}) {
    _isSignedIn = isSignedIn;
    _requestId++;
    _show(0);
    if (isSignedIn) {
      _periodicRefresh.start();
      refresh();
    } else {
      _periodicRefresh.stop();
    }
  }

  Future<void> refresh() async {
    if (!_isSignedIn || _isDisposed) return;
    final requestId = ++_requestId;
    try {
      final count = await _repository.countUnread();
      if (requestId == _requestId) {
        _show(count);
      }
    } catch (_) {
      // The badge keeps its last value; the next refresh tries again.
    }
  }

  void _show(int count) {
    if (_count != count && !_isDisposed) {
      _count = count;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _periodicRefresh.stop();
    super.dispose();
  }
}

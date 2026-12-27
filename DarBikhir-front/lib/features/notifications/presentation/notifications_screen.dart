import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/notification_repository.dart';
import '../models/app_notification.dart';
import 'notification_controllers.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.repository,
    required this.unreadController,
  });

  final NotificationRepository repository;
  final UnreadCountController unreadController;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final _controller =
      NotificationListController(repository: widget.repository);

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Returns true when the server accepted the change.
  Future<bool> _save(Future<void> Function() change) async {
    String? error;
    try {
      await change();
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    await widget.unreadController.refresh();
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
    return error == null && mounted;
  }

  Future<void> _markAllRead() async {
    if (await _save(widget.repository.markAllRead)) {
      _controller.showAllRead();
    }
  }

  Future<void> _open(AppNotification notification) async {
    final target = switch (notification) {
      AppNotification(:final conversationId?) =>
        AppRoutes.conversation(conversationId),
      AppNotification(:final postId?) => AppRoutes.post(postId),
      AppNotification(:final listingId?) => AppRoutes.listing(listingId),
      _ when notification.isAboutVerification => AppRoutes.semsarApplication,
      _ => null,
    };
    if (!notification.isRead &&
        await _save(() => widget.repository.markRead(notification.id))) {
      _controller.replace(notification.asRead());
    }
    if (target == null || !mounted) return;
    await context.push(target);
    // Opening a conversation also marks its other notifications as read.
    if (mounted) {
      await _controller.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Notifications'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.explore,
            tooltip: 'Explorer les annonces',
          ),
          actions: [
            IconButton(
              onPressed: _markAllRead,
              tooltip: 'Tout marquer comme lu',
              icon: const Icon(Icons.done_all_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: PagedListView<AppNotification>(
            controller: _controller,
            moreLabel: 'Afficher plus de notifications',
            emptyState: const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Aucune notification',
              message:
                  'Vos messages, offres et visites apparaîtront ici.',
            ),
            itemBuilder: (context, notification) => _NotificationTile(
              notification: notification,
              onTap: () => _open(notification),
            ),
          ),
        ),
      );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final listingTitle = notification.listingTitle;
    final date = formatDate(notification.createdAt);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        title: Text(
          notification.text,
          style: TextStyle(
            fontWeight:
                notification.isRead ? FontWeight.normal : FontWeight.w700,
          ),
        ),
        subtitle: Text(listingTitle == null ? date : '$listingTitle · $date'),
        trailing: notification.isRead
            ? null
            : const Badge(backgroundColor: DarBikhirColors.primaryGreen),
      ),
    );
  }
}

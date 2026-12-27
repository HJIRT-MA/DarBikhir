import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/deal_repository.dart';
import '../models/deal.dart';
import 'deal_controllers.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, required this.repository});

  final DealRepository repository;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  late final _controller =
      ConversationListController(repository: widget.repository);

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

  Future<void> _open(Conversation conversation) async {
    await context.push(AppRoutes.conversation(conversation.id));
    if (mounted) {
      await _controller.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Messages'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.explore,
            tooltip: 'Explorer les annonces',
          ),
        ),
        body: SafeArea(
          child: PagedListView<Conversation>(
            controller: _controller,
            moreLabel: 'Afficher plus de conversations',
            emptyState: const EmptyState(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Aucune conversation',
              message: 'Contactez l’auteur d’une annonce pour commencer.',
            ),
            itemBuilder: (context, conversation) => _ConversationTile(
              conversation: conversation,
              onTap: () => _open(conversation),
            ),
          ),
        ),
      );
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.onTap});

  final Conversation conversation;
  final VoidCallback onTap;

  String _preview() {
    final message = conversation.lastMessage;
    if (message == null) return '';
    final body = message.body ?? 'Message masqué';
    return message.isMine ? 'Vous : $body' : body;
  }

  @override
  Widget build(BuildContext context) {
    final weight =
        conversation.hasNews ? FontWeight.w700 : FontWeight.normal;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        title: Text(
          conversation.otherLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: weight),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              conversation.listingLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: DarBikhirColors.primaryGreen),
            ),
            Text(
              _preview(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: weight),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(formatDate(conversation.lastActivityAt)),
            if (conversation.unreadCount > 0)
              Badge(
                label: Text('${conversation.unreadCount}'),
                backgroundColor: DarBikhirColors.primaryGreen,
              )
            else if (conversation.hasNews)
              const Badge(backgroundColor: DarBikhirColors.primaryGreen),
          ],
        ),
      ),
    );
  }
}

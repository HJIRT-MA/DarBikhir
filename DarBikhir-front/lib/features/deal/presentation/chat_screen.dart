import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/periodic_refresh.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/error_message.dart';
import '../../listings/models/listing.dart' show formatPrice;
import '../../notifications/presentation/notification_controllers.dart';
import '../data/deal_repository.dart';
import '../models/deal.dart';
import 'deal_controllers.dart';
import 'offer_dialog.dart';
import 'widgets/thread_entries.dart';

/// A conversation, with its offers and visits among the messages.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.repository,
    required this.unreadController,
  });

  final String conversationId;
  final DealRepository repository;
  final UnreadCountController unreadController;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _maxContentWidth = 720.0;

  late final _controller = ChatController(
    repository: widget.repository,
    conversationId: widget.conversationId,
    onRead: widget.unreadController.refresh,
  );
  late final _periodicRefresh =
      PeriodicRefresh(interval: const Duration(seconds: 4), onTick: _onTick);
  final _textController = TextEditingController();

  /// Shown above the text field: a snack bar would cover it.
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _controller.refresh();
    _periodicRefresh.start();
  }

  @override
  void dispose() {
    _periodicRefresh.stop();
    _controller.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _onTick() {
    // Under another screen, new messages must not be marked as read.
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      _controller.refreshIfIdle();
    }
  }

  /// Returns true when the action succeeded.
  Future<bool> _run(Future<String?> action) async {
    _showError(null);
    final error = await action;
    if (error != null && mounted) {
      _showError(error);
    }
    return error == null;
  }

  void _showError(String? message) => setState(() => _actionError = message);

  Future<void> _send() async {
    final text = _textController.text;
    if (text.trim().isEmpty || _controller.isBusy) return;
    if (await _run(_controller.send(text.trim())) &&
        mounted &&
        _textController.text == text) {
      _textController.clear();
    }
  }

  Future<void> _answer(Offer offer, OfferAnswer answer) async {
    final priceUnit = _controller.conversation!.rentalType.priceUnit;
    final amount = '${formatPrice(offer.amount)} / $priceUnit';
    final confirmed = await switch (answer) {
      OfferAnswer.accept => confirmAction(
          context,
          title: 'Accepter $amount ?',
          message: leaseReminder,
          action: 'Accepter l’offre',
        ),
      OfferAnswer.refuse => confirmAction(
          context,
          title: 'Refuser cette offre ?',
          message: 'L’offre de $amount sera refusée définitivement.',
          action: 'Refuser l’offre',
        ),
      OfferAnswer.cancel => Future.value(true),
    };
    if (confirmed && mounted) {
      await _run(_controller.answerOffer(offer, answer));
    }
  }

  Future<void> _propose({Offer? previous}) async {
    final draft = await askForOffer(
      context,
      title: previous == null ? 'Proposer une offre' : 'Faire une contre-offre',
      priceUnit: _controller.conversation!.rentalType.priceUnit,
      previous: previous,
    );
    if (draft == null || !mounted) return;
    await _run(
      previous == null
          ? _controller.proposeOffer(draft)
          : _controller.counterOffer(previous, draft),
    );
  }

  Future<void> _proposeVisit() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      helpText: 'Date de la visite',
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 364)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      helpText: 'Heure de la visite',
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time == null || !mounted) return;
    final scheduledAt =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!scheduledAt.isAfter(DateTime.now())) {
      _showError('Choisissez une heure à venir.');
      return;
    }
    await _run(_controller.proposeVisit(scheduledAt));
  }

  Future<void> _cancelVisit(Visit visit) async {
    final confirmed = await confirmAction(
      context,
      title: 'Annuler cette visite ?',
      message: 'Visite du ${formatDateTime(visit.scheduledAt)}.',
      action: 'Confirmer l’annulation',
    );
    if (confirmed && mounted) {
      await _run(_controller.cancelVisit(visit));
    }
  }

  Future<void> _block() async {
    final confirmed = await confirmAction(
      context,
      title: 'Bloquer ce membre ?',
      message:
          'Vous ne pourrez plus échanger de messages, d’offres ni de visites, '
          'dans aucune conversation. L’historique reste lisible.',
      action: 'Bloquer',
    );
    if (confirmed && mounted) {
      await _run(_controller.setBlocked(true));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final conversation = _controller.conversation;
          final error = _controller.loadError;
          final actionError = _actionError;
          return Scaffold(
            appBar: AppBar(
              title: Text(conversation?.otherLabel ?? 'Conversation'),
              leading: backOrHomeButton(
                context,
                route: AppRoutes.messages,
                tooltip: 'Mes messages',
              ),
              actions: [
                if (conversation != null && !conversation.isBlockedByMe)
                  IconButton(
                    onPressed: _controller.isBusy ? null : _block,
                    tooltip: 'Bloquer ce membre',
                    icon: const Icon(Icons.block_rounded),
                  ),
              ],
            ),
            body: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: _maxContentWidth),
                  child: Column(
                    children: [
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: ErrorMessage(message: error),
                        ),
                      if (conversation != null) ...[
                        _ListingBanner(conversation: conversation),
                        Expanded(child: _buildThread(conversation)),
                        if (actionError != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                            child: ErrorMessage(
                              message: actionError,
                              onDismiss: () => _showError(null),
                            ),
                          ),
                        _buildFooter(conversation),
                      ] else if (error == null)
                        const Expanded(
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _buildThread(Conversation conversation) {
    final entries = _controller.entries;
    final isBusy = _controller.isBusy;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(14),
      itemCount: entries.length + (_controller.hasOlder ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return TextButton(
            onPressed: _controller.isLoadingOlder
                ? null
                : () => _run(_controller.loadOlder()),
            child: const Text('Afficher les messages précédents'),
          );
        }
        final entry = entries[index];
        final key = ValueKey(entry.id);
        return switch (entry) {
          Message() => MessageBubble(key: key, message: entry),
          Offer() => OfferCard(
              key: key,
              offer: entry,
              priceUnit: conversation.rentalType.priceUnit,
              canAgree: conversation.canPropose,
              onAnswer: isBusy ? null : (answer) => _answer(entry, answer),
              onCounter: isBusy ? null : () => _propose(previous: entry),
            ),
          Visit() => VisitCard(
              key: key,
              visit: entry,
              canConfirm: conversation.canPropose,
              onConfirm: isBusy
                  ? null
                  : () => _run(_controller.confirmVisit(entry)),
              onCancel: isBusy ? null : () => _cancelVisit(entry),
            ),
        };
      },
    );
  }

  Widget _buildFooter(Conversation conversation) {
    if (!conversation.canWrite) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(
              conversation.isBlockedByMe
                  ? 'Vous avez bloqué ce membre.'
                  : 'Cette conversation est fermée.',
            ),
            if (conversation.isBlockedByMe)
              TextButton(
                onPressed: _controller.isBusy
                    ? null
                    : () => _run(_controller.setBlocked(false)),
                child: const Text('Débloquer'),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
      child: Row(
        children: [
          if (conversation.canPropose)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Proposer une offre ou une visite',
              icon: const Icon(Icons.add_circle_outline_rounded),
              enabled: !_controller.isBusy,
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _propose,
                  enabled: !_controller.hasPendingOffer,
                  child: Text(
                    _controller.hasPendingOffer
                        ? 'Une offre est déjà en attente'
                        : 'Proposer une offre',
                  ),
                ),
                PopupMenuItem(
                  value: _proposeVisit,
                  child: const Text('Proposer une visite'),
                ),
              ],
            ),
          Expanded(
            child: TextField(
              controller: _textController,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              decoration: const InputDecoration(
                hintText: 'Votre message',
                counterText: '',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          IconButton(
            onPressed: _controller.isBusy ? null : _send,
            tooltip: 'Envoyer',
            color: DarBikhirColors.primaryGreen,
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}

class _ListingBanner extends StatelessWidget {
  const _ListingBanner({required this.conversation});

  final Conversation conversation;

  @override
  Widget build(BuildContext context) => Material(
        color: DarBikhirColors.lightGreen,
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.home_work_outlined),
          title: Text(
            conversation.listingLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: conversation.listingTitle == null
              ? null
              : const Icon(Icons.chevron_right_rounded),
          onTap: conversation.listingTitle == null
              ? null
              : () => context.push(AppRoutes.listing(conversation.listingId)),
        ),
      );
}

import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../models/assistant.dart';
import '../assistant_controller.dart';
import 'chat_listing_card.dart';

/// The member reads what will be done, corrects the message, then decides.
class ConfirmationCard extends StatefulWidget {
  const ConfirmationCard({
    super.key,
    required this.confirmation,
    required this.controller,
    required this.photoUrl,
    required this.onOpenConversation,
  });

  final ConfirmationPart confirmation;
  final AssistantController controller;
  final String? photoUrl;
  final ValueChanged<String> onOpenConversation;

  @override
  State<ConfirmationCard> createState() => _ConfirmationCardState();
}

class _ConfirmationCardState extends State<ConfirmationCard> {
  late final _messageController =
      TextEditingController(text: widget.confirmation.message);
  String? _error;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _decide({required bool isAccepted}) async {
    final isContact =
        widget.confirmation.action == AssistantAction.contactOwner;
    final message = _messageController.text.trim();
    if (isAccepted && isContact && message.isEmpty) {
      setState(() => _error = 'Écrivez un message avant de l’envoyer.');
      return;
    }
    setState(() => _error = null);
    final error = await widget.controller.decide(
      widget.confirmation,
      isAccepted: isAccepted,
      message: isAccepted && isContact ? message : null,
    );
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final confirmation = widget.confirmation;
    final isContact = confirmation.action == AssistantAction.contactOwner;
    final isOpen = confirmation.status == ConfirmationStatus.waiting;
    final isSending = confirmation.status == ConfirmationStatus.sending;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isContact
                  ? 'Envoyer ce message au propriétaire ?'
                  : 'Ajouter cette annonce à vos favoris ?',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ListingThumbnail(
                    url: widget.photoUrl,
                    title: confirmation.pin.title,
                    size: 52,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${confirmation.pin.title}\n${confirmation.pin.priceLabel}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (isContact) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _messageController,
                enabled: isOpen,
                minLines: 2,
                maxLines: 6,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Votre message',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_error case final error?) ...[
              const SizedBox(height: 8),
              Text(error, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 8),
            if (isOpen || isSending)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: isOpen ? () => _decide(isAccepted: false) : null,
                    child: const Text('Annuler'),
                  ),
                  FilledButton(
                    onPressed: isOpen ? () => _decide(isAccepted: true) : null,
                    child: Text(
                      isSending
                          ? 'Envoi…'
                          : isContact
                              ? 'Envoyer'
                              : 'Ajouter',
                    ),
                  ),
                ],
              )
            else
              _buildOutcome(isContact),
          ],
        ),
      ),
    );
  }

  Widget _buildOutcome(bool isContact) {
    final isAccepted =
        widget.confirmation.status == ConfirmationStatus.accepted;
    final conversationId = widget.confirmation.dealConversationId;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Icon(
          isAccepted ? Icons.check_circle_rounded : Icons.cancel_outlined,
          size: 20,
          color: DarBikhirColors.primaryGreen,
        ),
        Text(
          !isAccepted
              ? 'Annulé, rien n’a été fait.'
              : isContact
                  ? 'Message envoyé.'
                  : 'Ajoutée à vos favoris.',
        ),
        if (conversationId != null)
          TextButton(
            onPressed: () => widget.onOpenConversation(conversationId),
            child: const Text('Ouvrir la conversation'),
          ),
      ],
    );
  }
}

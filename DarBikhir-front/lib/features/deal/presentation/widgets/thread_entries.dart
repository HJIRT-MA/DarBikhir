import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../listings/models/listing.dart' show formatDate, formatPrice;
import '../../models/deal.dart';

/// Example: 14/02/2027 à 09:30.
String formatDateTime(DateTime date) =>
    '${formatDate(date)} à ${'${date.hour}'.padLeft(2, '0')}:'
    '${'${date.minute}'.padLeft(2, '0')}';

/// Required wherever an offer is accepted.
const leaseReminder =
    'Accepter une offre n’est pas signer un bail : c’est un accord de principe '
    'sur le loyer. Le bail reste à signer entre vous.';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});

  final Message message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = message.body;
    final color =
        message.isMine ? Colors.white : theme.colorScheme.onSurface;
    return _Aligned(
      isMine: message.isMine,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: message.isMine
              ? DarBikhirColors.primaryGreen
              : DarBikhirColors.lightGreen,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              body ?? 'Message masqué',
              style: TextStyle(
                color: color,
                fontStyle: body == null ? FontStyle.italic : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              formatDateTime(message.createdAt),
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: color.withValues(alpha: 0.8)),
            ),
          ],
        ),
      ),
    );
  }
}

class OfferCard extends StatelessWidget {
  const OfferCard({
    super.key,
    required this.offer,
    required this.priceUnit,
    required this.canAgree,
    required this.onAnswer,
    required this.onCounter,
  });

  final Offer offer;
  final String priceUnit;

  /// False when only a refusal is still possible.
  final bool canAgree;

  /// Null while another action is running.
  final ValueChanged<OfferAnswer>? onAnswer;
  final VoidCallback? onCounter;

  @override
  Widget build(BuildContext context) {
    final onAnswer = this.onAnswer;
    final moveInDate = offer.moveInDate;
    final kind = offer.previousId == null ? 'offre' : 'contre-offre';

    VoidCallback? answer(OfferAnswer choice) =>
        onAnswer == null ? null : () => onAnswer(choice);

    return _EntryCard(
      isMine: offer.isMine,
      icon: Icons.handshake_outlined,
      title: offer.isMine
          ? 'Votre $kind'
          : '${kind[0].toUpperCase()}${kind.substring(1)} reçue',
      status: offer.status.label,
      lines: [
        '${formatPrice(offer.amount)} / $priceUnit',
        if (moveInDate != null) 'Entrée le ${formatDate(moveInDate)}',
        if (offer.isPending) 'Expire le ${formatDateTime(offer.expiresAt)}',
      ],
      notice: offer.status == OfferStatus.accepted
          ? 'Accord de principe : aucun bail n’est signé.'
          : null,
      actions: [
        if (offer.isPending && offer.isMine)
          TextButton(
            onPressed: answer(OfferAnswer.cancel),
            child: const Text('Retirer'),
          ),
        if (offer.isPending && !offer.isMine) ...[
          if (canAgree)
            FilledButton(
              onPressed: answer(OfferAnswer.accept),
              child: const Text('Accepter'),
            ),
          if (canAgree)
            TextButton(
              onPressed: onCounter,
              child: const Text('Contre-offre'),
            ),
          TextButton(
            onPressed: answer(OfferAnswer.refuse),
            child: const Text('Refuser'),
          ),
        ],
      ],
    );
  }
}

class VisitCard extends StatelessWidget {
  const VisitCard({
    super.key,
    required this.visit,
    required this.canConfirm,
    required this.onConfirm,
    required this.onCancel,
  });

  final Visit visit;
  final bool canConfirm;

  /// Null while another action is running.
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final isProposed = visit.status == VisitStatus.proposed;
    return _EntryCard(
      isMine: visit.isMine,
      icon: Icons.event_outlined,
      title: visit.isMine ? 'Votre proposition de visite' : 'Visite proposée',
      status: visit.status.label,
      lines: ['Le ${formatDateTime(visit.scheduledAt)}'],
      actions: [
        if (visit.isUpcoming && isProposed && !visit.isMine && canConfirm)
          FilledButton(onPressed: onConfirm, child: const Text('Confirmer')),
        if (visit.isUpcoming)
          TextButton(
            onPressed: onCancel,
            child: Text(
              isProposed && !visit.isMine ? 'Décliner' : 'Annuler la visite',
            ),
          ),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.isMine,
    required this.icon,
    required this.title,
    required this.status,
    required this.lines,
    required this.actions,
    this.notice,
  });

  final bool isMine;
  final IconData icon;
  final String title;
  final String status;
  final List<String> lines;
  final List<Widget> actions;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notice = this.notice;
    return _Aligned(
      isMine: isMine,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: DarBikhirColors.goldAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleSmall),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final line in lines) Text(line),
              const SizedBox(height: 4),
              Text(
                status,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: DarBikhirColors.primaryGreen),
              ),
              if (notice != null)
                Text(notice, style: theme.textTheme.bodySmall),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 4, runSpacing: 4, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Aligned extends StatelessWidget {
  const _Aligned({required this.isMine, required this.child});

  final bool isMine;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: child,
          ),
        ),
      );
}

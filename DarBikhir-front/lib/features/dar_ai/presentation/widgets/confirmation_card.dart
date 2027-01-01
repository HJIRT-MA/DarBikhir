import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../models/dar_ai.dart';
import '../text_side.dart';
import 'chat_listing_card.dart';

/// The member reads exactly what will be done, then confirms, edits or cancels.
class ConfirmationCard extends StatelessWidget {
  const ConfirmationCard({
    super.key,
    required this.confirmation,
    required this.photoUrl,
    required this.onDecide,
    required this.onEdit,
    required this.onPickPhotos,
    required this.onPublishAgain,
    required this.onOpen,
  });

  final ConfirmationPart confirmation;
  final String? photoUrl;
  final ValueChanged<bool> onDecide;
  final VoidCallback onEdit;
  final VoidCallback onPickPhotos;
  final VoidCallback onPublishAgain;
  final ValueChanged<String> onOpen;

  bool get _isWaiting => confirmation.status == ConfirmationStatus.waiting;
  bool get _isSending => confirmation.status == ConfirmationStatus.sending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = confirmation.error;
    return Directionality(
      textDirection: sideOf(confirmation.title),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                readable(confirmation.title),
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ..._buildTarget(),
              for (final field in confirmation.fields)
                if (field.text.isNotEmpty) _FieldRow(field),
              if (confirmation.needsPhoto && confirmation.photos.isNotEmpty)
                _buildPhotos(),
              if (confirmation.needsPhoto && _isWaiting)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: onPickPhotos,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: Text(confirmation.label('photo')),
                  ),
                ),
              if (_isWaiting || _isSending) ...[
                if (error != null) _buildError(theme, error),
                const SizedBox(height: 8),
                _buildButtons(),
              ] else
                _buildOutcome(theme),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTarget() {
    final pin = confirmation.pin;
    final target = confirmation.target;
    if (pin == null && target == null) return const [];
    return [
      if (pin == null)
        Text(
          target!,
          textDirection: sideOf(target),
          style: const TextStyle(fontWeight: FontWeight.w600),
        )
      else
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child:
                  ListingThumbnail(url: photoUrl, title: pin.title, size: 52),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${pin.title}\n${pin.priceLabel}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      const SizedBox(height: 10),
    ];
  }

  Widget _buildPhotos() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final photo in confirmation.photos)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  photo.bytes,
                  width: 56,
                  height: 56,
                  cacheWidth: 168,
                  fit: BoxFit.cover,
                  semanticLabel: photo.name,
                  errorBuilder: (_, _, _) =>
                      const SizedBox.square(dimension: 56),
                ),
              ),
          ],
        ),
      );

  Widget _buildError(ThemeData theme, String error) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Semantics(
          liveRegion: true,
          child: Text(
            error,
            textDirection: sideOf(error),
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      );

  Widget _buildButtons() => Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 4,
        children: [
          TextButton(
            onPressed: _isWaiting ? () => onDecide(false) : null,
            child: Text(confirmation.label('cancel')),
          ),
          if (confirmation.isEditable)
            OutlinedButton(
              // The theme makes this button as wide as the page.
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 40)),
              onPressed: _isWaiting ? onEdit : null,
              child: Text(confirmation.label('edit')),
            ),
          FilledButton(
            onPressed: _isWaiting ? () => onDecide(true) : null,
            child: Text(
              confirmation.label(
                _isSending
                    ? 'running'
                    : confirmation.error != null
                        ? 'retry'
                        : 'confirm',
              ),
            ),
          ),
        ],
      );

  Widget _buildOutcome(ThemeData theme) {
    final outcome = confirmation.outcome;
    final isDone = confirmation.status == ConfirmationStatus.accepted &&
        confirmation.isPublished;
    final text = confirmation.isPublished
        ? outcome?.text ?? confirmation.error ?? ''
        : outcome?.draftText ?? '';
    final route = outcome?.route;
    final openLabel = outcome?.openLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(
                isDone
                    ? Icons.check_circle_rounded
                    : confirmation.status == ConfirmationStatus.refused
                        ? Icons.cancel_outlined
                        : Icons.info_outline_rounded,
                size: 20,
                color: DarBikhirColors.primaryGreen,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(readable(text), textDirection: sideOf(text)),
              ),
            ],
          ),
        ),
        if (!confirmation.isPublished) ...[
          if (confirmation.error case final error?) _buildError(theme, error),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onPublishAgain,
              child: Text(confirmation.label('retry')),
            ),
          ),
        ],
        if (route != null && openLabel != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonal(
              onPressed: () => onOpen(route),
              child: Text(openLabel),
            ),
          ),
      ],
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow(this.field);

  final ActionField field;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            field.label,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          // Read in its own direction, but always on the side of its label.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              readable(field.text),
              textDirection: sideOf(field.text),
            ),
          ),
        ],
      ),
    );
  }
}

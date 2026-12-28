import 'package:flutter/material.dart';

import '../../../shared/widgets/text_prompt_dialog.dart';
import '../../listings/models/listing.dart';
import '../data/deal_repository.dart';

/// Finds the member's conversation about a listing, or opens one with a first message.
/// Returns null when the member cancels.
Future<String?> contactOwner(
  BuildContext context, {
  required DealRepository repository,
  required Listing listing,
  String firstMessage = 'Bonjour, votre annonce est-elle toujours disponible ?',
}) async {
  final existing = await repository.fetchConversations(listingId: listing.id);
  if (existing.items.isNotEmpty) {
    return existing.items.first.id;
  }
  if (!context.mounted) return null;
  final message = await askForText(
    context,
    title: 'Contacter ${listing.ownerName}',
    label: 'Votre message',
    action: 'Envoyer',
    initialValue: firstMessage,
    maxLength: 2000,
  );
  return message == null ? null : repository.contact(listing.id, message);
}

import 'package:flutter/material.dart';

import '../../deal/models/deal.dart' show Conversation;
import '../../listings/models/listing.dart' show Listing;
import '../models/prospect.dart';

/// Returns null when the semsar cancels.
Future<ProspectDraft?> askForProspect(
  BuildContext context, {
  Prospect? prospect,
  required List<Listing> listings,
  required List<Conversation> conversations,
}) =>
    showDialog<ProspectDraft>(
      context: context,
      builder: (_) => _ProspectDialog(
        prospect: prospect,
        listings: {
          for (final listing in listings) listing.id: listing.title,
          // The linked listing may be on a page that was not loaded.
          ?prospect?.listingId: prospect?.listingTitle ?? 'Annonce liée',
        },
        conversations: {
          ?prospect?.conversationId: 'Conversation liée',
          for (final conversation in conversations)
            conversation.id:
                '${conversation.otherLabel} · ${conversation.listingLabel}',
        },
      ),
    );

class _ProspectDialog extends StatefulWidget {
  const _ProspectDialog({
    required this.prospect,
    required this.listings,
    required this.conversations,
  });

  final Prospect? prospect;

  /// Labels by id.
  final Map<String, String> listings;
  final Map<String, String> conversations;

  @override
  State<_ProspectDialog> createState() => _ProspectDialogState();
}

class _ProspectDialogState extends State<_ProspectDialog> {
  static final _phonePattern = RegExp(r'^[+0-9 ().-]*$');

  final _formKey = GlobalKey<FormState>();
  late final _nameController =
      TextEditingController(text: widget.prospect?.name);
  late final _phoneController =
      TextEditingController(text: widget.prospect?.phone);
  late final _notesController =
      TextEditingController(text: widget.prospect?.notes);
  late String? _listingId = widget.prospect?.listingId;
  late String? _conversationId = widget.prospect?.conversationId;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      ProspectDraft(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        notes: _notesController.text.trim(),
        listingId: _listingId,
        conversationId: _conversationId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(
          widget.prospect == null ? 'Nouveau prospect' : 'Modifier le prospect',
        ),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                maxLength: 120,
                decoration: _decoration('Nom'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Champ obligatoire' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phoneController,
                maxLength: 32,
                keyboardType: TextInputType.phone,
                decoration: _decoration('Téléphone (facultatif)'),
                validator: (value) => _phonePattern.hasMatch(value ?? '')
                    ? null
                    : 'Numéro invalide',
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notesController,
                maxLength: 2000,
                minLines: 2,
                maxLines: 5,
                decoration: _decoration('Notes (facultatif)'),
              ),
              const SizedBox(height: 8),
              _link(
                'Annonce liée',
                widget.listings,
                _listingId,
                (id) => _listingId = id,
              ),
              const SizedBox(height: 16),
              _link(
                'Conversation liée',
                widget.conversations,
                _conversationId,
                (id) => _conversationId = id,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(onPressed: _submit, child: const Text('Enregistrer')),
        ],
      );

  static InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      );

  Widget _link(
    String label,
    Map<String, String> choices,
    String? value,
    ValueChanged<String?> onChanged,
  ) =>
      DropdownButtonFormField<String?>(
        initialValue: value,
        isExpanded: true,
        decoration: _decoration(label),
        items: [
          const DropdownMenuItem(child: Text('Aucune')),
          for (final MapEntry(key: id, value: text) in choices.entries)
            DropdownMenuItem(
              value: id,
              child: Text(text, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      );
}

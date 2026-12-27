import 'package:flutter/material.dart';

import '../../listings/models/listing.dart' show formatDate;
import '../models/deal.dart';

/// Returns null when the member cancels.
Future<OfferDraft?> askForOffer(
  BuildContext context, {
  required String title,
  required String priceUnit,
  Offer? previous,
}) =>
    showDialog<OfferDraft>(
      context: context,
      builder: (_) =>
          _OfferDialog(title: title, priceUnit: priceUnit, previous: previous),
    );

class _OfferDialog extends StatefulWidget {
  const _OfferDialog({
    required this.title,
    required this.priceUnit,
    required this.previous,
  });

  final String title;
  final String priceUnit;
  final Offer? previous;

  @override
  State<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends State<_OfferDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  late DateTime? _moveInDate = _futureDate(widget.previous?.moveInDate);

  static DateTime get _today => DateUtils.dateOnly(DateTime.now());

  static DateTime? _futureDate(DateTime? date) =>
      date == null || date.isBefore(_today) ? null : date;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  static double? _parse(String? text) {
    final compact = (text ?? '')
        .replaceAll(RegExp(r'\s'), '')
        .replaceAll(',', '.');
    return RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(compact)
        ? double.parse(compact)
        : null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _moveInDate ?? _today,
      firstDate: _today,
      lastDate: _today.add(const Duration(days: 730)),
    );
    if (picked != null && mounted) {
      setState(() => _moveInDate = picked);
    }
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(
        OfferDraft(
          amount: _parse(_amountController.text)!,
          moveInDate: _moveInDate,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final moveInDate = _moveInDate;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _amountController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Montant en DH / ${widget.priceUnit}',
                border: const OutlineInputBorder(),
              ),
              validator: (value) =>
                  (_parse(value) ?? 0) < 1 ? 'Montant invalide' : null,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      moveInDate == null
                          ? 'Date d’entrée (facultative)'
                          : 'Entrée le ${formatDate(moveInDate)}',
                    ),
                  ),
                ),
                if (moveInDate != null)
                  IconButton(
                    onPressed: () => setState(() => _moveInDate = null),
                    tooltip: 'Retirer la date',
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Envoyer l’offre')),
      ],
    );
  }
}

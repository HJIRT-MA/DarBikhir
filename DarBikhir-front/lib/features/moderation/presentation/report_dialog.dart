import 'package:flutter/material.dart';

import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../data/moderation_repository.dart';
import '../models/report.dart';

/// Asks for a reason, then sends the report to the moderators.
Future<void> reportContent(
  BuildContext context, {
  required AuthController authController,
  required ModerationRepository repository,
  required ReportTargetType targetType,
  required String targetId,
}) async {
  if (!requireSignIn(
    context,
    authController,
    'Connectez-vous pour signaler un contenu.',
  )) {
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _ReportDialog(
      repository: repository,
      targetType: targetType,
      targetId: targetId,
    ),
  );
  if (sent == true) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Merci, votre signalement sera examiné.'),
        ),
      );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({
    required this.repository,
    required this.targetType,
    required this.targetId,
  });

  final ModerationRepository repository;
  final ReportTargetType targetType;
  final String targetId;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _detailsController = TextEditingController();
  ReportReason? _reason;
  bool _isSending = false;
  String? _errorMessage;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    final details = _detailsController.text.trim();
    if (reason == null) {
      setState(() => _errorMessage = 'Choisissez une raison.');
      return;
    }
    if (reason == ReportReason.other && details.isEmpty) {
      setState(() => _errorMessage = 'Précisez la raison du signalement.');
      return;
    }
    setState(() {
      _isSending = true;
      _errorMessage = null;
    });
    String? error;
    try {
      await widget.repository.report(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: reason,
        details: details,
      );
    } on AppException catch (e) {
      error = e.type == AppErrorType.conflict
          ? 'Vous avez déjà signalé ce contenu.'
          : e.message;
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSending = false;
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorMessage = _errorMessage;
    return AlertDialog(
      scrollable: true,
      title: const Text('Signaler ce contenu'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RadioGroup<ReportReason>(
            groupValue: _reason,
            onChanged: (reason) => setState(() => _reason = reason),
            child: Column(
              children: [
                for (final reason in ReportReason.values)
                  RadioListTile<ReportReason>(
                    value: reason,
                    title: Text(reason.label),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _detailsController,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: _reason == ReportReason.other
                  ? 'Précisions'
                  : 'Précisions (facultatif)',
              border: const OutlineInputBorder(),
            ),
          ),
          if (errorMessage != null)
            Text(
              errorMessage,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _isSending ? null : _send,
          child: const Text('Envoyer'),
        ),
      ],
    );
  }
}

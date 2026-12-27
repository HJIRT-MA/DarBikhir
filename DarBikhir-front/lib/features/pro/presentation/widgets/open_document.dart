import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/document_files.dart';
import '../../models/semsar_application.dart';
import '../pro_controllers.dart';

/// Shows an image in the app, and a PDF in another tab of the browser.
Future<void> openDocument(
  BuildContext context,
  ApplicationDocument document,
  Future<Uint8List> Function() read,
) async {
  final messenger = ScaffoldMessenger.of(context);
  void tell(String message) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  // Checked first: a private document is not requested for nothing.
  if (document.isPdf && !canUsePdf) {
    tell('Ouvrez ce PDF depuis la version Web de DarBikhir.');
    return;
  }
  Uint8List? bytes;
  final error = await errorOf(() async => bytes = await read());
  if (error != null) {
    tell(error);
    return;
  }
  if (document.isPdf) {
    if (!openPdf(bytes!)) {
      tell('Le navigateur a bloqué l’onglet. Autorisez-le, puis réessayez.');
    }
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(document.kind.label),
      content: InteractiveViewer(
        maxScale: 6,
        child: Image.memory(
          bytes!,
          semanticLabel: document.kind.label,
          errorBuilder: (_, _, _) =>
              const Text('Impossible d’afficher cette image.'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}

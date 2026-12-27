import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'document_files.dart';

const canUsePdf = true;

Future<PickedDocument?> pickDocument() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'application/pdf,image/jpeg,image/png'
    ..style.display = 'none';
  // Some browsers ignore an input that is not in the page.
  web.document.body?.append(input);
  try {
    final chosen = Completer<web.File?>();
    void complete(web.File? file) {
      if (!chosen.isCompleted) chosen.complete(file);
    }

    input
      ..addEventListener(
        'change',
        ((web.Event _) => complete(input.files?.item(0))).toJS,
      )
      ..addEventListener('cancel', ((web.Event _) => complete(null)).toJS)
      ..click();
    final file = await chosen.future;
    if (file == null) return null;
    final buffer = await file.arrayBuffer().toDart;
    return PickedDocument(name: file.name, bytes: buffer.toDart.asUint8List());
  } finally {
    input.remove();
  }
}

/// Shows the file in a new tab, without saving it on the computer.
/// Returns false when the browser blocked the tab.
bool openPdf(Uint8List bytes) {
  final url = web.URL.createObjectURL(
    web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    ),
  );
  final tab = web.window.open(url, '_blank');
  // The tab needs the address only while it loads.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return tab != null;
}

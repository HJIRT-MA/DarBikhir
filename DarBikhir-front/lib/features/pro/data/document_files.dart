import 'dart:typed_data';

export 'document_files_mobile.dart'
    if (dart.library.js_interop) 'document_files_web.dart';

class PickedDocument {
  const PickedDocument({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Returns null when the member cancels.
typedef DocumentPicker = Future<PickedDocument?> Function();

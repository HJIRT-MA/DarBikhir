import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'document_files.dart';

/// The mobile app sends photos only; PDF files go through the web version.
const canUsePdf = false;

Future<PickedDocument?> pickDocument() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 2000,
    maxHeight: 2000,
    imageQuality: 88,
    requestFullMetadata: false,
  );
  return file == null
      ? null
      : PickedDocument(name: file.name, bytes: await file.readAsBytes());
}

bool openPdf(Uint8List bytes) => false;

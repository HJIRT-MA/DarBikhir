import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

class PickedPhoto {
  const PickedPhoto({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

typedef PhotoPicker = Future<List<PickedPhoto>> Function();

/// Opens the gallery. Photos are reduced on the device, so uploads stay small on mobile networks.
Future<List<PickedPhoto>> pickPhotosFromGallery() async {
  final files = await ImagePicker().pickMultiImage(
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
    requestFullMetadata: false,
  );
  return [
    for (final file in files)
      PickedPhoto(name: file.name, bytes: await file.readAsBytes()),
  ];
}

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../data/listing_repository.dart';
import '../../models/listing.dart';

/// Shows a photo of [listing], or a placeholder when [image] is null or cannot be loaded.
class ListingPhoto extends StatelessWidget {
  const ListingPhoto({
    super.key,
    required this.repository,
    required this.listing,
    required this.image,
  });

  final ListingRepository repository;
  final Listing listing;
  final ListingImage? image;

  @override
  Widget build(BuildContext context) {
    final image = this.image;
    if (image == null) {
      return const _Placeholder();
    }
    if (!listing.isPublished) {
      return _PrivatePhoto(
        key: ValueKey(image.id),
        repository: repository,
        image: image,
      );
    }
    return Image.network(
      repository.publicPhotoUrl(image),
      fit: BoxFit.cover,
      semanticLabel: listing.title,
      errorBuilder: (_, _, _) => const _Placeholder(),
    );
  }
}

class _PrivatePhoto extends StatefulWidget {
  const _PrivatePhoto({
    super.key,
    required this.repository,
    required this.image,
  });

  final ListingRepository repository;
  final ListingImage image;

  @override
  State<_PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<_PrivatePhoto> {
  late final Future<Uint8List> _bytes =
      widget.repository.fetchPrivatePhoto(widget.image);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const _Placeholder();
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const _Placeholder(),
        );
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: DarBikhirColors.lightGreen,
      child: Center(
        child: Icon(
          Icons.apartment_rounded,
          size: 40,
          color: DarBikhirColors.primaryGreen,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../shared/widgets/error_message.dart';
import '../../models/listing.dart';
import '../listing_list_controller.dart';

/// Loading, error, empty and "load more" states around a list of listings.
class ListingListView extends StatelessWidget {
  const ListingListView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.emptyState,
    this.header,
  });

  static const double _maxContentWidth = 720;

  final ListingListController controller;
  final Widget Function(BuildContext context, Listing listing) itemBuilder;
  final Widget emptyState;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final header = this.header;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final listings = controller.listings;
        final leading = <Widget>[
          ?header,
          if (controller.errorMessage != null) ...[
            ErrorMessage(message: controller.errorMessage!),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: controller.refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Réessayer'),
            ),
            const SizedBox(height: 12),
          ],
          if (listings.isEmpty && controller.isLoading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (listings.isEmpty &&
              controller.isLoaded &&
              !controller.isLoading &&
              controller.errorMessage == null)
            emptyState,
        ];
        final showMore = controller.hasMore && controller.errorMessage == null;

        return RefreshIndicator(
          onRefresh: controller.refresh,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                // Leaves room for a floating button under the last card.
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 88),
                itemCount: leading.length + listings.length + (showMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index < leading.length) {
                    return leading[index];
                  }
                  final position = index - leading.length;
                  if (position < listings.length) {
                    return itemBuilder(context, listings[position]);
                  }
                  return OutlinedButton(
                    onPressed:
                        controller.isLoading ? null : controller.loadMore,
                    child: Text(
                      controller.isLoading
                          ? 'Chargement…'
                          : 'Afficher plus d’annonces',
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

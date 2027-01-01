import 'package:flutter/material.dart';

import '../paging/paged_list_controller.dart';
import '../tab_scope.dart';
import 'error_message.dart';

/// Loading, error, empty and "load more" states around a paged list.
class PagedListView<T> extends StatelessWidget {
  const PagedListView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.emptyState,
    required this.moreLabel,
    this.header,
    this.autoLoad = false,
  });

  static const double _maxContentWidth = 720;

  final PagedListController<T> controller;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget emptyState;
  final String moreLabel;
  final Widget? header;

  /// Loads the next page as soon as the end of the list is reached.
  final bool autoLoad;

  @override
  Widget build(BuildContext context) {
    final header = this.header;

    return RefreshOnReturn(
      onReturn: controller.reload,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final items = controller.items;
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
            if (items.isEmpty && controller.isLoading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (items.isEmpty &&
                controller.isLoaded &&
                !controller.isLoading &&
                controller.errorMessage == null)
              emptyState,
          ];
          final showMore =
              controller.hasMore && controller.errorMessage == null;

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
                  itemCount: leading.length + items.length + (showMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index < leading.length) {
                      return leading[index];
                    }
                    final position = index - leading.length;
                    if (position < items.length) {
                      return itemBuilder(context, items[position]);
                    }
                    if (autoLoad) {
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => controller.loadMore());
                    }
                    return OutlinedButton(
                      onPressed:
                          controller.isLoading ? null : controller.loadMore,
                      child: Text(
                        controller.isLoading ? 'Chargement…' : moreLabel,
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../domain/entities/reading_data.dart';
import '../../library/application/library_items.dart';
import '../../library/presentation/book_actions.dart';
import '../../library/presentation/widgets/book_list_item.dart';
import '../application/collections.dart';
import 'collection_dialogs.dart';
import 'collections_screen.dart' show CollectionMenuButton;

/// One collection's books, in the order they were added (UI/UX §7.8).
class CollectionDetailsScreen extends ConsumerWidget {
  const CollectionDetailsScreen({super.key, required this.collectionId});

  final String collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collection = ref.watch(collectionProvider(collectionId));
    return switch (collection) {
      AsyncData(value: final collection?) => _Details(collection: collection),
      AsyncData() => Scaffold(
        appBar: AppBar(),
        body: const AppEmptyState(
          icon: Icons.collections_bookmark_outlined,
          title: 'Collection not found',
          message: 'This collection has been deleted.',
        ),
      ),
      AsyncError() => Scaffold(
        appBar: AppBar(),
        body: AppErrorState(
          title: 'This collection could not be loaded',
          message: 'Your collections have not been changed.',
          onRetry: () => ref.invalidate(collectionSummariesProvider),
        ),
      ),
      _ => Scaffold(appBar: AppBar(), body: const AppLoadingIndicator()),
    };
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.collection});

  final Collection collection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(collectionItemsProvider(collection.id));
    final bookCount = items.value?.length ?? 0;
    void addBooks() => showCollectionBookPicker(context, collection);

    return Scaffold(
      appBar: AppBar(
        title: Text(collection.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Add books',
            icon: const Icon(Icons.playlist_add),
            onPressed: addBooks,
          ),
          CollectionMenuButton(
            collection: collection,
            bookCount: bookCount,
            onDeleted: () {
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: items.when(
        loading: () => const AppLoadingIndicator(),
        error: (_, _) => AppErrorState(
          title: 'Books could not be loaded',
          message: 'This collection has not been changed.',
          onRetry: () => ref.invalidate(collectionItemsProvider(collection.id)),
        ),
        data: (list) => list.isEmpty
            ? AppEmptyState(
                icon: Icons.auto_stories_outlined,
                title: 'No books in this collection',
                message: 'Add books from your library.',
                action: FilledButton.icon(
                  onPressed: addBooks,
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Add books'),
                ),
              )
            : ReadableWidth(
                builder: (_, sides) => ListView.separated(
                  padding:
                      sides + const EdgeInsets.only(bottom: AppSpacing.space24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(
                    indent: AppSpacing.screenEdge,
                    endIndent: AppSpacing.screenEdge,
                  ),
                  itemBuilder: (context, index) {
                    final item = list[index];
                    return BookListItem(
                      key: ValueKey(item.book.id),
                      item: item,
                      onTap: () => _open(context, item),
                      onMore: () => showBookActions(
                        context,
                        ref,
                        item.book,
                        inCollection: collection,
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  // A book whose file is missing cannot be read; its details explain why.
  void _open(BuildContext context, LibraryItem item) => item.fileAvailable
      ? openReader(context, item.book.id)
      : context.push(AppRoutes.bookDetailsLocation(item.book.id));
}

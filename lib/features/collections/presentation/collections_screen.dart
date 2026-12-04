import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../../../domain/entities/reading_data.dart';
import '../application/collections.dart';
import 'collection_dialogs.dart';

/// Collections tab (UI/UX §7.8): the user's collections by name, with their
/// book counts. A book can be in several collections; deleting a
/// collection never deletes its books.
class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(collectionSummariesProvider);
    return Scaffold(
      appBar: tabAppBar(
        context,
        title: 'Collections',
        actions: [
          IconButton(
            tooltip: 'New collection',
            icon: const Icon(Icons.add),
            onPressed: () => createCollectionWithDialog(context, ref),
          ),
        ],
      ),
      body: summaries.when(
        loading: () => const AppLoadingIndicator(),
        error: (_, _) => AppErrorState(
          title: 'Collections could not be loaded',
          message: 'Your collections have not been changed.',
          onRetry: () => ref.invalidate(collectionSummariesProvider),
        ),
        data: (list) => list.isEmpty
            ? AppEmptyState(
                icon: Icons.collections_bookmark_outlined,
                title: 'No collections yet',
                message:
                    'Group books any way you like, such as by subject or '
                    'by what you want to read next.',
                action: FilledButton.icon(
                  onPressed: () => createCollectionWithDialog(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('New collection'),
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
                  itemBuilder: (context, index) => CollectionTile(
                    key: ValueKey(list[index].collection.id),
                    summary: list[index],
                  ),
                ),
              ),
      ),
    );
  }
}

/// "3 books", "1 book", "No books".
String bookCountLabel(int count) => switch (count) {
  0 => 'No books',
  1 => '1 book',
  _ => '$count books',
};

class CollectionTile extends ConsumerWidget {
  const CollectionTile({super.key, required this.summary});

  final CollectionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collection = summary.collection;
    return ListTile(
      contentPadding: const EdgeInsets.only(
        left: AppSpacing.screenEdge,
        right: AppSpacing.space4,
      ),
      leading: const Icon(Icons.collections_bookmark_outlined),
      title: Text(
        collection.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(bookCountLabel(summary.bookCount)),
      onTap: () =>
          context.push(AppRoutes.collectionDetailsLocation(collection.id)),
      trailing: CollectionMenuButton(
        collection: collection,
        bookCount: summary.bookCount,
      ),
    );
  }
}

/// Rename and delete for a collection.
class CollectionMenuButton extends ConsumerWidget {
  const CollectionMenuButton({
    super.key,
    required this.collection,
    required this.bookCount,
    this.onDeleted,
  });

  final Collection collection;
  final int bookCount;

  /// Called after the collection was deleted, e.g. to leave its screen.
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<_CollectionAction>(
      tooltip: 'More for ${collection.name}',
      onSelected: (action) async {
        switch (action) {
          case _CollectionAction.rename:
            await renameCollectionWithDialog(context, ref, collection);
          case _CollectionAction.delete:
            final deleted = await confirmAndDeleteCollection(
              context,
              ref,
              collection,
              bookCount: bookCount,
            );
            if (deleted) onDeleted?.call();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: _CollectionAction.rename, child: Text('Rename')),
        PopupMenuItem(value: _CollectionAction.delete, child: Text('Delete')),
      ],
    );
  }
}

enum _CollectionAction { rename, delete }

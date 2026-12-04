import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/sheet_messenger.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/reading_data.dart';
import '../../library/application/library_items.dart';
import '../application/collections.dart';

/// Asks for a name and creates a collection. Returns it, or null when
/// cancelled or when it could not be saved (which is reported).
Future<Collection?> createCollectionWithDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) =>
        const CollectionNameDialog(title: 'New collection', action: 'Create'),
  );
  if (name == null || !context.mounted) return null;
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await ref.read(collectionActionsProvider).create(name);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(content: Text('The collection could not be created.')),
    );
    return null;
  }
}

/// Asks for a new name and renames [collection].
Future<void> renameCollectionWithDialog(
  BuildContext context,
  WidgetRef ref,
  Collection collection,
) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => CollectionNameDialog(
      title: 'Rename collection',
      action: 'Save',
      initial: collection.name,
    ),
  );
  if (name == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(collectionActionsProvider).rename(collection.id, name);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(content: Text('The collection could not be renamed.')),
    );
  }
}

/// Asks for confirmation, then deletes [collection]. Its books stay in the
/// library (UI/UX §7.8). Returns true when deleted.
Future<bool> confirmAndDeleteCollection(
  BuildContext context,
  WidgetRef ref,
  Collection collection, {
  required int bookCount,
}) async {
  final books = switch (bookCount) {
    0 => 'It has no books.',
    1 => 'The book in it stays in your library.',
    _ => 'The $bookCount books in it stay in your library.',
  };
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete collection?'),
      content: Text('“${collection.name}” will be deleted. $books'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: context.colorTokens.danger,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (!(confirmed ?? false) || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(collectionActionsProvider).delete(collection.id);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('The collection could not be deleted. Nothing changed.'),
      ),
    );
    return false;
  }
  messenger.showSnackBar(
    SnackBar(content: Text('Deleted “${collection.name}”.')),
  );
  return true;
}

/// Name entry for creating or renaming a collection. Pops the entered name;
/// the action stays disabled while the name is blank.
class CollectionNameDialog extends StatefulWidget {
  const CollectionNameDialog({
    super.key,
    required this.title,
    required this.action,
    this.initial = '',
  });

  final String title;
  final String action;
  final String initial;

  @override
  State<CollectionNameDialog> createState() => _CollectionNameDialogState();
}

class _CollectionNameDialogState extends State<CollectionNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final valid = CollectionActions.cleanName(_controller.text) != null;
        void submit() {
          if (valid) Navigator.of(context).pop(_controller.text);
        }

        return AlertDialog(
          title: Text(widget.title),
          content: TextField(
            controller: _controller,
            autofocus: true,
            maxLength: CollectionActions.maxNameLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Name'),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: valid ? submit : null,
              child: Text(widget.action),
            ),
          ],
        );
      },
    );
  }
}

/// Lets the user choose which collections [book] belongs to (a book can be
/// in several). Each change is saved at once.
Future<void> showAddToCollectionSheet(
  BuildContext context,
  WidgetRef ref,
  Book book,
) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _BookCollectionsSheet(book: book),
);

class _BookCollectionsSheet extends ConsumerWidget {
  const _BookCollectionsSheet({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(collectionSummariesProvider);
    final memberOf = ref.watch(bookCollectionIdsProvider(book.id));
    final text = Theme.of(context).textTheme;

    Future<void> toggle(Collection collection, bool member) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref
            .read(collectionActionsProvider)
            .setMember(collection.id, book.id, member);
      } on Object {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              member
                  ? 'The book could not be added to “${collection.name}”.'
                  : 'The book could not be removed from '
                        '“${collection.name}”.',
            ),
          ),
        );
      }
    }

    Future<void> createAndAdd(BuildContext sheetContext) async {
      final created = await createCollectionWithDialog(sheetContext, ref);
      if (created != null) await toggle(created, true);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, scrollController) => SheetMessenger(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenEdge,
                0,
                AppSpacing.screenEdge,
                AppSpacing.space8,
              ),
              child: Text('Add to collection', style: text.titleMedium),
            ),
            Expanded(
              child: switch ((summaries, memberOf)) {
                (AsyncError(), _) || (_, AsyncError()) => const AppErrorState(
                  title: 'Collections could not be loaded',
                  message: 'Your collections have not been changed.',
                ),
                (AsyncData(value: final list), AsyncData(value: final ids)) =>
                  ListView(
                    controller: scrollController,
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screenEdge,
                        ),
                        leading: const Icon(Icons.add),
                        title: const Text('New collection'),
                        onTap: () => createAndAdd(context),
                      ),
                      for (final summary in list)
                        CheckboxListTile(
                          key: ValueKey(summary.collection.id),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.screenEdge,
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            summary.collection.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          value: ids.contains(summary.collection.id),
                          onChanged: (member) =>
                              toggle(summary.collection, member ?? false),
                        ),
                    ],
                  ),
                _ => const AppLoadingIndicator(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets the user choose which library books are in [collection], with a
/// search field for larger libraries. Each change is saved at once.
Future<void> showCollectionBookPicker(
  BuildContext context,
  Collection collection,
) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _CollectionBookPicker(collection: collection),
);

class _CollectionBookPicker extends ConsumerStatefulWidget {
  const _CollectionBookPicker({required this.collection});

  final Collection collection;

  @override
  ConsumerState<_CollectionBookPicker> createState() =>
      _CollectionBookPickerState();
}

class _CollectionBookPickerState extends ConsumerState<_CollectionBookPicker> {
  String _query = '';

  bool _matches(Book book) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return book.title.toLowerCase().contains(query) ||
        book.authors.any((a) => a.toLowerCase().contains(query));
  }

  Future<void> _toggle(Book book, bool member) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(collectionActionsProvider)
          .setMember(widget.collection.id, book.id, member);
    } on Object {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            member
                ? '“${book.title}” could not be added.'
                : '“${book.title}” could not be removed.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryItemsProvider);
    final members = ref.watch(collectionItemsProvider(widget.collection.id));
    final text = Theme.of(context).textTheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.9,
      builder: (context, scrollController) => SheetMessenger(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenEdge,
                0,
                AppSpacing.screenEdge,
                AppSpacing.space8,
              ),
              child: Text(
                'Books in “${widget.collection.name}”',
                style: text.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenEdge,
              ),
              child: TextField(
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Search title or author',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: switch ((library, members)) {
                (AsyncError(), _) || (_, AsyncError()) => const AppErrorState(
                  title: 'Books could not be loaded',
                  message: 'This collection has not been changed.',
                ),
                (AsyncData(value: final all), AsyncData(value: final inside)) =>
                  () {
                    final ids = {for (final item in inside) item.book.id};
                    final shown = [
                      for (final item in all)
                        if (_matches(item.book)) item.book,
                    ];
                    if (all.isEmpty) {
                      return const AppEmptyState(
                        icon: Icons.auto_stories_outlined,
                        title: 'Your library is empty',
                        message: 'Import books from the Library tab first.',
                      );
                    }
                    if (shown.isEmpty) {
                      return const AppEmptyState(
                        icon: Icons.search_off,
                        title: 'No matching books',
                        message: 'Try a different search.',
                      );
                    }
                    return ListView.builder(
                      controller: scrollController,
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final book = shown[index];
                        return CheckboxListTile(
                          key: ValueKey(book.id),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.screenEdge,
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            book.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: book.authors.isEmpty
                              ? null
                              : Text(
                                  book.authors.join(', '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          value: ids.contains(book.id),
                          onChanged: (member) => _toggle(book, member ?? false),
                        );
                      },
                    );
                  }(),
                _ => const AppLoadingIndicator(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

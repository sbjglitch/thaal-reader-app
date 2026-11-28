import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/reading_data.dart';
import '../../collections/application/collections.dart';
import '../../collections/presentation/collection_dialogs.dart';
import 'cover_actions.dart';

/// Contextual actions for a book (UI/UX §6.2: bottom sheet for actions that
/// do not need a full screen). Only actions that work today are listed.
/// From a collection's screen, [inCollection] adds a remove-from-collection
/// action.
Future<void> showBookActions(
  BuildContext context,
  WidgetRef ref,
  Book book, {
  Collection? inCollection,
}) async {
  // Above the bottom navigation, like every sheet in the tabs.
  final action = await showModalBottomSheet<_BookAction>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    // Scrolls when the actions do not fit (small phones, large text).
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                book.title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Details'),
              onTap: () => Navigator.of(context).pop(_BookAction.details),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit details'),
              onTap: () => Navigator.of(context).pop(_BookAction.edit),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Change cover'),
              onTap: () => Navigator.of(context).pop(_BookAction.cover),
            ),
            ListTile(
              leading: const Icon(Icons.collections_bookmark_outlined),
              title: const Text('Add to collection…'),
              onTap: () => Navigator.of(context).pop(_BookAction.collections),
            ),
            if (inCollection != null)
              ListTile(
                leading: const Icon(Icons.playlist_remove),
                title: const Text('Remove from this collection'),
                onTap: () =>
                    Navigator.of(context).pop(_BookAction.leaveCollection),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: context.colorTokens.danger,
              ),
              title: Text(
                'Remove from library',
                style: TextStyle(color: context.colorTokens.danger),
              ),
              onTap: () => Navigator.of(context).pop(_BookAction.remove),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted) return;
  switch (action) {
    case _BookAction.details:
      await context.push(AppRoutes.bookDetailsLocation(book.id));
    case _BookAction.edit:
      await context.push(AppRoutes.bookEditLocation(book.id));
    case _BookAction.cover:
      await showChangeCover(context, ref, book);
    case _BookAction.collections:
      await showAddToCollectionSheet(context, ref, book);
    case _BookAction.leaveCollection:
      await _removeFromCollection(context, ref, book, inCollection!);
    case _BookAction.remove:
      await confirmAndRemoveBook(context, ref, book);
    case null:
      break;
  }
}

enum _BookAction { details, edit, cover, collections, leaveCollection, remove }

/// Takes [book] out of [collection]; the book stays in the library, so
/// there is no confirmation, only an undo.
Future<void> _removeFromCollection(
  BuildContext context,
  WidgetRef ref,
  Book book,
  Collection collection,
) async {
  final actions = ref.read(collectionActionsProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await actions.removeBook(collection.id, book.id);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('The book could not be removed from this collection.'),
      ),
    );
    return;
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text('Removed from “${collection.name}”.'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => actions
            .addBook(collection.id, book.id)
            .catchError(
              (Object _) => messenger.showSnackBar(
                const SnackBar(
                  content: Text('The book could not be put back.'),
                ),
              ),
            ),
      ),
    ),
  );
}

/// Asks for confirmation, then removes [book]. Returns true when removed.
///
/// There is one removal action, not "remove" and "delete file" variants:
/// the app's copy is the only file it owns, so both would behave the same
/// (DATABASE_SCHEMA.md §7.2).
Future<bool> confirmAndRemoveBook(
  BuildContext context,
  WidgetRef ref,
  Book book,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Remove from library?'),
      content: Text(
        '“${book.title}” and its copy in Reado will be deleted, along with '
        'its reading progress, bookmarks and highlights. This cannot be '
        'undone.\n\nThe original file on your device is not affected.',
      ),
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
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (!(confirmed ?? false) || !context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(bookRemovalServiceProvider).removeBook(book.id);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('The book could not be removed. Nothing was changed.'),
      ),
    );
    return false;
  }
  messenger.showSnackBar(SnackBar(content: Text('Removed “${book.title}”.')));
  return true;
}

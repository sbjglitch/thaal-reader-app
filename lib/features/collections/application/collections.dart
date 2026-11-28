import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/uuid.dart';
import '../../../domain/entities/reading_data.dart';
import '../../../domain/repositories/collection_repository.dart';
import '../../library/application/library_items.dart';

/// All collections, ordered by name, with their book counts (UI/UX §7.8).
final collectionSummariesProvider =
    StreamProvider.autoDispose<List<CollectionSummary>>(
      (ref) =>
          ref.watch(collectionRepositoryProvider).watchCollectionSummaries(),
    );

/// One collection, or null once it no longer exists (deleted elsewhere).
final collectionProvider = Provider.autoDispose
    .family<AsyncValue<Collection?>, String>((ref, collectionId) {
      return ref
          .watch(collectionSummariesProvider)
          .whenData(
            (list) => list
                .where((s) => s.collection.id == collectionId)
                .map((s) => s.collection)
                .firstOrNull,
          );
    });

/// The books in a collection, in the order they were added, resolved
/// against the library so rows show covers, progress and missing files.
final collectionItemsProvider = StreamProvider.autoDispose
    .family<List<LibraryItem>, String>((ref, collectionId) async* {
      final library = {
        for (final item in await ref.watch(libraryItemsProvider.future))
          item.book.id: item,
      };
      yield* ref
          .watch(collectionRepositoryProvider)
          .watchBookIds(collectionId)
          .map((ids) => [for (final id in ids) ?library[id]]);
    });

/// IDs of the collections that contain a book.
final bookCollectionIdsProvider = StreamProvider.autoDispose
    .family<Set<String>, String>(
      (ref, bookId) => ref
          .watch(collectionRepositoryProvider)
          .watchCollectionIdsForBook(bookId),
    );

/// Creates, renames and deletes collections and changes their books.
/// Errors propagate so callers can report them; nothing is shown as done
/// until the write succeeds.
class CollectionActions {
  CollectionActions(
    this._collections, {
    this._clock = DateTime.now,
    this._newId = generateUuidV4,
  });

  final CollectionRepository _collections;
  final Clock _clock;
  final String Function() _newId;

  /// Longest name kept; longer input is cut.
  static const int maxNameLength = 80;

  /// The name as it will be stored, or null when it is blank.
  static String? cleanName(String name) {
    var trimmed = name.trim();
    if (trimmed.length > maxNameLength) {
      trimmed = trimmed.substring(0, maxNameLength).trimRight();
    }
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Creates a collection named [name] and returns it. Throws
  /// [ArgumentError] when the name is blank.
  Future<Collection> create(String name) async {
    final now = _clock();
    final collection = Collection(
      id: _newId(),
      name: cleanName(name) ?? (throw ArgumentError.value(name, 'name')),
      createdAt: now,
      updatedAt: now,
    );
    await _collections.createCollection(collection);
    return collection;
  }

  Future<void> rename(String collectionId, String name) =>
      _collections.renameCollection(
        collectionId,
        cleanName(name) ?? (throw ArgumentError.value(name, 'name')),
      );

  /// Deletes the collection; its books stay in the library.
  Future<void> delete(String collectionId) =>
      _collections.deleteCollection(collectionId);

  Future<void> addBook(String collectionId, String bookId) =>
      _collections.addBookToCollection(collectionId, bookId);

  Future<void> removeBook(String collectionId, String bookId) =>
      _collections.removeBookFromCollection(collectionId, bookId);

  /// Adds or removes [bookId] so its membership matches [member].
  Future<void> setMember(String collectionId, String bookId, bool member) =>
      member ? addBook(collectionId, bookId) : removeBook(collectionId, bookId);
}

final collectionActionsProvider = Provider<CollectionActions>(
  (ref) => CollectionActions(ref.watch(collectionRepositoryProvider)),
);

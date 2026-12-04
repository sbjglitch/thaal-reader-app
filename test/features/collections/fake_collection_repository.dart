import 'dart:async';

import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/domain/repositories/collection_repository.dart';

/// In-memory collections with live streams, for widget tests. Set [failWrites]
/// to make every write throw.
class FakeCollectionRepository implements CollectionRepository {
  final Map<String, Collection> _collections = {};
  final Map<String, List<String>> _members = {};
  final StreamController<void> _changes = StreamController.broadcast();
  bool failWrites = false;

  void seed(Collection collection, [List<String> bookIds = const []]) {
    _collections[collection.id] = collection;
    _members[collection.id] = [...bookIds];
  }

  List<String> membersOf(String collectionId) => [...?_members[collectionId]];

  Iterable<Collection> get collections => _collections.values;

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  List<Collection> _sorted() =>
      _collections.values.toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Future<void> _write(void Function() change) async {
    if (failWrites) throw StateError('write failed');
    change();
    _changes.add(null);
  }

  @override
  Stream<List<Collection>> watchCollections() => _watch(_sorted);

  @override
  Stream<List<CollectionSummary>> watchCollectionSummaries() => _watch(
    () => [
      for (final c in _sorted())
        CollectionSummary(collection: c, bookCount: _members[c.id]!.length),
    ],
  );

  @override
  Stream<Set<String>> watchCollectionIdsForBook(String bookId) => _watch(
    () => {
      for (final entry in _members.entries)
        if (entry.value.contains(bookId)) entry.key,
    },
  );

  @override
  Stream<List<String>> watchBookIds(String collectionId) =>
      _watch(() => membersOf(collectionId));

  @override
  Future<void> createCollection(Collection collection) =>
      _write(() => seed(collection));

  @override
  Future<void> renameCollection(String collectionId, String name) => _write(() {
    final old = _collections[collectionId]!;
    _collections[collectionId] = Collection(
      id: old.id,
      name: name,
      createdAt: old.createdAt,
      updatedAt: old.updatedAt,
    );
  });

  @override
  Future<void> deleteCollection(String collectionId) => _write(() {
    _collections.remove(collectionId);
    _members.remove(collectionId);
  });

  @override
  Future<void> addBookToCollection(String collectionId, String bookId) =>
      _write(() {
        final members = _members[collectionId]!;
        if (!members.contains(bookId)) members.add(bookId);
      });

  @override
  Future<void> removeBookFromCollection(String collectionId, String bookId) =>
      _write(() => _members[collectionId]!.remove(bookId));
}

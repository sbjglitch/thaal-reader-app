import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/enums.dart';

/// A book as shown in the library, with its file availability resolved.
final class LibraryItem {
  const LibraryItem({
    required this.book,
    required this.fileAvailable,
    this.coverFile,
    this.progression,
  });

  final Book book;

  /// False when the publication file is missing from app-private storage.
  /// The record is kept and shown as unavailable (a recoverable state).
  final bool fileAvailable;
  final File? coverFile;

  /// Approximate reading progress, 0.0–1.0, once the book has been read.
  final double? progression;
}

/// Saved progressions by book ID, for display and sorting.
final readingProgressionsProvider = StreamProvider<Map<String, double>>(
  (ref) => ref.watch(readingProgressRepositoryProvider).watchProgressions(),
);

/// All books, newest first, re-emitted whenever the library changes.
final libraryItemsProvider = StreamProvider<List<LibraryItem>>((ref) {
  final storage = ref.watch(libraryStorageProvider);
  // Progress is decoration: the library still shows while it loads or fails.
  final progressions = ref.watch(readingProgressionsProvider).value ?? const {};
  return ref.watch(bookRepositoryProvider).watchBooks().asyncMap((books) {
    return Future.wait([
      for (final book in books)
        storage.exists(book.filePath).then((available) {
          final cover = book.coverPath;
          return LibraryItem(
            book: book,
            fileAvailable: available,
            coverFile: cover == null ? null : storage.file(cover),
            progression: progressions[book.id],
          );
        }),
    ]);
  });
});

/// The book for the library's "Continue reading" card (UI/UX §7.1): the
/// most recently opened book still being read whose file is present, or
/// null when there is none. Pure, so it is unit-tested directly.
LibraryItem? continueReadingItem(List<LibraryItem> items) {
  LibraryItem? latest;
  for (final item in items) {
    final opened = item.book.lastOpenedAt;
    if (opened == null ||
        !item.fileAvailable ||
        item.book.readingStatus != ReadingStatus.reading) {
      continue;
    }
    final latestOpened = latest?.book.lastOpenedAt;
    if (latestOpened == null || opened.isAfter(latestOpened)) latest = item;
  }
  return latest;
}

/// The "Continue reading" book, from the whole library; the screen hides
/// the card while a search or filter is on.
final continueReadingProvider = Provider<LibraryItem?>(
  (ref) => continueReadingItem(ref.watch(libraryItemsProvider).value ?? []),
);

/// The book with [bookId], or null once it is no longer in the library.
final libraryItemProvider = Provider.family<AsyncValue<LibraryItem?>, String>((
  ref,
  bookId,
) {
  return ref.watch(libraryItemsProvider).whenData((items) {
    for (final item in items) {
      if (item.book.id == bookId) return item;
    }
    return null;
  });
});

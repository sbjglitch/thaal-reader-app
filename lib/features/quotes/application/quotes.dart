import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/uuid.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/locator_envelope.dart';
import '../../../domain/entities/reading_data.dart';
import '../../../domain/repositories/quote_repository.dart';
import '../../../services/reader/publication_reader.dart';
import '../../library/application/library_items.dart';

/// A quote ready to show: its book and the details read from its locator.
/// [location] is null when the stored locator cannot be decoded; the quote
/// is still listed and kept.
final class QuoteEntry {
  const QuoteEntry({
    required this.quote,
    required this.book,
    this.location,
    this.fileAvailable = true,
  });

  final Quote quote;
  final Book book;
  final ReaderPosition? location;

  /// Whether the book's file is present; when it is not, the quote is
  /// listed but its book cannot be opened in the reader.
  final bool fileAvailable;
}

/// All quotes, newest first, for the Saved tab.
final allQuotesProvider = StreamProvider.autoDispose<List<QuoteEntry>>((
  ref,
) async* {
  final interpreter = ref.watch(locatorInterpreterProvider);
  final items = {
    for (final item in await ref.watch(libraryItemsProvider.future))
      item.book.id: item,
  };
  yield* ref
      .watch(quoteRepositoryProvider)
      .watchAllQuotes()
      .map(
        (list) => [
          for (final quote in list)
            if (items[quote.bookId] case final item?)
              QuoteEntry(
                quote: quote,
                book: item.book,
                location: switch (quote.locator.decode(item.book.format)) {
                  final envelope? => interpreter.describe(envelope),
                  null => null,
                },
                fileAvailable: item.fileAvailable,
              ),
        ],
      );
});

/// Saves, deletes and restores quotes. Errors propagate as `AppError`;
/// callers report them and show nothing as saved.
class QuoteActions {
  QuoteActions(
    this._quotes, {
    this._clock = DateTime.now,
    this._newId = generateUuidV4,
  });

  final QuoteRepository _quotes;
  final Clock _clock;
  final String Function() _newId;

  /// Saves [text] (trimmed) found at [locator] in [bookId]. Throws
  /// [ArgumentError] when [text] is blank.
  Future<Quote> add(String bookId, LocatorEnvelope locator, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(text, 'text', 'is blank');
    }
    final now = _clock();
    final quote = Quote(
      id: _newId(),
      bookId: bookId,
      locator: SerializedLocator.fromEnvelope(locator),
      text: trimmed,
      createdAt: now,
      updatedAt: now,
    );
    await _quotes.addQuote(quote);
    return quote;
  }

  Future<void> delete(Quote quote) => _quotes.deleteQuote(quote.id);

  /// Puts back a just-deleted quote (undo).
  Future<void> restore(Quote quote) => _quotes.addQuote(quote);
}

final quoteActionsProvider = Provider<QuoteActions>(
  (ref) => QuoteActions(ref.watch(quoteRepositoryProvider)),
);

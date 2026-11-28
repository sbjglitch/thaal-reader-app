import 'package:drift/drift.dart';

import '../../domain/entities/locator_envelope.dart';
import '../../domain/entities/reading_data.dart';
import '../../domain/repositories/quote_repository.dart';
import '../database/app_database.dart';
import 'database_support.dart';

class DriftQuoteRepository implements QuoteRepository {
  DriftQuoteRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Quote>> watchAllQuotes() {
    final query = _db.select(_db.quotes)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return query.watch().map((rows) => rows.map(quoteFromRow).toList());
  }

  @override
  Future<Quote?> getQuote(String quoteId) => guardDatabase('getQuote', () {
    final query = _db.select(_db.quotes)..where((t) => t.id.equals(quoteId));
    return query.map(quoteFromRow).getSingleOrNull();
  });

  @override
  Future<void> addQuote(Quote quote) => guardDatabase('addQuote', () {
    return _db
        .into(_db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: quote.id,
            bookId: quote.bookId,
            locatorJson: quote.locator.json,
            quoteText: quote.text,
            createdAt: toEpochMillis(quote.createdAt),
            updatedAt: toEpochMillis(quote.updatedAt),
          ),
        );
  });

  @override
  Future<void> deleteQuote(String quoteId) => guardDatabase('deleteQuote', () {
    return (_db.delete(_db.quotes)..where((t) => t.id.equals(quoteId))).go();
  });
}

/// Maps a stored row to the domain entity. Visible for the data layer.
Quote quoteFromRow(QuoteRow row) => Quote(
  id: row.id,
  bookId: row.bookId,
  locator: SerializedLocator.stored(row.locatorJson),
  text: row.quoteText,
  createdAt: fromEpochMillis(row.createdAt),
  updatedAt: fromEpochMillis(row.updatedAt),
);

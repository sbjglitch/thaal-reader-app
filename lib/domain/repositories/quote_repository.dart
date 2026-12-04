import '../entities/reading_data.dart';

abstract interface class QuoteRepository {
  /// Quotes of every book, newest first.
  Stream<List<Quote>> watchAllQuotes();

  /// The quote [quoteId], or null when it no longer exists.
  Future<Quote?> getQuote(String quoteId);

  Future<void> addQuote(Quote quote);

  Future<void> deleteQuote(String quoteId);
}

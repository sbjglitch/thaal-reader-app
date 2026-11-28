import 'dictionary_entry.dart';
import 'enums.dart';
import 'locator_envelope.dart';

/// Latest restorable position for a book (DATABASE_SCHEMA.md §5.2).
///
/// [locator] is the restoration source; [pageNumber] and [progression] are
/// supplementary display fields, not restoration keys.
final class ReadingProgress {
  ReadingProgress({
    required this.bookId,
    this.locator,
    this.pageNumber,
    this.progression,
    required this.updatedAt,
  }) {
    if (progression case final value?
        when value.isNaN || value < 0 || value > 1) {
      throw ArgumentError.value(progression, 'progression', 'must be 0.0–1.0');
    }
    if (pageNumber case final page? when page < 1) {
      throw ArgumentError.value(pageNumber, 'pageNumber', 'must be ≥ 1');
    }
  }

  final String bookId;
  final SerializedLocator? locator;

  /// One-based page number, primarily for PDF.
  final int? pageNumber;
  final double? progression;
  final DateTime updatedAt;
}

/// A user-saved location (DATABASE_SCHEMA.md §5.3).
final class Bookmark {
  const Bookmark({
    required this.id,
    required this.bookId,
    required this.locator,
    this.label,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String bookId;
  final SerializedLocator locator;
  final String? label;
  final DateTime createdAt;
  final DateTime updatedAt;

  Bookmark copyWith({String? label, required DateTime updatedAt}) {
    return Bookmark(
      id: id,
      bookId: bookId,
      locator: locator,
      label: label ?? this.label,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

/// An EPUB text highlight with an optional note (DATABASE_SCHEMA.md §5.4).
///
/// [selectedText] and [note] are private reading content: never log them.
final class Highlight {
  const Highlight({
    required this.id,
    required this.bookId,
    required this.locator,
    this.selectedText,
    required this.color,
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String bookId;
  final SerializedLocator locator;
  final String? selectedText;
  final HighlightColor color;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// A passage saved from a book to read again (DATABASE_SCHEMA.md §5.7).
/// It is not marked in the book's text.
///
/// [text] is private reading content: never log it.
final class Quote {
  const Quote({
    required this.id,
    required this.bookId,
    required this.locator,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String bookId;
  final SerializedLocator locator;
  final String text;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// A word saved from the dictionary to learn (DATABASE_SCHEMA.md §5.8),
/// with a copy of its meanings and the sentence it was found in.
///
/// [bookId] and [locator] say where it was found; [bookId] becomes null
/// when that book is removed, and [bookTitle] (copied when saved) still
/// names it. [sentence] is private reading content: never log it.
final class VocabularyWord {
  const VocabularyWord({
    required this.id,
    required this.word,
    required this.meanings,
    this.sentence,
    this.bookId,
    this.bookTitle,
    this.locator,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;

  /// As printed in the dictionary ("London", "run").
  final String word;
  final List<WordMeaning> meanings;
  final String? sentence;
  final String? bookId;
  final String? bookTitle;
  final SerializedLocator? locator;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The word compared without case: one entry per word.
  String get key => vocabularyKey(word);
}

/// How saved words are told apart: "London" and "london" are one word.
String vocabularyKey(String word) => word.trim().toLowerCase();

/// A user-created group of books (DATABASE_SCHEMA.md §5.5). Duplicate names
/// are allowed (§14).
final class Collection {
  Collection({
    required this.id,
    required String name,
    required this.createdAt,
    required this.updatedAt,
  }) : name = name.trim() {
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
  }

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// A collection with the number of books in it, for the Collections tab.
final class CollectionSummary {
  const CollectionSummary({required this.collection, required this.bookCount});

  final Collection collection;
  final int bookCount;
}

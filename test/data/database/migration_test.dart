import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/data/database/app_database.dart';
import 'package:thaal/domain/entities/enums.dart';

import '../../support/fixtures.dart';
import 'generated_migrations/schema.dart';
import 'generated_migrations/schema_v1.dart' as v1;
import 'generated_migrations/schema_v2.dart' as v2;
import 'generated_migrations/schema_v3.dart' as v3;

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('1 → 2 matches a freshly created version 2', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 2);
    await db.close();
  });

  test('1 → 2 keeps books and gives them the inverting dark style', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    await old.customStatement(
      'INSERT INTO books (id, title, authors_json, format, file_path, '
      'cover_path, file_size_bytes, file_checksum, reading_status, added_at, '
      'updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        'b1',
        'Old book',
        '["A. Author"]',
        'pdf',
        'books/b1/publication.pdf',
        'books/b1/cover.png',
        2048,
        sampleChecksum,
        'reading',
        1,
        2,
      ],
    );
    await old.close();

    final db = AppDatabase(schema.newConnection());
    final row = await db.select(db.books).getSingle();
    expect(row.title, 'Old book');
    expect(row.authorsJson, ['A. Author']);
    expect(row.coverPath, 'books/b1/cover.png');
    expect(row.readingStatus, ReadingStatus.reading);
    expect(row.updatedAt, 2);
    expect(row.pdfDarkStyle, PdfDarkStyle.invertAll);

    // The new column's CHECK holds after the migration too.
    await expectLater(
      db.customStatement(
        "UPDATE books SET pdf_dark_style = 'neon' WHERE id = 'b1'",
      ),
      throwsA(anything),
    );
    await db.close();
  });

  for (final from in [1, 2, 3]) {
    test('$from → 4 matches a freshly created version 4', () async {
      final schema = await verifier.schemaAt(from);
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 4);
      await db.close();
    });
  }

  test(
    '3 → 4 keeps quotes and adds vocabulary that outlives its book',
    () async {
      final schema = await verifier.schemaAt(3);
      final old = v3.DatabaseAtV3(schema.newConnection());
      await old.customStatement(
        'INSERT INTO books (id, title, authors_json, format, file_path, '
        'file_size_bytes, file_checksum, reading_status, added_at, '
        'updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'b1',
          'Old book',
          '[]',
          'epub',
          'books/b1/publication.epub',
          2048,
          sampleChecksum,
          'reading',
          1,
          2,
        ],
      );
      await old.customStatement(
        'INSERT INTO quotes (id, book_id, locator_json, text, created_at, '
        "updated_at) VALUES ('q1', 'b1', '{}', 'A line.', 3, 3)",
      );
      await old.close();

      final db = AppDatabase(schema.newConnection());
      expect((await db.select(db.quotes).getSingle()).quoteText, 'A line.');
      expect(await db.select(db.vocabularyWords).get(), isEmpty);

      Future<void> insertWord(String id, String word, String key) =>
          db.customStatement(
            'INSERT INTO vocabulary_words (id, word, word_key, meanings_json, '
            'sentence, book_id, book_title, locator_json, created_at, '
            "updated_at) VALUES (?, ?, ?, '[]', 'A word here.', 'b1', "
            "'Old book', '{}', 4, 4)",
            [id, word, key],
          );
      await insertWord('w1', 'London', 'london');
      // One entry per word, whatever its case; the key must match the word.
      await expectLater(
        insertWord('w2', 'LONDON', 'london'),
        throwsA(anything),
      );
      await expectLater(insertWord('w3', 'Paris', 'rome'), throwsA(anything));
      await expectLater(
        db.customStatement(
          'INSERT INTO vocabulary_words (id, word, word_key, meanings_json, '
          "created_at, updated_at) VALUES ('w4', 'x', 'x', '{}', 5, 5)",
        ),
        throwsA(anything),
      );

      // Removing the book keeps the word and its copied title.
      await db.customStatement("DELETE FROM books WHERE id = 'b1'");
      final word = await db.select(db.vocabularyWords).getSingle();
      expect(word.bookId, isNull);
      expect(word.bookTitle, 'Old book');
      expect(word.sentence, 'A word here.');
      expect(await db.select(db.quotes).get(), isEmpty);
      await db.close();
    },
  );

  test('2 → 3 keeps books and their bookmarks, and adds quotes', () async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.customStatement(
      'INSERT INTO books (id, title, authors_json, format, file_path, '
      'file_size_bytes, file_checksum, reading_status, added_at, '
      'updated_at, pdf_dark_style) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        'b1',
        'Old book',
        '[]',
        'epub',
        'books/b1/publication.epub',
        2048,
        sampleChecksum,
        'reading',
        1,
        2,
        'keepColors',
      ],
    );
    await old.customStatement(
      'INSERT INTO bookmarks (id, book_id, locator_json, created_at, '
      'updated_at) VALUES (?, ?, ?, ?, ?)',
      ['m1', 'b1', '{}', 3, 3],
    );
    await old.close();

    final db = AppDatabase(schema.newConnection());
    final book = await db.select(db.books).getSingle();
    expect(book.title, 'Old book');
    expect(book.pdfDarkStyle, PdfDarkStyle.keepColors);
    expect((await db.select(db.bookmarks).getSingle()).id, 'm1');
    expect(await db.select(db.quotes).get(), isEmpty);

    await db.customStatement(
      'INSERT INTO quotes (id, book_id, locator_json, text, created_at, '
      'updated_at) VALUES (?, ?, ?, ?, ?, ?)',
      ['q1', 'b1', '{}', 'A line.', 4, 4],
    );
    // A blank quote and invalid locator JSON are refused.
    await expectLater(
      db.customStatement(
        'INSERT INTO quotes (id, book_id, locator_json, text, created_at, '
        "updated_at) VALUES ('q2', 'b1', '{}', '  ', 5, 5)",
      ),
      throwsA(anything),
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO quotes (id, book_id, locator_json, text, created_at, '
        "updated_at) VALUES ('q3', 'b1', 'nope', 'x', 5, 5)",
      ),
      throwsA(anything),
    );
    // Removing the book removes its quotes.
    await db.customStatement("DELETE FROM books WHERE id = 'b1'");
    expect(await db.select(db.quotes).get(), isEmpty);
    await db.close();
  });
}

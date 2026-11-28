import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/data/database/app_database.dart';
import 'package:thaal/domain/entities/enums.dart';

import '../../support/fixtures.dart';
import 'generated_migrations/schema.dart';
import 'generated_migrations/schema_v1.dart' as v1;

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
}

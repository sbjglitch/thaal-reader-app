import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/library/presentation/widgets/book_cover.dart';
import 'package:thaal/features/library/presentation/widgets/book_grid_tile.dart';

import '../../support/fixtures.dart';

void main() {
  Future<void> pumpCover(
    WidgetTester tester, {
    PublicationFormat format = PublicationFormat.epub,
    double width = 110,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Center(
        child: BookCover(
          book: sampleBook(format: format),
          width: width,
          height: width * 1.5,
        ),
      ),
    ),
  );

  group('BookCloth', () {
    test('is the same for a book every time', () {
      expect(BookCloth.of('book-1'), same(BookCloth.of('book-1')));
      expect(BookCloth.values, contains(BookCloth.of('book-1')));
    });

    test('spreads books across the cloths', () {
      final used = {for (var i = 0; i < 60; i++) BookCloth.of('book-$i')};
      expect(used.length, BookCloth.values.length);
    });
  });

  testWidgets('a wide drawn cover shows the title and author', (tester) async {
    await pumpCover(tester);

    expect(find.text('Sample Book'), findsOneWidget);
    expect(find.text('A. Author'), findsOneWidget);
    expect(find.text('PDF'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PDF covers carry a format tag', (tester) async {
    await pumpCover(tester, format: PublicationFormat.pdf);
    expect(find.text('PDF'), findsOneWidget);
  });

  testWidgets('a small cover shows no text', (tester) async {
    await pumpCover(tester, width: 48);

    expect(find.byType(Text), findsNothing);
    expect(tester.getSize(find.byType(BookCover)), const Size(48, 72));
  });

  testWidgets('cover text keeps its size under large system text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpCover(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Sample Book'), findsOneWidget);
  });

  group('gridStatus', () {
    LibraryItem item(
      ReadingStatus status, {
      double? progression,
      bool file = true,
    }) => LibraryItem(
      book: sampleBook().copyWith(readingStatus: status),
      fileAvailable: file,
      progression: progression,
    );

    test('describes each reading status', () {
      expect(gridStatus(item(ReadingStatus.unread)), ('Not started', false));
      expect(gridStatus(item(ReadingStatus.reading, progression: 0.426)), (
        '43% read',
        false,
      ));
      expect(gridStatus(item(ReadingStatus.reading)), ('Reading', false));
      expect(gridStatus(item(ReadingStatus.finished)), ('Finished', false));
    });

    test('a missing file is a warning and wins', () {
      expect(
        gridStatus(item(ReadingStatus.reading, progression: 0.5, file: false)),
        ('File missing', true),
      );
    });
  });
}

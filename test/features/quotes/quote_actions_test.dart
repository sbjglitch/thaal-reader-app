import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/features/quotes/application/quotes.dart';

import '../../support/fixtures.dart';
import 'quotes_list_test.dart' show MemoryQuoteRepository;

void main() {
  late MemoryQuoteRepository repository;
  late QuoteActions actions;
  const locator = LocatorEnvelope(
    format: PublicationFormat.epub,
    locator: {'href': 'c3'},
  );

  setUp(() {
    repository = MemoryQuoteRepository();
    actions = QuoteActions(
      repository,
      clock: () => fixedTime,
      newId: () => 'q-1',
    );
  });

  test('saves the trimmed text with its place and time', () async {
    final quote = await actions.add('book-1', locator, '  A line.\n');
    expect(quote.text, 'A line.');
    expect(repository.items.single.id, 'q-1');
    expect(
      repository.items.single.locator
          .decode(PublicationFormat.epub)
          ?.locator['href'],
      'c3',
    );
    expect(repository.items.single.createdAt, fixedTime);
  });

  test('refuses blank text and saves nothing', () async {
    await expectLater(
      actions.add('book-1', locator, ' \n '),
      throwsArgumentError,
    );
    expect(repository.items, isEmpty);
  });

  test('delete and restore', () async {
    final quote = await actions.add('book-1', locator, 'A line.');
    await actions.delete(quote);
    expect(repository.items, isEmpty);
    await actions.restore(quote);
    expect(repository.items.single.id, 'q-1');
  });
}

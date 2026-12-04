import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/services/pdf_sentence_around.dart';

void main() {
  const page =
      'Chapter one\nThe cat sat down. A dog saw the cat and ran.\n'
      'Later the cat slept.';

  /// [near] as Android gives it: the text up to a letter of the copy of
  /// [word] that starts at [start].
  int nearOf(int start) => start + 2;

  test('takes the sentence around the copy the selection points at', () {
    final second = page.indexOf('cat', page.indexOf('saw'));
    expect(
      pdfSentenceAround(pageText: page, selected: 'cat', near: nearOf(second)),
      'A dog saw the cat and ran.',
    );
    final third = page.lastIndexOf('cat');
    expect(
      pdfSentenceAround(pageText: page, selected: 'cat', near: nearOf(third)),
      'Later the cat slept.',
    );
  });

  test('a position a few letters off still finds the nearest copy', () {
    final first = page.indexOf('cat');
    expect(
      pdfSentenceAround(pageText: page, selected: 'cat', near: first + 6),
      'The cat sat down.',
    );
    expect(
      pdfSentenceAround(pageText: page, selected: 'cat', near: first - 2),
      'The cat sat down.',
    );
  });

  test('a selection of several words', () {
    expect(
      pdfSentenceAround(
        pageText: page,
        selected: 'saw the cat',
        near: nearOf(page.indexOf('saw')),
      ),
      'A dog saw the cat and ran.',
    );
  });

  test('a line break ends the sentence, like a heading', () {
    expect(
      pdfSentenceAround(pageText: page, selected: 'Chapter', near: 2),
      'Chapter one',
    );
  });

  test('a sentence longer than the context is marked as cut', () {
    final long = '${'word ' * 100}target ${'word ' * 100}';
    final sentence = pdfSentenceAround(
      pageText: long,
      selected: 'target',
      near: long.indexOf('target') + 1,
      context: 20,
    );
    expect(sentence, startsWith('…'));
    expect(sentence, endsWith('…'));
    expect(sentence, contains('target'));
  });

  test('null when the selection is not in the page text', () {
    expect(
      pdfSentenceAround(pageText: page, selected: 'horse', near: 5),
      isNull,
    );
    expect(pdfSentenceAround(pageText: page, selected: ' ', near: 5), isNull);
  });
}

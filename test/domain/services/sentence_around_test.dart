import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/services/sentence_around.dart';

void main() {
  test('cuts at the sentence ends on either side', () {
    expect(
      sentenceAround(
        before: 'It rained. The joys of childhood are ',
        selected: 'ephemeral',
        after: ', she said. Then she left.',
      ),
      'The joys of childhood are ephemeral, she said.',
    );
  });

  test('handles closing quotes, question marks and line breaks', () {
    expect(
      sentenceAround(
        before: '“Are you coming?” he asked.\nShe was ',
        selected: 'reluctant',
        after: ' to answer! Silence.',
      ),
      'She was reluctant to answer!',
    );
    expect(
      sentenceAround(
        before: 'He said “Go.” Then ',
        selected: 'nothing',
        after: ' happened.',
      ),
      'Then nothing happened.',
    );
  });

  test('a selection ending a sentence takes nothing after it', () {
    expect(
      sentenceAround(
        before: 'First. It was ',
        selected: 'over.',
        after: ' Next one.',
      ),
      'It was over.',
    );
  });

  test('marks a sentence cut where the context ends', () {
    expect(
      sentenceAround(
        before: 'a very long sentence without an end and ',
        selected: 'word',
        after: ' that keeps going',
      ),
      '…a very long sentence without an end and word that keeps going…',
    );
  });

  test('keeps decimals and abbreviations inside words', () {
    expect(
      sentenceAround(
        before: 'It cost 3.50 and was ',
        selected: 'cheap',
        after: '.',
      ),
      '…It cost 3.50 and was cheap.',
    );
  });

  test('no context gives just the selection; none gives null', () {
    expect(sentenceAround(selected: '  word '), 'word');
    expect(sentenceAround(selected: ' '), isNull);
    expect(sentenceAround(selected: null), isNull);
  });
}

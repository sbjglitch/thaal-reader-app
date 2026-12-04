import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/services/dictionary.dart';

void main() {
  group('dictionaryKey', () {
    test('trims punctuation and quotes and lowers case', () {
      expect(dictionaryKey('  “Ephemeral,” '), 'ephemeral');
      expect(dictionaryKey('(Serendipity).'), 'serendipity');
      expect(dictionaryKey('—well—'), 'well');
    });

    test('keeps inner hyphens and apostrophes, straightened', () {
      expect(dictionaryKey('short-lived'), 'short-lived');
      expect(dictionaryKey('o’clock'), "o'clock");
      expect(dictionaryKey('teacher’s'), 'teacher');
    });

    test('collapses spaces in short phrases', () {
      expect(dictionaryKey('give\n  up'), 'give up');
      expect(dictionaryKey('in spite of'), 'in spite of');
    });

    test('refuses nothing, and more than a short phrase', () {
      expect(dictionaryKey(' … '), isNull);
      expect(dictionaryKey(''), isNull);
      expect(dictionaryKey('one two three four five'), isNull);
      expect(dictionaryKey('a' * (maxLookUpLength + 1)), isNull);
    });

    test('keeps letters of other scripts', () {
      expect(dictionaryKey('«Café»'), 'café');
    });
  });

  group('regularBaseForms', () {
    test('nouns', () {
      expect(regularBaseForms('books'), contains('book'));
      expect(regularBaseForms('boxes'), contains('box'));
      expect(regularBaseForms('churches'), contains('church'));
      expect(regularBaseForms('studies'), contains('study'));
    });

    test('verbs, including doubled consonants', () {
      expect(regularBaseForms('walked'), contains('walk'));
      expect(regularBaseForms('making'), contains('make'));
      expect(regularBaseForms('stopped'), contains('stop'));
      expect(regularBaseForms('running'), contains('run'));
    });

    test('adjectives', () {
      expect(regularBaseForms('bigger'), contains('big'));
      expect(regularBaseForms('happiest'), contains('happy'));
      expect(regularBaseForms('nicer'), contains('nice'));
    });

    test('short words and the word itself are not offered', () {
      expect(regularBaseForms('is'), isEmpty);
      expect(regularBaseForms('book'), isNot(contains('book')));
    });
  });
}

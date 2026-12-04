/// A word's part of speech, as the dictionary gives it.
enum WordClass { noun, verb, adjective, adverb }

/// One meaning of a word: its definition, an example of its use and other
/// words with the same meaning.
final class WordMeaning {
  const WordMeaning({
    required this.wordClass,
    required this.definition,
    this.example,
    this.synonyms = const [],
  });

  final WordClass wordClass;
  final String definition;
  final String? example;
  final List<String> synonyms;
}

/// What the dictionary says about one word, [headword] as it is printed
/// ("London", "run"), its meanings most common first.
final class DictionaryEntry {
  const DictionaryEntry({required this.headword, required this.meanings});

  final String headword;
  final List<WordMeaning> meanings;
}

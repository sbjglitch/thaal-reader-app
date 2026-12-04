import '../entities/dictionary_entry.dart';

/// The offline dictionary (READER_ENGINE_SPECIFICATION.md §11.6). Looked-up
/// words are private reading content: never log them.
abstract interface class Dictionary {
  /// Entries for [key] (from [dictionaryKey]) and for the words it is a
  /// form of ("ran" → run), the word itself first; empty when it is not
  /// in the dictionary. Throws [DictionaryUnavailable] when the dictionary
  /// cannot be opened.
  Future<List<DictionaryEntry>> lookUp(String key);
}

/// The dictionary could not be prepared or opened.
final class DictionaryUnavailable implements Exception {
  const DictionaryUnavailable(this.reason);

  /// Diagnostic code, never user content.
  final String reason;

  @override
  String toString() => 'DictionaryUnavailable($reason)';
}

/// The longest selection looked up, in characters and words: a word or a
/// short phrase ("give up", "in spite of").
const int maxLookUpLength = 60;
const int maxLookUpWords = 4;

/// What to look up for a selection: lower-case, trimmed of surrounding
/// punctuation and quotes, curly apostrophes made straight and spaces
/// collapsed. Null when nothing is left or it is longer than a short
/// phrase.
String? dictionaryKey(String selection) {
  var text = selection
      .replaceAll(RegExp('[‘’ʼ]'), "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();
  // Leading and trailing characters that are neither letters nor digits.
  text = text
      .replaceAll(RegExp(r'^[^\p{L}\p{N}]+', unicode: true), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+$', unicode: true), '');
  // "teacher's" → "teacher".
  if (text.endsWith("'s")) text = text.substring(0, text.length - 2);
  if (text.isEmpty || text.length > maxLookUpLength) return null;
  if (text.split(' ').length > maxLookUpWords) return null;
  return text;
}

/// Base forms that [word] may be a regular inflection of ("books" → book,
/// "walked" → walk, walke; "stopped" → stop), by WordNet's detachment
/// rules; the dictionary keeps those it knows. Irregular forms come from
/// the dictionary itself.
List<String> regularBaseForms(String word) {
  const suffixes = [
    // Nouns.
    ('ses', 's'), ('xes', 'x'), ('zes', 'z'), ('ches', 'ch'),
    ('shes', 'sh'), ('men', 'man'), ('ies', 'y'), ('s', ''),
    // Verbs.
    ('es', 'e'), ('es', ''), ('ed', 'e'), ('ed', ''), ('ing', 'e'),
    ('ing', ''),
    // Adjectives.
    ('er', ''), ('est', ''), ('er', 'e'), ('est', 'e'), ('ier', 'y'),
    ('iest', 'y'),
  ];
  final forms = <String>{};
  for (final (suffix, ending) in suffixes) {
    if (!word.endsWith(suffix) || word.length <= suffix.length + 1) continue;
    final stem = word.substring(0, word.length - suffix.length);
    forms.add('$stem$ending');
    // A doubled final consonant: "stopped" → stop, "bigger" → big.
    final n = stem.length;
    if (ending.isEmpty &&
        n >= 3 &&
        stem[n - 1] == stem[n - 2] &&
        !'aeiou'.contains(stem[n - 1])) {
      forms.add(stem.substring(0, n - 1));
    }
  }
  forms.remove(word);
  return forms.toList();
}

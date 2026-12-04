import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/utils/languages.dart';

void main() {
  test('codes are unique and the list is sorted by name', () {
    final codes = languages.map((l) => l.code).toSet();
    expect(codes, hasLength(languages.length));
    final names = languages.map((l) => l.name).toList();
    expect(names, [...names]..sort());
  });

  test('tags match on their primary subtag, ignoring case', () {
    expect(languageForTag('en')?.name, 'English');
    expect(languageForTag('en-US')?.name, 'English');
    expect(languageForTag('ML')?.name, 'Malayalam');
    expect(languageForTag('pt_BR')?.name, 'Portuguese');
    expect(languageForTag('tok'), isNull);
  });

  test('labels show the language, the specific tag, or the raw tag', () {
    expect(languageLabel('en'), 'English');
    expect(languageLabel('en-US'), 'English (en-US)');
    expect(languageLabel('tok'), 'tok');
  });

  test('search matches English names, native names and codes', () {
    final malayalam = languageForTag('ml')!;
    expect(malayalam.matches('mala'), isTrue);
    expect(malayalam.matches('മലയ'), isTrue);
    expect(malayalam.matches('ml'), isTrue);
    expect(malayalam.matches('m'), isTrue);
    expect(malayalam.matches('tamil'), isFalse);
  });
}

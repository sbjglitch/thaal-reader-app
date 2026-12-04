/// A language a book can be set to, by its shortest ISO 639 code: the
/// primary subtag of a BCP 47 tag, which is what EPUB metadata uses.
final class Language {
  const Language(this.code, this.name, this.nativeName);

  final String code;

  /// English name, used for sorting and display.
  final String name;

  /// The language's name for itself, shown alongside and searchable.
  final String nativeName;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return name.toLowerCase().contains(q) ||
        nativeName.toLowerCase().contains(q) ||
        code == q;
  }
}

/// Languages offered when editing a book, sorted by English name. Books
/// may carry other codes from their own metadata; those are kept and shown
/// as the code.
const List<Language> languages = [
  Language('af', 'Afrikaans', 'Afrikaans'),
  Language('sq', 'Albanian', 'Shqip'),
  Language('am', 'Amharic', 'አማርኛ'),
  Language('ar', 'Arabic', 'العربية'),
  Language('hy', 'Armenian', 'Հայերեն'),
  Language('as', 'Assamese', 'অসমীয়া'),
  Language('az', 'Azerbaijani', 'Azərbaycan'),
  Language('eu', 'Basque', 'Euskara'),
  Language('be', 'Belarusian', 'Беларуская'),
  Language('bn', 'Bengali', 'বাংলা'),
  Language('bs', 'Bosnian', 'Bosanski'),
  Language('bg', 'Bulgarian', 'Български'),
  Language('my', 'Burmese', 'မြန်မာ'),
  Language('ca', 'Catalan', 'Català'),
  Language('zh', 'Chinese', '中文'),
  Language('hr', 'Croatian', 'Hrvatski'),
  Language('cs', 'Czech', 'Čeština'),
  Language('da', 'Danish', 'Dansk'),
  Language('nl', 'Dutch', 'Nederlands'),
  Language('en', 'English', 'English'),
  Language('eo', 'Esperanto', 'Esperanto'),
  Language('et', 'Estonian', 'Eesti'),
  Language('fil', 'Filipino', 'Filipino'),
  Language('fi', 'Finnish', 'Suomi'),
  Language('fr', 'French', 'Français'),
  Language('gl', 'Galician', 'Galego'),
  Language('ka', 'Georgian', 'ქართული'),
  Language('de', 'German', 'Deutsch'),
  Language('el', 'Greek', 'Ελληνικά'),
  Language('gu', 'Gujarati', 'ગુજરાતી'),
  Language('he', 'Hebrew', 'עברית'),
  Language('hi', 'Hindi', 'हिन्दी'),
  Language('hu', 'Hungarian', 'Magyar'),
  Language('is', 'Icelandic', 'Íslenska'),
  Language('id', 'Indonesian', 'Bahasa Indonesia'),
  Language('ga', 'Irish', 'Gaeilge'),
  Language('it', 'Italian', 'Italiano'),
  Language('ja', 'Japanese', '日本語'),
  Language('kn', 'Kannada', 'ಕನ್ನಡ'),
  Language('kk', 'Kazakh', 'Қазақ'),
  Language('km', 'Khmer', 'ខ្មែរ'),
  Language('ko', 'Korean', '한국어'),
  Language('lo', 'Lao', 'ລາວ'),
  Language('la', 'Latin', 'Latina'),
  Language('lv', 'Latvian', 'Latviešu'),
  Language('lt', 'Lithuanian', 'Lietuvių'),
  Language('mk', 'Macedonian', 'Македонски'),
  Language('ms', 'Malay', 'Bahasa Melayu'),
  Language('ml', 'Malayalam', 'മലയാളം'),
  Language('mr', 'Marathi', 'मराठी'),
  Language('mn', 'Mongolian', 'Монгол'),
  Language('ne', 'Nepali', 'नेपाली'),
  Language('nb', 'Norwegian Bokmål', 'Norsk bokmål'),
  Language('or', 'Odia', 'ଓଡ଼ିଆ'),
  Language('fa', 'Persian', 'فارسی'),
  Language('pl', 'Polish', 'Polski'),
  Language('pt', 'Portuguese', 'Português'),
  Language('pa', 'Punjabi', 'ਪੰਜਾਬੀ'),
  Language('ro', 'Romanian', 'Română'),
  Language('ru', 'Russian', 'Русский'),
  Language('sa', 'Sanskrit', 'संस्कृतम्'),
  Language('sr', 'Serbian', 'Српски'),
  Language('si', 'Sinhala', 'සිංහල'),
  Language('sk', 'Slovak', 'Slovenčina'),
  Language('sl', 'Slovenian', 'Slovenščina'),
  Language('es', 'Spanish', 'Español'),
  Language('sw', 'Swahili', 'Kiswahili'),
  Language('sv', 'Swedish', 'Svenska'),
  Language('ta', 'Tamil', 'தமிழ்'),
  Language('te', 'Telugu', 'తెలుగు'),
  Language('th', 'Thai', 'ไทย'),
  Language('bo', 'Tibetan', 'བོད་ཡིག'),
  Language('tr', 'Turkish', 'Türkçe'),
  Language('uk', 'Ukrainian', 'Українська'),
  Language('ur', 'Urdu', 'اردو'),
  Language('uz', 'Uzbek', 'Oʻzbek'),
  Language('vi', 'Vietnamese', 'Tiếng Việt'),
  Language('cy', 'Welsh', 'Cymraeg'),
];

/// The listed language for a BCP 47 [tag] such as `en`, `en-US` or `ML`,
/// matched on its primary subtag; null when it is not in [languages].
Language? languageForTag(String tag) {
  final primary = tag.trim().split(RegExp('[-_]')).first.toLowerCase();
  for (final language in languages) {
    if (language.code == primary) return language;
  }
  return null;
}

/// How a stored language tag is shown: "English", "English (en-US)" when
/// the tag is more specific than the language, or the tag itself when the
/// language is not listed.
String languageLabel(String tag) {
  final trimmed = tag.trim();
  final language = languageForTag(trimmed);
  if (language == null) return trimmed;
  return trimmed.toLowerCase() == language.code
      ? language.name
      : '${language.name} ($trimmed)';
}

/// Reading theme for the publication surface, independent of the app theme
/// (UI/UX §3.4). Sepia and twilight are fixed page colours that do not follow
/// the app theme.
enum ReadingTheme { system, light, dark, sepia, twilight }

/// PDF page colours. [dark] inverts the page; how pictures are treated is
/// chosen per book (`PdfDarkStyle`).
enum PdfTheme { light, dark }

/// How pages advance.
enum PageLayout { paginated, scroll }

/// How the page moves when it turns in a paginated layout (UI/UX §7.3,
/// turning pages); EPUB and PDF alike.
enum PageTurnStyle {
  /// The page slides out as the new one slides in beside it.
  slide,

  /// The page slides off over the next one, which stays still; turning
  /// back, the previous page slides in over the current one.
  cover,

  /// The page rolls up from its right edge and away, showing its back;
  /// turning back, the previous page unrolls over the current one. Falls
  /// back to [cover] where the curl cannot be drawn.
  curl,

  /// The new page replaces the old one without moving.
  none,
}

/// How a PDF page is scaled to the screen.
enum PdfPageFit { width, page }

/// EPUB text alignment. [original] keeps the publication's own styles;
/// the others override them. [start] is left-aligned in left-to-right text.
enum TextAlignment { original, start, justify }

/// EPUB font. [original] keeps the publication's fonts; [serif] and
/// [sansSerif] use the device's own fonts of that kind, so nothing is
/// bundled.
enum FontFace { original, serif, sansSerif }

/// Reading preferences, applied to every book (UI/UX §7.6). They are global
/// defaults only: there are no per-book overrides in the MVP, so this is the
/// single source of truth.
final class ReaderPreferences {
  const ReaderPreferences({
    this.theme = ReadingTheme.system,
    double fontScale = defaultFontScale,
    this.epubLayout = PageLayout.paginated,
    this.pdfLayout = PageLayout.paginated,
    this.pdfFit = PdfPageFit.width,
    this.pdfTheme = PdfTheme.light,
    this.pdfCropMargins = true,
    double pageMargins = defaultPageMargins,
    double verticalMargins = defaultVerticalMargins,
    this.textAlignment = TextAlignment.original,
    this.fontFace = FontFace.original,
    this.pageTurn = PageTurnStyle.slide,
  }) : fontScale = fontScale < minFontScale
           ? minFontScale
           : (fontScale > maxFontScale ? maxFontScale : fontScale),
       pageMargins = pageMargins < minPageMargins
           ? minPageMargins
           : (pageMargins > maxPageMargins ? maxPageMargins : pageMargins),
       // Written so that NaN also falls to the minimum (const-safe).
       verticalMargins = !(verticalMargins >= minVerticalMargins)
           ? minVerticalMargins
           : (verticalMargins > maxVerticalMargins
                 ? maxVerticalMargins
                 : verticalMargins);

  static const double minFontScale = 0.8;
  static const double maxFontScale = 2.0;
  static const double defaultFontScale = 1.0;

  static const double minPageMargins = 0.5;
  static const double maxPageMargins = 2.0;
  static const double defaultPageMargins = 1.0;

  static const double minVerticalMargins = 0;
  static const double maxVerticalMargins = 64;
  static const double defaultVerticalMargins = 0;

  /// Applies to EPUB only.
  final ReadingTheme theme;

  /// EPUB text size relative to the publication's own size, clamped to
  /// [minFontScale]–[maxFontScale].
  final double fontScale;
  final PageLayout epubLayout;
  final PageLayout pdfLayout;
  final PdfPageFit pdfFit;

  /// Applies to PDF only; [theme] is the EPUB reading theme.
  final PdfTheme pdfTheme;

  /// Applies to paginated PDF only: pages are shown cropped to their
  /// printed part, so the text fills the screen.
  final bool pdfCropMargins;

  /// EPUB side margins relative to the engine's default (1.0), clamped to
  /// [minPageMargins]–[maxPageMargins].
  final double pageMargins;

  /// Extra space above and below EPUB pages, in logical pixels, clamped to
  /// [minVerticalMargins]–[maxVerticalMargins]. The engine has no such setting, so the app
  /// leaves this space around the reader view in the page colour.
  final double verticalMargins;

  /// Applies to EPUB only.
  final TextAlignment textAlignment;

  /// Applies to EPUB only.
  final FontFace fontFace;

  /// Applies to paginated layouts of both formats.
  final PageTurnStyle pageTurn;

  ReaderPreferences copyWith({
    ReadingTheme? theme,
    double? fontScale,
    PageLayout? epubLayout,
    PageLayout? pdfLayout,
    PdfPageFit? pdfFit,
    PdfTheme? pdfTheme,
    bool? pdfCropMargins,
    double? pageMargins,
    double? verticalMargins,
    TextAlignment? textAlignment,
    FontFace? fontFace,
    PageTurnStyle? pageTurn,
  }) {
    return ReaderPreferences(
      theme: theme ?? this.theme,
      fontScale: fontScale ?? this.fontScale,
      epubLayout: epubLayout ?? this.epubLayout,
      pdfLayout: pdfLayout ?? this.pdfLayout,
      pdfFit: pdfFit ?? this.pdfFit,
      pdfTheme: pdfTheme ?? this.pdfTheme,
      pdfCropMargins: pdfCropMargins ?? this.pdfCropMargins,
      pageMargins: pageMargins ?? this.pageMargins,
      verticalMargins: verticalMargins ?? this.verticalMargins,
      textAlignment: textAlignment ?? this.textAlignment,
      fontFace: fontFace ?? this.fontFace,
      pageTurn: pageTurn ?? this.pageTurn,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderPreferences &&
      other.theme == theme &&
      other.fontScale == fontScale &&
      other.epubLayout == epubLayout &&
      other.pdfLayout == pdfLayout &&
      other.pdfFit == pdfFit &&
      other.pdfTheme == pdfTheme &&
      other.pdfCropMargins == pdfCropMargins &&
      other.pageMargins == pageMargins &&
      other.verticalMargins == verticalMargins &&
      other.textAlignment == textAlignment &&
      other.fontFace == fontFace &&
      other.pageTurn == pageTurn;

  @override
  int get hashCode => Object.hash(
    theme,
    fontScale,
    epubLayout,
    pdfLayout,
    pdfFit,
    pdfTheme,
    pdfCropMargins,
    pageMargins,
    verticalMargins,
    textAlignment,
    fontFace,
    pageTurn,
  );
}

/// Screen brightness while reading. It is separate from
/// [ReaderPreferences] because it never reaches the reader engine, and it
/// is not backed up: the right level depends on the device's screen.
final class ReaderBrightness {
  const ReaderBrightness({
    this.followsSystem = true,
    double level = defaultLevel,
  }) : level = level < minLevel
           ? minLevel
           : (level > maxLevel ? maxLevel : level);

  /// Low enough for reading in the dark without the page disappearing.
  static const double minLevel = 0.05;
  static const double maxLevel = 1.0;
  static const double defaultLevel = 0.5;

  /// The system (and auto-brightness, if on) decides; [level] is kept for
  /// when the user turns this off again.
  final bool followsSystem;

  /// The chosen window brightness, clamped to [minLevel]–[maxLevel].
  final double level;

  @override
  bool operator ==(Object other) =>
      other is ReaderBrightness &&
      other.followsSystem == followsSystem &&
      other.level == level;

  @override
  int get hashCode => Object.hash(followsSystem, level);
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_color_tokens.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/app/theme/reading_page_colors.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/entities/pdf_page_text.dart';
import 'package:thaal/domain/entities/reader_preferences.dart';
import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/features/bookmarks/application/bookmarks.dart';
import 'package:thaal/features/highlights/application/highlights.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/reader/application/reader_controller.dart';
import 'package:thaal/features/reader/application/reader_preferences_controller.dart';
import 'package:thaal/features/reader/presentation/opening_cover.dart';
import 'package:thaal/features/reader/presentation/page_color_filter.dart';
import 'package:thaal/features/reader/presentation/page_turn_gestures.dart';
import 'package:thaal/features/reader/presentation/page_turn_transition.dart';
import 'package:thaal/features/reader/presentation/pdf_page_filter.dart';
import 'package:thaal/features/reader/presentation/pdf_text_selection_layer.dart';
import 'package:thaal/features/reader/presentation/reader_screen.dart';
import 'package:thaal/features/reader/presentation/reader_scrubber.dart';
import 'package:thaal/features/reader/presentation/reader_search_sheet.dart';
import 'package:thaal/features/reader/presentation/zoomable_pdf_page.dart';
import 'package:thaal/services/library/book_cover_service.dart';
import 'package:thaal/services/library/pdf_reading_pages.dart';
import 'package:thaal/services/platform/system_bars.dart';
import 'package:thaal/services/reader/publication_reader.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/screen_sizes.dart';
import '../bookmarks/fake_bookmarks.dart';
import '../highlights/fake_highlights.dart';
import '../highlights/highlight_widgets_test.dart' show sampleHighlight;
import 'fake_publication_reader.dart';
import 'fake_screen_brightness.dart';
import 'progress_saver_test.dart' show position;

/// Controller double that exposes a fixed state.
class _StaticController extends ReaderController {
  _StaticController(super.request, this._state);

  final ReaderState _state;
  // Lives as long as the test; nothing listens after it ends.
  // ignore: close_sinks
  final noticeController = StreamController<ReaderNotice>.broadcast();

  @override
  Stream<ReaderNotice> get notices => noticeController.stream;
  final calls = <String>[];

  @override
  void pdfTextAction(
    int pageIndex,
    ReaderTextAction action,
    String text, {
    String? sentence,
  }) => calls.add('pdf-text:$pageIndex:${action.name}:$text:$sentence');

  @override
  ReaderState build() => _state;

  final brightnesses = <Brightness>[];

  @override
  Future<void> setAppBrightness(Brightness brightness) async =>
      brightnesses.add(brightness);

  /// As when the engine reports a new position.
  void report(ReaderState next) => state = next;

  @override
  Future<void> goForward() async => calls.add('forward');

  @override
  Future<void> goBackward() async => calls.add('backward');

  @override
  Future<bool> goToLocator(LocatorEnvelope locator) async {
    calls.add('locator:${locator.locator['href']}');
    return locator.locator['href'] != 'unresolvable';
  }

  @override
  Future<bool> goToTocEntry(TocEntry entry) async {
    calls.add('toc:${entry.title}');
    return false;
  }

  @override
  Future<void> search(String query) async => calls.add('search:$query');

  /// Results in chapter "missing" cannot be opened.
  @override
  Future<bool> goToSearchResult(ReaderSearchResult result) async {
    final href = result.locator.locator['href'];
    calls.add('result:$href');
    return href != 'missing';
  }

  /// Jumps past the middle of the book fail, to exercise the error path.
  @override
  Future<bool> goToProgression(double progression) async {
    calls.add('progression:${progression.toStringAsFixed(2)}');
    return progression <= 0.5;
  }
}

/// PDF pages drawn by the app. Unless [drawn] is set, they are never
/// finished drawing, so cards stay blank; counts what was asked for.
class _FakeCovers implements BookCoverService {
  final opened = <String>[];
  final crops = <bool>[];
  final pagesAsked = <int>[];
  final widths = <int>[];
  int closed = 0;

  /// What every page is drawn as, when set.
  File? drawn;

  /// Whether pages fail to draw, or the PDF cannot be opened for drawing.
  bool pagesFail = false;
  bool openFails = false;

  /// Whether this platform can draw PDF pages (not on iOS yet).
  bool pdfPages = true;

  /// Whether the pages' text can be selected; what a selection finds, and
  /// the sentence found around it; the selections asked for.
  bool text = false;
  PdfTextSelection? selection;
  String? sentence;
  final selections = <(int, PdfPagePoint, PdfPagePoint)>[];

  @override
  bool get canUsePdfPages => pdfPages;

  @override
  Future<PdfReadingPages> openReadingPages(
    String bookId, {
    required int width,
    required bool cropMargins,
  }) async {
    widths.add(width);
    opened.add(bookId);
    crops.add(cropMargins);
    if (openFails) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'fake');
    }
    return _FakePages(this, cropMargins);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePages implements PdfReadingPages {
  _FakePages(this.covers, this.cropMargins);

  final _FakeCovers covers;

  @override
  final bool cropMargins;

  @override
  int get pageCount => 20;

  @override
  Future<File> page(int pageIndex) {
    covers.pagesAsked.add(pageIndex);
    if (covers.pagesFail) {
      return Future.error(
        const CoverError(CoverErrorKind.pageUnavailable, 'fake'),
      );
    }
    final drawn = covers.drawn;
    return drawn == null ? Completer<File>().future : Future.value(drawn);
  }

  @override
  Future<PdfPageRegion> drawnRegion(int pageIndex) async => PdfPageRegion.whole;

  @override
  bool get supportsText => covers.text;

  @override
  Future<PdfTextSelection?> selectText(
    int pageIndex,
    PdfPagePoint start,
    PdfPagePoint stop,
  ) async {
    covers.selections.add((pageIndex, start, stop));
    return covers.selection;
  }

  @override
  Future<String?> sentenceAround(
    int pageIndex,
    PdfTextSelection selection,
  ) async => covers.sentence;

  @override
  Future<void> close() async => covers.closed++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records what the reader asks of the status bar.
class _FakeSystemBars implements SystemBars {
  final shown = <bool>[];

  @override
  Future<void> showStatusBar(bool visible) async => shown.add(visible);
}

/// Lets an animated page turn take its picture (real async work) and then
/// run out: the static controller never reports a new page.
Future<void> settleTurn(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  late FakePublicationReader reader;
  late MemoryBookmarkRepository bookmarks;
  late MemoryHighlightRepository highlights;
  late FakeScreenBrightness screen;
  late _FakeCovers covers;
  late _FakeSystemBars bars;
  _StaticController? controller;

  setUp(() {
    bookmarks = MemoryBookmarkRepository();
    highlights = MemoryHighlightRepository();
  });

  Future<void> pump(
    WidgetTester tester,
    ReaderState state, {
    Map<String, Object> preferences = const {},
    bool showControls = true,
    void Function(_FakeCovers covers)? setUpCovers,
  }) async {
    SharedPreferences.setMockInitialValues(preferences);
    final prefs = await SharedPreferences.getInstance();
    reader = FakePublicationReader();
    screen = FakeScreenBrightness();
    covers = _FakeCovers();
    setUpCovers?.call(covers);
    bars = _FakeSystemBars();
    final book = state is ReaderOpen ? state.book : sampleBook();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          publicationReaderProvider.overrideWithValue(reader),
          bookmarkRepositoryProvider.overrideWithValue(bookmarks),
          locatorInterpreterProvider.overrideWithValue(
            const HrefLocatorInterpreter(),
          ),
          highlightRepositoryProvider.overrideWithValue(highlights),
          bookHighlightsProvider.overrideWith(
            (ref, bookId) => highlightEntriesOf(
              highlights.watchHighlights(bookId),
              const HrefLocatorInterpreter(),
            ),
          ),
          bookBookmarksProvider.overrideWith(
            (ref, bookId) =>
                entriesOf(bookmarks.watchBookmarks(bookId), {book.id: book}),
          ),
          screenBrightnessProvider.overrideWithValue(screen),
          systemBarsProvider.overrideWithValue(bars),
          bookCoverServiceProvider.overrideWithValue(covers),
          libraryItemsProvider.overrideWith(
            (ref) =>
                Stream.value([LibraryItem(book: book, fileAvailable: true)]),
          ),
          readerControllerProvider.overrideWith2(
            (request) => controller = _StaticController(request, state),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const ReaderScreen(request: ReaderRequest('book-1')),
        ),
      ),
    );
    await tester.pump();
    // The reader opens with its controls hidden; most tests use them.
    if (showControls && reader.controls != null) {
      reader.controls!.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('opens with the controls hidden; a tap shows them', (
    tester,
  ) async {
    await pump(
      tester,
      ReaderOpen(book: sampleBook(), toc: const [], ready: true),
      showControls: false,
    );
    expect(find.byTooltip('Next page').hitTestable(), findsNothing);
    expect(find.bySemanticsLabel('Next page'), findsNothing);

    reader.controls!.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Next page').hitTestable(), findsOneWidget);
  });

  for (final theme in ['light', 'sepia', 'dark']) {
    testWidgets('the controls meet the accessibility guidelines ($theme)', (
      tester,
    ) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        preferences: {'reader.theme': theme},
      );
      await tester.pump(const Duration(milliseconds: 300));
      await expectAccessible(tester);
    });
  }

  group('reading theme colours', () {
    Color barColour(WidgetTester tester) => tester
        .widget<Material>(
          find
              .ancestor(
                of: find.byTooltip('Next page'),
                // The bars are the only Material raised above the page.
                matching: find.byWidgetPredicate(
                  (widget) => widget is Material && widget.elevation == 1,
                ),
              )
              .first,
        )
        .color!;

    testWidgets('EPUB bars and margins take the page colours', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        preferences: const {'reader.theme': 'sepia'},
      );
      expect(barColour(tester), ReadingPageColors.sepiaBackground);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        ReadingPageColors.sepiaBackground,
      );
      final title = tester.widget<Text>(find.text('Sample Book'));
      expect(title.style!.color, ReadingPageColors.sepiaText);
    });

    testWidgets('PDF bars keep the app colours', (tester) async {
      await pump(
        tester,
        ReaderOpen(
          book: sampleBook(format: PublicationFormat.pdf),
          toc: const [],
          ready: true,
        ),
        preferences: const {'reader.theme': 'sepia'},
      );
      expect(barColour(tester), AppColorTokens.light.surfaceElevated);
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(find.byIcon(Icons.text_fields), findsNothing);
    });
  });

  group('PDF theme', () {
    ColorFilter filter(WidgetTester tester) =>
        // The engine's page is hidden under the cropped one while that is
        // drawn; its filter is still set.
        tester
            .widget<PageColorFilter>(
              find.byType(PageColorFilter, skipOffstage: false),
            )
            .filter;
    ReaderOpen pdf(PdfDarkStyle style) => ReaderOpen(
      book: sampleBook(format: PublicationFormat.pdf)
          .copyWith(pdfDarkStyle: style),
      toc: const [],
      ready: true,
    );

    testWidgets('light leaves the page and app colours alone', (tester) async {
      await pump(tester, pdf(PdfDarkStyle.invertAll));
      expect(filter(tester), PdfPageFilter.none);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        isNull,
      );
    });

    testWidgets('dark inverts the page and darkens the surroundings', (
      tester,
    ) async {
      await pump(
        tester,
        pdf(PdfDarkStyle.invertAll),
        preferences: const {'reader.pdf.theme': 'dark'},
      );
      expect(filter(tester), PdfPageFilter.invertAll);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        ReadingPageColors.pdfDarkBackground,
      );
    });

    testWidgets('dark follows the book picture choice', (tester) async {
      await pump(
        tester,
        pdf(PdfDarkStyle.keepColors),
        preferences: const {'reader.pdf.theme': 'dark'},
      );
      expect(filter(tester), PdfPageFilter.keepColors);
    });

    testWidgets('EPUB is never filtered', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        preferences: const {'reader.pdf.theme': 'dark'},
      );
      expect(filter(tester), PdfPageFilter.none);
    });
  });

  group('top and bottom margins', () {
    EdgeInsetsGeometry margins(WidgetTester tester) => tester
        .widget<Padding>(
          find.byKey(
            const ValueKey('reader-vertical-margins'),
            skipOffstage: false,
          ),
        )
        .padding;

    testWidgets('leave space above and below EPUB pages', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        preferences: const {'reader.epub.verticalMargins': 32.0},
      );
      expect(margins(tester), const EdgeInsets.symmetric(vertical: 32));
    });

    testWidgets('do not apply to PDF', (tester) async {
      await pump(
        tester,
        ReaderOpen(
          book: sampleBook(format: PublicationFormat.pdf),
          toc: const [],
          ready: true,
        ),
        preferences: const {'reader.epub.verticalMargins': 32.0},
      );
      expect(margins(tester), EdgeInsets.zero);
    });
  });

  testWidgets('contents marks the chapter being read', (tester) async {
    await pump(
      tester,
      ReaderOpen(
        book: sampleBook(),
        toc: const [
          TocEntry(index: 0, title: 'One', depth: 0),
          TocEntry(index: 1, title: 'Two', depth: 0),
        ],
        ready: true,
        position: ReaderPosition(
          locator: position('c2').locator,
          chapterTitle: ' Two ',
        ),
      ),
    );
    await tester.tap(find.byTooltip('Contents'));
    await tester.pumpAndSettle();

    final two = tester.widget<ListTile>(
      find.ancestor(of: find.text('Two'), matching: find.byType(ListTile)),
    );
    final one = tester.widget<ListTile>(
      find.ancestor(of: find.text('One'), matching: find.byType(ListTile)),
    );
    expect(two.selected, isTrue);
    expect(one.selected, isFalse);
    expect(find.text('Reading'), findsOneWidget);
  });

  testWidgets('explains a missing file', (tester) async {
    await pump(tester, const ReaderUnavailable(ReaderProblem.missingFile));
    expect(find.text('The book file is missing'), findsOneWidget);
    expect(find.text('Back to library'), findsOneWidget);
  });

  testWidgets('a damaged file is explained without engine details', (
    tester,
  ) async {
    await pump(tester, const ReaderUnavailable(ReaderProblem.unreadable));
    expect(find.text('This book could not be opened'), findsOneWidget);
  });

  testWidgets('renders the engine view with title, contents and progress', (
    tester,
  ) async {
    await pump(
      tester,
      ReaderOpen(
        book: sampleBook(title: 'Middlemarch'),
        toc: const [TocEntry(index: 0, title: 'Prelude', depth: 0)],
        ready: true,
        position: position('c1', progression: 0.345),
      ),
    );

    expect(find.byKey(const Key('engine-view')), findsOneWidget);
    expect(find.text('Middlemarch'), findsOneWidget);
    // In the bottom bar, and in the footer it covers.
    expect(find.text('35%'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Next page'));
    await settleTurn(tester);
    expect(controller!.calls, ['forward']);

    await tester.tap(find.byTooltip('Contents'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prelude'));
    await tester.pumpAndSettle();
    expect(controller!.calls.last, 'toc:Prelude');
    expect(find.text('That section could not be opened.'), findsOneWidget);
  });

  testWidgets('hides contents when the publication has none', (tester) async {
    await pump(tester, ReaderOpen(book: sampleBook(), toc: const []));
    expect(find.byTooltip('Contents'), findsNothing);
  });

  testWidgets('PDF shows the page number', (tester) async {
    await pump(
      tester,
      ReaderOpen(
        book: sampleBook(format: PublicationFormat.pdf),
        toc: const [],
        position: position('p', progression: 0.1, page: 4),
      ),
    );
    expect(find.text('Page 4'), findsOneWidget);
  });

  testWidgets('PDF with a known length shows the page count', (tester) async {
    await pump(
      tester,
      ReaderOpen(
        book: sampleBook(format: PublicationFormat.pdf),
        toc: const [],
        pageCount: 120,
        position: position('p', progression: 0.1, page: 4),
      ),
    );
    expect(find.text('Page 4 of 120'), findsOneWidget);
  });

  group('scrubber', () {
    ReaderOpen open({bool ready = true, bool jump = true}) => ReaderOpen(
      book: sampleBook(),
      toc: const [],
      ready: ready,
      supportsProgressionJump: jump,
      position: position('c1', progression: 0.25),
    );

    testWidgets('is shown when the book can jump', (tester) async {
      await pump(tester, open());
      expect(find.byType(ReaderScrubber), findsOneWidget);
    });

    testWidgets('is hidden when the book cannot jump', (tester) async {
      await pump(tester, open(jump: false));
      expect(find.byType(ReaderScrubber), findsNothing);
    });

    testWidgets('is hidden until the engine is ready', (tester) async {
      await pump(tester, open(ready: false));
      expect(find.byType(ReaderScrubber), findsNothing);
    });

    testWidgets('a release jumps, and a failed jump is explained', (
      tester,
    ) async {
      await pump(tester, open());
      final slider = find.byType(Slider);
      final box = tester.getRect(slider);

      await tester.tapAt(Offset(box.left + box.width * 0.4, box.center.dy));
      await tester.pump();
      expect(controller!.calls.last, startsWith('progression:0.'));
      expect(find.text('That position could not be opened.'), findsNothing);

      await tester.drag(slider, Offset(box.width, 0));
      await tester.pump();
      expect(controller!.calls.last, 'progression:1.00');
      expect(find.text('That position could not be opened.'), findsOneWidget);
    });
  });

  testWidgets('the reading brightness applies only while reading', (
    tester,
  ) async {
    await pump(
      tester,
      ReaderOpen(book: sampleBook(), toc: const [], ready: true),
      preferences: const {
        'reader.brightness.followsSystem': false,
        'reader.brightness.level': 0.25,
      },
    );
    expect(screen.applied, [0.25]);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(screen.applied, [0.25, null]);
  });

  group('search', () {
    ReaderSearchResult result(String href, {String? chapter}) =>
        ReaderSearchResult(
          locator: position(href).locator,
          before: 'the start of ',
          match: 'word',
          after: ' and the rest',
          chapterTitle: chapter,
        );

    ReaderOpen open({
      PublicationFormat format = PublicationFormat.epub,
      ReaderSearch search = const ReaderSearchIdle(),
    }) => ReaderOpen(
      book: sampleBook(format: format),
      toc: const [],
      ready: true,
      supportsSearch: format == PublicationFormat.epub,
      search: search,
      position: position('c1', progression: 0.2),
    );

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Search in book'));
      await tester.pumpAndSettle();
    }

    testWidgets('EPUB offers search', (tester) async {
      await pump(tester, open());
      expect(find.byTooltip('Search in book'), findsOneWidget);
    });

    testWidgets('PDF does not offer search', (tester) async {
      await pump(tester, open(format: PublicationFormat.pdf));
      expect(find.byTooltip('Search in book'), findsNothing);
    });

    testWidgets('a submitted query is searched', (tester) async {
      await pump(tester, open());
      await openSheet(tester);
      expect(find.text('Search in book'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'word');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(controller!.calls, contains('search:word'));

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(controller!.calls.last, 'search:');
    });

    testWidgets('results show their context and open on a tap', (tester) async {
      await pump(
        tester,
        open(
          search: ReaderSearchDone('word', [
            result('c2', chapter: 'Chapter 2'),
            result('c5'),
          ]),
        ),
      );
      await openSheet(tester);
      expect(find.text('2 matches'), findsOneWidget);
      // The previous query is back in the field.
      expect(find.widgetWithText(TextField, 'word'), findsOneWidget);
      expect(find.text('Chapter 2'), findsOneWidget);
      expect(
        find.textContaining(
          '…the start of word and the rest…',
          findRichText: true,
        ),
        findsNWidgets(2),
      );

      await tester.tap(find.byType(SearchResultTile).first);
      await tester.pumpAndSettle();
      expect(controller!.calls.last, 'result:c2');
      expect(find.byType(SearchResultTile), findsNothing);
      expect(find.text('That match could not be opened.'), findsNothing);
    });

    testWidgets('a result that cannot be opened is explained', (tester) async {
      await pump(
        tester,
        open(search: ReaderSearchDone('word', [result('missing')])),
      );
      await openSheet(tester);
      expect(find.text('1 match'), findsOneWidget);
      await tester.tap(find.byType(SearchResultTile));
      await tester.pumpAndSettle();
      expect(find.text('That match could not be opened.'), findsOneWidget);
    });

    testWidgets('no matches says so', (tester) async {
      await pump(tester, open(search: const ReaderSearchDone('word', [])));
      await openSheet(tester);
      expect(find.text('No matches'), findsOneWidget);
      expect(find.text('Nothing in this book matches “word”.'), findsOneWidget);
    });

    testWidgets('a running search shows progress', (tester) async {
      await pump(tester, open(search: const ReaderSearchRunning('word')));
      await tester.tap(find.byTooltip('Search in book'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(SearchResultTile), findsNothing);
    });

    testWidgets('a failed search can be retried', (tester) async {
      await pump(tester, open(search: const ReaderSearchFailed('word')));
      await openSheet(tester);
      expect(find.text('Search did not work'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(controller!.calls.last, 'search:word');
    });

    test('long leading context is cut at a word', () {
      expect(leadingContext('short'), 'short');
      // The cut lands at the start of "three", so it is kept.
      expect(
        leadingContext('one two three four five six seven eight nine ten'),
        'three four five six seven eight nine ten',
      );
      // The cut lands inside "three", so the partial word goes.
      expect(
        leadingContext('one two three four five six seven eight nine ten!'),
        'four five six seven eight nine ten!',
      );
      expect(leadingContext('x' * 50), 'x' * 40);
    });
  });

  group('bookmarks', () {
    ReaderOpen openAt(String href) => ReaderOpen(
      book: sampleBook(),
      toc: const [],
      ready: true,
      position: position(href, progression: 0.5),
    );

    Bookmark stored(String id, String href, {String? label}) => Bookmark(
      id: id,
      bookId: 'book-1',
      label: label,
      locator: SerializedLocator.fromEnvelope(position(href).locator),
      createdAt: fixedTime,
      updatedAt: fixedTime,
    );

    testWidgets('adds a bookmark at the current position', (tester) async {
      await pump(tester, openAt('c2'));
      await tester.tap(find.byTooltip('Add bookmark'));
      await tester.pumpAndSettle();

      expect(bookmarks.items.single.bookId, 'book-1');
      expect(
        bookmarks.items.single.locator
            .decode(PublicationFormat.epub)
            ?.locator['href'],
        'c2',
      );
      expect(find.text('Bookmark added.'), findsOneWidget);
      expect(find.byTooltip('Remove bookmark'), findsOneWidget);
    });

    testWidgets('a failed save says so and adds nothing', (tester) async {
      bookmarks.failWrites = const DatabaseError(
        DatabaseErrorKind.failure,
        'test',
      );
      await pump(tester, openAt('c2'));
      await tester.tap(find.byTooltip('Add bookmark'));
      await tester.pumpAndSettle();

      expect(bookmarks.items, isEmpty);
      expect(find.text('The bookmark could not be saved.'), findsOneWidget);
      expect(find.byTooltip('Add bookmark'), findsOneWidget);
    });

    testWidgets('removing the bookmark here offers undo', (tester) async {
      bookmarks.items.add(stored('bm-1', 'c2'));
      await pump(tester, openAt('c2'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Remove bookmark'));
      await tester.pumpAndSettle();
      expect(bookmarks.items, isEmpty);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(bookmarks.items.single.id, 'bm-1');
    });

    testWidgets('cannot bookmark before the reader reports a position', (
      tester,
    ) async {
      await pump(tester, ReaderOpen(book: sampleBook(), toc: const []));
      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.bookmark_add_outlined),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('the list goes to a bookmark', (tester) async {
      bookmarks.items.addAll([
        stored('bm-1', 'c5', label: 'Ball scene'),
        stored('bm-2', 'unresolvable', label: 'Lost'),
      ]);
      await pump(tester, openAt('c1'));

      await tester.tap(find.byTooltip('Bookmarks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ball scene'));
      await tester.pumpAndSettle();
      expect(controller!.calls.last, 'locator:c5');

      await tester.tap(find.byTooltip('Bookmarks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lost'));
      await tester.pumpAndSettle();
      expect(controller!.calls.last, 'locator:unresolvable');
      expect(
        find.textContaining('location could not be found'),
        findsOneWidget,
      );
      expect(bookmarks.items, hasLength(2));
    });

    testWidgets('the list explains when the book has no bookmarks', (
      tester,
    ) async {
      await pump(tester, openAt('c1'));
      await tester.tap(find.byTooltip('Bookmarks'));
      await tester.pumpAndSettle();
      expect(find.text('No bookmarks in this book'), findsOneWidget);
    });
  });

  group('highlights', () {
    ReaderOpen epub({bool supports = true}) => ReaderOpen(
      book: sampleBook(),
      toc: const [TocEntry(index: 0, title: 'One', depth: 0)],
      ready: true,
      position: position('c1', progression: 0.1),
      supportsHighlights: supports,
    );

    testWidgets('EPUB offers a highlights list', (tester) async {
      await pump(tester, epub());
      expect(find.byTooltip('Highlights'), findsOneWidget);
    });

    testWidgets('no highlights button where they are unsupported', (
      tester,
    ) async {
      await pump(tester, epub(supports: false));
      expect(find.byTooltip('Highlights'), findsNothing);
    });

    testWidgets('all reader buttons fit a phone-width top bar', (tester) async {
      tester.view.physicalSize = const Size(1080, 2392);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await pump(tester, epub());
      expect(tester.takeException(), isNull);
      for (final tooltip in [
        'Add bookmark',
        'Bookmarks',
        'Highlights',
        'Contents',
      ]) {
        expect(find.byTooltip(tooltip), findsOneWidget);
      }
    });

    testWidgets('an edit notice opens the highlight editor', (tester) async {
      highlights.items.add(sampleHighlight('hl-1', text: 'Tapped words'));
      await pump(tester, epub());
      controller!.noticeController.add(const EditHighlightNotice('hl-1'));
      await tester.pumpAndSettle();
      expect(find.text('Tapped words'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
    });

    testWidgets('a failed save notice is shown', (tester) async {
      await pump(tester, epub());
      controller!.noticeController.add(const HighlightSaveFailedNotice());
      await tester.pumpAndSettle();
      expect(find.text('The highlight could not be saved.'), findsOneWidget);
    });

    testWidgets('the list goes to a highlight', (tester) async {
      highlights.items.add(
        sampleHighlight('hl-1', text: 'Go here', href: 'c8'),
      );
      await pump(tester, epub());
      await tester.tap(find.byTooltip('Highlights'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Go here'));
      await tester.pumpAndSettle();
      expect(controller!.calls.last, 'locator:c8');
    });
  });

  testWidgets('undo works from inside the bookmarks list', (tester) async {
    bookmarks.items.add(
      Bookmark(
        id: 'bm-1',
        bookId: 'book-1',
        label: 'Keep',
        locator: SerializedLocator.fromEnvelope(position('c4').locator),
        createdAt: fixedTime,
        updatedAt: fixedTime,
      ),
    );
    await pump(
      tester,
      ReaderOpen(
        book: sampleBook(),
        toc: const [],
        ready: true,
        position: position('c1'),
      ),
    );
    await tester.tap(find.byTooltip('Bookmarks'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More actions for this bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(bookmarks.items, isEmpty);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(bookmarks.items.single.label, 'Keep');
    expect(find.text('Keep'), findsOneWidget); // Still in the open list.
  });

  group('small phone, large text', () {
    testWidgets('an open book fits', (tester) async {
      useSmallPhoneWithLargeText(tester);
      await pump(
        tester,
        ReaderOpen(
          book: sampleBook(title: longTitle),
          toc: const [TocEntry(index: 0, title: longTitle, depth: 0)],
          ready: true,
          supportsProgressionJump: true,
          supportsSearch: true,
          position: position('c1', progression: 0.5),
        ),
      );
      expect(find.byType(ReaderScrubber), findsOneWidget);
      expect(find.byTooltip('Search in book'), findsOneWidget);
      await tester.tap(find.byTooltip('Contents'));
      await tester.pumpAndSettle();
    });

    testWidgets('search results fit', (tester) async {
      useSmallPhoneWithLargeText(tester);
      await pump(
        tester,
        ReaderOpen(
          book: sampleBook(title: longTitle),
          toc: const [],
          ready: true,
          supportsSearch: true,
          position: position('c1', progression: 0.5),
          search: ReaderSearchDone('word', [
            for (var i = 0; i < 20; i++)
              ReaderSearchResult(
                locator: position('c$i').locator,
                before: 'a long stretch of text before the match ' * 3,
                match: 'word',
                after: ' and a long stretch of text after it' * 3,
                chapterTitle: longTitle,
              ),
          ]),
        ),
      );
      await tester.tap(find.byTooltip('Search in book'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultTile), findsWidgets);
    });

    testWidgets('search states fit', (tester) async {
      useSmallPhoneWithLargeText(tester);
      await pump(
        tester,
        ReaderOpen(
          book: sampleBook(),
          toc: const [],
          ready: true,
          supportsSearch: true,
          search: const ReaderSearchFailed('word'),
          position: position('c1', progression: 0.5),
        ),
      );
      await tester.tap(find.byTooltip('Search in book'));
      await tester.pumpAndSettle();
      expect(find.text('Search did not work'), findsOneWidget);
    });

    testWidgets('problems fit', (tester) async {
      useSmallPhoneWithLargeText(tester);
      for (final problem in ReaderProblem.values) {
        await pump(tester, ReaderUnavailable(problem));
      }
    });
  });

  testWidgets('passes a device theme change to the open book', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pump(
      tester,
      ReaderOpen(book: sampleBook(), toc: const [], ready: true),
    );
    await tester.pump();
    expect(controller!.brightnesses, [Brightness.light]);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(controller!.brightnesses.last, Brightness.dark);
    // The reader's own bars change with the app.
    expect(
      Theme.of(tester.element(find.byTooltip('Back'))).brightness,
      Brightness.dark,
    );

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(controller!.brightnesses.last, Brightness.light);
  });

  group('opening', () {
    testWidgets('shows the cover under the app bar while the book is found', (
      tester,
    ) async {
      await pump(tester, const ReaderOpening());
      await tester.pump();

      expect(find.byType(OpeningCover), findsOneWidget);
      expect(find.bySemanticsLabel('Opening Sample Book'), findsOneWidget);
      // The app bar (with Back once the reader is pushed) lies over the
      // cover, so the cover does not move when the book opens.
      expect(find.byType(AppBar), findsOneWidget);
      expect(
        tester.getCenter(find.byType(OpeningCover)).dy,
        moreOrLessEquals(
          tester.getCenter(find.byType(Scaffold)).dy,
          epsilon: 1,
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('keeps the cover over the page until it is ready', (
      tester,
    ) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const []),
        showControls: false,
      );
      await tester.pump();
      expect(find.byType(OpeningCover), findsOneWidget);
    });

    testWidgets('a ready book shows no cover', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        showControls: false,
      );
      expect(find.byType(OpeningCover), findsNothing);
    });
  });

  group('tablet and landscape', () {
    ReaderOpen book() => ReaderOpen(
      book: sampleBook(title: longTitle),
      toc: const [TocEntry(index: 0, title: longTitle, depth: 0)],
      ready: true,
      supportsProgressionJump: true,
      supportsSearch: true,
      position: position('c1', progression: 0.5),
    );

    testWidgets('an open book fits a tablet', (tester) async {
      useTablet(tester);
      await pump(tester, book());
      expect(find.byType(ReaderScrubber), findsOneWidget);
      await tester.tap(find.byTooltip('Contents'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('in landscape the controls fit and clear the cutout', (
      tester,
    ) async {
      useLandscapePhone(tester);
      await pump(tester, book());
      expect(tester.takeException(), isNull);
      for (final control in [
        find.byTooltip('Back'),
        find.byType(ReaderScrubber),
      ]) {
        expect(
          tester.getTopLeft(control).dx,
          greaterThanOrEqualTo(landscapeCutout),
          reason: '$control',
        );
      }
      await tester.tap(find.byTooltip('Contents'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('in landscape the problems fit', (tester) async {
      useLandscapePhone(tester);
      for (final problem in ReaderProblem.values) {
        await pump(tester, ReaderUnavailable(problem));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('page turning', () {
    bool enabled(WidgetTester tester) =>
        tester.widget<PageTurnGestures>(find.byType(PageTurnGestures)).enabled;

    ReaderOpen pdf() => ReaderOpen(
      book: sampleBook(format: PublicationFormat.pdf),
      toc: const [],
      ready: true,
    );

    testWidgets('is on for paginated PDFs', (tester) async {
      await pump(tester, pdf(), showControls: false);
      expect(enabled(tester), isTrue);
    });

    testWidgets('is on for paginated EPUBs', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const []),
        showControls: false,
      );
      expect(enabled(tester), isTrue);
    });

    testWidgets('is off for scrolling PDFs', (tester) async {
      await pump(
        tester,
        pdf(),
        preferences: {'reader.pdf.layout': PageLayout.scroll.name},
      );
      expect(enabled(tester), isFalse);
    });

    testWidgets('is off for scrolling EPUBs', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const []),
        preferences: {'reader.epub.layout': PageLayout.scroll.name},
      );
      expect(enabled(tester), isFalse);
    });

    testWidgets('a swipe turns the page under a picture of it', (tester) async {
      // The engine's own page, where the app cannot draw pages.
      await pump(
        tester,
        pdf(),
        showControls: false,
        setUpCovers: (covers) => covers.pdfPages = false,
      );
      await tester.drag(
        find.byKey(const Key('engine-view')),
        const Offset(-200, 0),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(controller!.calls, ['forward']);
      expect(find.byKey(const ValueKey('page-turn-picture')), findsOneWidget);

      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('page-turn-picture')), findsNothing);
    });

    testWidgets('an EPUB edge tap turns back', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        showControls: false,
      );
      final view = tester.getRect(find.byKey(const Key('engine-view')));
      await tester.tapAt(view.centerLeft + const Offset(20, 0));
      await settleTurn(tester);
      expect(controller!.calls, ['backward']);
      expect(reader.controls!.value, isFalse);
    });

    testWidgets('EPUB text selection is followed', (tester) async {
      await pump(tester, ReaderOpen(book: sampleBook(), toc: const []));
      final gestures = tester.widget<PageTurnGestures>(
        find.byType(PageTurnGestures),
      );
      expect(reader.selecting, isNotNull);
      expect(gestures.selecting, same(reader.selecting));
      expect(gestures.claimWindow, isNotNull);
    });

    testWidgets('PDF has no text selection to wait for', (tester) async {
      await pump(tester, pdf());
      final pdfGestures = tester.widget<PageTurnGestures>(
        find.byType(PageTurnGestures),
      );
      expect(pdfGestures.selecting, isNull);
      expect(pdfGestures.claimWindow, isNull);
    });

    testWidgets('scrolling layouts turn without the animation', (tester) async {
      await pump(
        tester,
        pdf(),
        preferences: {'reader.pdf.layout': PageLayout.scroll.name},
      );
      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      expect(controller!.calls, ['forward']);
      expect(find.byType(PageTurnTransition), findsOneWidget);
      expect(find.byKey(const ValueKey('page-turn-picture')), findsNothing);
    });
  });

  group('footer', () {
    ReaderOpen at({
      PublicationFormat format = PublicationFormat.epub,
      double? progression = 0.34,
      int? page,
      int? location,
      int? pageCount,
      int? locationCount,
    }) => ReaderOpen(
      book: sampleBook(format: format),
      toc: const [],
      ready: true,
      pageCount: pageCount,
      locationCount: locationCount,
      position: ReaderPosition(
        locator: LocatorEnvelope(format: format, locator: const {'href': 'a'}),
        progression: progression,
        pageNumber: page,
        location: location,
      ),
    );

    test('shows the percentage with the page or location', () {
      expect(
        readerFooterLabel(
          at(
            format: PublicationFormat.pdf,
            page: 12,
            pageCount: 240,
            progression: 0.05,
          ),
        ),
        '5% · Page 12 of 240',
      );
      expect(
        readerFooterLabel(at(location: 312, locationCount: 1480)),
        '34% · Loc 312 of 1,480',
      );
      expect(
        readerFooterLabel(at(location: 1234567, locationCount: 2345678)),
        '34% · Loc 1,234,567 of 2,345,678',
      );
    });

    test('the percentage alone until the rest is known', () {
      expect(readerFooterLabel(at(location: 3)), '34%');
      expect(readerFooterLabel(at(locationCount: 40)), '34%');
      // A location past the end: the map and the engine disagree.
      expect(readerFooterLabel(at(location: 41, locationCount: 40)), '34%');
      expect(
        readerFooterLabel(at(progression: null, location: 3, locationCount: 9)),
        'Loc 3 of 9',
      );
      expect(
        readerFooterLabel(
          ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        ),
        '',
      );
    });

    testWidgets('dim under the page while reading; hidden with controls', (
      tester,
    ) async {
      await pump(
        tester,
        at(location: 312, locationCount: 1480),
        showControls: false,
      );
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(ReaderFooter),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      expect(find.text('34% · Loc 312 of 1,480'), findsOneWidget);
      expect(opacity(), 1);
      // Under the page, not over it.
      expect(
        tester.getRect(find.byType(ReaderFooter)).top,
        greaterThanOrEqualTo(
          tester.getRect(find.byType(PageTurnGestures)).bottom,
        ),
      );

      reader.controls!.value = true;
      await tester.pump();
      expect(opacity(), 0);
    });
  });

  group('status bar', () {
    testWidgets('hidden while reading, back with the controls', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        showControls: false,
      );
      expect(bars.shown, [false]);

      reader.controls!.value = true;
      await tester.pump();
      reader.controls!.value = false;
      await tester.pump();
      expect(bars.shown, [false, true, false]);
    });

    testWidgets('comes back on leaving the book', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        showControls: false,
      );
      await tester.pumpWidget(const SizedBox());
      expect(bars.shown.last, isTrue);
    });

    testWidgets('the page does not move when it comes and goes', (
      tester,
    ) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        showControls: false,
      );
      final page = find.byType(PageTurnGestures);
      final before = tester.getRect(page);
      // Showing the status bar adds a top inset; the page ignores it.
      tester.view.padding = const FakeViewPadding(top: 72);
      addTearDown(tester.view.resetPadding);
      await tester.pump();
      expect(tester.getRect(page), before);
    });

    test('only a cutout at the top is kept clear', () {
      MediaQueryData withCutout(Rect bounds) => MediaQueryData(
        size: const Size(400, 800),
        displayFeatures: [
          ui.DisplayFeature(
            bounds: bounds,
            type: ui.DisplayFeatureType.cutout,
            state: ui.DisplayFeatureState.unknown,
          ),
        ],
      );
      expect(topCutout(const MediaQueryData(size: Size(400, 800))), 0);
      expect(topCutout(withCutout(const Rect.fromLTRB(180, 0, 220, 40))), 40);
      // In landscape the cutout is at a side, which SafeArea handles.
      expect(topCutout(withCutout(const Rect.fromLTRB(0, 300, 40, 500))), 0);
    });
  });

  group('page overview', () {
    bool overview(WidgetTester tester) => tester
        .widget<PageTurnTransition>(find.byType(PageTurnTransition))
        .overview;

    ReaderOpen pdfAt(int page) => ReaderOpen(
      book: sampleBook(format: PublicationFormat.pdf),
      toc: const [],
      ready: true,
      pageCount: 20,
      supportsProgressionJump: true,
      position: position('p', page: page),
    );

    testWidgets('comes with the controls, and stops page gestures', (
      tester,
    ) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        showControls: false,
      );
      expect(overview(tester), isFalse);

      reader.controls!.value = true;
      await tester.pumpAndSettle();
      expect(overview(tester), isTrue);
      expect(
        tester.widget<PageTurnGestures>(find.byType(PageTurnGestures)).enabled,
        isFalse,
      );
    });

    testWidgets('is not used for scrolling layouts', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
        preferences: {'reader.epub.layout': PageLayout.scroll.name},
      );
      expect(overview(tester), isFalse);
    });

    testWidgets('a tap on the page card goes back to reading', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
      );
      await tester.tapAt(
        tester.getCenter(find.byKey(const Key('engine-view'))),
      );
      await tester.pumpAndSettle();
      expect(reader.controls!.value, isFalse);
      expect(overview(tester), isFalse);
    });

    testWidgets('a tap beside the card turns the page', (tester) async {
      await pump(
        tester,
        ReaderOpen(book: sampleBook(), toc: const [], ready: true),
      );
      final card = tester.getRect(find.byKey(const Key('engine-view')));
      await tester.tapAt(Offset(card.right + 8, card.center.dy));
      await settleTurn(tester);
      expect(controller!.calls, ['forward']);
      // Still in the overview.
      expect(reader.controls!.value, isTrue);
    });

    testWidgets('PDF cards ask for the pages beside the current one', (
      tester,
    ) async {
      await pump(
        tester,
        pdfAt(5),
        preferences: {'reader.pdf.cropMargins': false},
      );
      await tester.pump();
      expect(covers.opened, ['book-1']);
      // Pages 3 to 7, 0-based 2 to 6: the current one is shown drawn.
      expect(covers.pagesAsked.toSet(), {2, 3, 4, 5, 6});
    });

    testWidgets('scrolling PDF pages are not drawn until the overview opens', (
      tester,
    ) async {
      await pump(
        tester,
        pdfAt(5),
        showControls: false,
        preferences: {'reader.pdf.layout': PageLayout.scroll.name},
      );
      expect(covers.opened, isEmpty);
    });

    testWidgets('while reading a PDF, the pages either side are drawn ahead', (
      tester,
    ) async {
      await pump(
        tester,
        pdfAt(5),
        showControls: false,
        preferences: {'reader.pdf.cropMargins': false},
      );
      controller!.report(pdfAt(6));
      await tester.pump();
      await tester.pump();
      expect(covers.opened, ['book-1']);
      expect(covers.crops, [false]);
      // Page 5 is shown drawn as it opens; then pages 6, 7 and 8 (0-based
      // 4, 5, 6, 7), as sharp as the screen.
      expect(covers.pagesAsked, [4, 5, 6, 7]);
      expect(covers.widths.single, greaterThanOrEqualTo(900));

      // The next turn asks only for the one not drawn yet: page 9.
      controller!.report(pdfAt(7));
      await tester.pump();
      await tester.pump();
      expect(covers.pagesAsked, [4, 5, 6, 7, 8]);
    });

    group('with margins cropped', () {
      late Directory folder;
      late File drawn;

      setUp(() async {
        folder = await Directory.systemTemp.createTemp('cropped-page');
        drawn = File('${folder.path}/page.png')..writeAsBytesSync(_onePixelPng);
      });
      tearDown(() => folder.delete(recursive: true));

      /// Lets the drawn page be decoded and shown.
      Future<void> showDrawn(WidgetTester tester) async {
        // Reading and decoding the file take real time, which only passes
        // in runAsync; the reader then finds it decoded.
        await tester.runAsync(
          () => precacheImage(
            FileImage(drawn),
            tester.element(find.byType(ReaderScreen)),
          ),
        );
        await tester.pump();
        await tester.pump();
      }

      Finder engine() =>
          find.byKey(const Key('engine-view'), skipOffstage: false);
      Finder cropped() => find.byType(ZoomablePdfPage);
      Finder waiting() =>
          find.byKey(const ValueKey('reader-cropped-page-waiting'));
      bool engineHidden(WidgetTester tester) => tester
          .widget<Offstage>(
            find
                .ancestor(
                  of: engine(),
                  matching: find.byType(Offstage, skipOffstage: false),
                )
                .first,
          )
          .offstage;

      testWidgets('the pages are drawn cropped from the start', (tester) async {
        await pump(tester, pdfAt(5), showControls: false);
        await tester.pump();
        expect(covers.crops, [true]);
        // Until it is drawn, the loading indicator stays: the engine's
        // uncropped page never shows.
        expect(covers.pagesAsked, contains(4));
        expect(engineHidden(tester), isTrue);
        expect(waiting(), findsOneWidget);
        expect(cropped(), findsNothing);
      });

      testWidgets('a page that cannot be drawn shows the engine\'s own', (
        tester,
      ) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.pagesFail = true;
        controller!.report(pdfAt(6));
        await tester.pump();
        await tester.pump();
        expect(waiting(), findsNothing);
        expect(engineHidden(tester), isFalse);
      });

      testWidgets('when pages cannot be drawn at all, the engine shows', (
        tester,
      ) async {
        await pump(
          tester,
          pdfAt(5),
          showControls: false,
          setUpCovers: (covers) => covers.openFails = true,
        );
        await tester.pump();
        await tester.pump();
        expect(waiting(), findsNothing);
        expect(engineHidden(tester), isFalse);
      });

      testWidgets('the drawn page covers the engine, which is kept', (
        tester,
      ) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        expect(cropped(), findsOneWidget);
        expect(engine(), findsOneWidget);
        expect(engineHidden(tester), isTrue);
      });

      testWidgets('page text is selectable only where it can be read', (
        tester,
      ) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        // Before Android 15: no selection at all.
        expect(find.byType(PdfTextSelectionLayer), findsNothing);
      });

      testWidgets('a long press selects text; its menu reaches the reader', (
        tester,
      ) async {
        await pump(
          tester,
          pdfAt(5),
          showControls: false,
          setUpCovers: (covers) => covers
            ..text = true
            ..selection = const PdfTextSelection(
              text: 'word',
              boxes: [PdfPageRegion(0.4, 0.4, 0.6, 0.45)],
            )
            ..sentence = 'A word here.',
        );
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        expect(find.byType(PdfTextSelectionLayer), findsOneWidget);

        await tester.longPressAt(tester.getCenter(cropped()));
        await tester.pumpAndSettle();
        // Page 6 is index 5.
        expect(covers.selections.single.$1, 5);
        await tester.tap(find.text('Look up'));
        await tester.pumpAndSettle();
        expect(controller!.calls, ['pdf-text:5:lookUp:word:A word here.']);

        await tester.longPressAt(tester.getCenter(cropped()));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save quote'));
        await tester.pumpAndSettle();
        expect(controller!.calls.last, 'pdf-text:5:quote:word:null');
      });

      testWidgets('a tap in the middle shows and hides the controls', (
        tester,
      ) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        expect(cropped(), findsOneWidget);
        await tester.tap(cropped());
        await tester.pump();
        expect(reader.controls!.value, isTrue);
      });

      testWidgets('a tap at the side turns the page instead', (tester) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        final page = tester.getRect(cropped());
        await tester.tapAt(Offset(page.right - 10, page.center.dy));
        await settleTurn(tester);
        expect(controller!.calls, ['forward']);
        expect(reader.controls!.value, isFalse);
      });

      testWidgets('a quick swipe turns the page, not the zoom', (tester) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        // Two big steps, as a fast swipe arrives.
        final centre = tester.getCenter(cropped());
        final swipe = await tester.startGesture(centre, pointer: 31);
        await swipe.moveBy(const Offset(-150, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await swipe.moveBy(const Offset(-150, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await swipe.up();
        await settleTurn(tester);
        expect(controller!.calls, ['forward']);
      });

      testWidgets('zoomed in, the page does not turn; the next one is not '
          'zoomed', (tester) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        bool turnsEnabled() => tester
            .widget<PageTurnGestures>(find.byType(PageTurnGestures))
            .enabled;
        expect(turnsEnabled(), isTrue);

        final centre = tester.getCenter(cropped());
        final left = await tester.startGesture(
          centre - const Offset(20, 0),
          pointer: 21,
        );
        final right = await tester.startGesture(
          centre + const Offset(20, 0),
          pointer: 22,
        );
        for (var step = 1; step <= 4; step++) {
          await left.moveTo(centre - Offset(20.0 + 15 * step, 0));
          await right.moveTo(centre + Offset(20.0 + 15 * step, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await left.up();
        await right.up();
        await tester.pumpAndSettle();
        expect(turnsEnabled(), isFalse);

        final page = tester.getRect(cropped());
        await tester.tapAt(Offset(page.right - 10, page.center.dy));
        await tester.pumpAndSettle();
        expect(controller!.calls, isEmpty);
        // Like a tap anywhere else on the page, it shows the controls.
        expect(reader.controls!.value, isTrue);
        reader.controls!.value = false;
        await tester.pumpAndSettle();

        // Turned another way (the bottom bar): the new page starts whole.
        controller!.report(pdfAt(7));
        await tester.pump();
        expect(turnsEnabled(), isTrue);
      });

      testWidgets('switching cropping off draws the pages again', (
        tester,
      ) async {
        await pump(tester, pdfAt(5), showControls: false);
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        expect(cropped(), findsOneWidget);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(ReaderScreen)),
        );
        final notifier = container.read(readerPreferencesProvider.notifier);
        await notifier.save(
          container
              .read(readerPreferencesProvider)
              .copyWith(pdfCropMargins: false),
        );
        await tester.pump();
        await tester.pump();
        expect(covers.closed, 1);
        // Drawn again, whole, and still shown over the engine's view.
        expect(covers.crops, [true, false]);
        await showDrawn(tester);
        expect(cropped(), findsOneWidget);
        expect(engineHidden(tester), isTrue);
      });

      testWidgets('scrolling PDFs are not cropped', (tester) async {
        await pump(
          tester,
          pdfAt(5),
          showControls: false,
          preferences: {'reader.pdf.layout': PageLayout.scroll.name},
        );
        covers.drawn = drawn;
        controller!.report(pdfAt(6));
        await showDrawn(tester);
        expect(covers.opened, isEmpty);
        expect(cropped(), findsNothing);
      });
    });

    testWidgets('scrolling PDFs are not drawn ahead', (tester) async {
      await pump(
        tester,
        pdfAt(5),
        showControls: false,
        preferences: {'reader.pdf.layout': PageLayout.scroll.name},
      );
      controller!.report(pdfAt(6));
      await tester.pump();
      await tester.pump();
      expect(covers.opened, isEmpty);
    });

    testWidgets('the scrubber offers the way back after a jump', (
      tester,
    ) async {
      await pump(tester, pdfAt(5));
      expect(find.byKey(const ValueKey('scrubber-origin')), findsNothing);
      // The engine reports a new page after a jump.
      controller!.state = pdfAt(12);
      await tester.pump();
      expect(find.byTooltip('Back to page 5 of 20'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to page 5 of 20'));
      await tester.pump();
      expect(controller!.calls, ['locator:p']);
    });
  });
}

/// A white PNG of one pixel.
final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC',
);

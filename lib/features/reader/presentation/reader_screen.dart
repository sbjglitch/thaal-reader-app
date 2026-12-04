import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/reading_page_colors.dart';
import '../../../core/errors/app_errors.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/sheet_messenger.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/locator_envelope.dart';
import '../../../domain/entities/pdf_page_region.dart';
import '../../../domain/entities/pdf_page_text.dart';
import '../../../domain/entities/reader_preferences.dart';
import '../../../services/library/book_cover_service.dart';
import '../../../services/library/pdf_reading_pages.dart';
import '../../../services/platform/system_bars.dart';
import '../../../services/reader/publication_reader.dart';
import '../../bookmarks/application/bookmarks.dart';
import '../../bookmarks/presentation/bookmark_widgets.dart';
import '../../dictionary/presentation/look_up_sheet.dart';
import '../../highlights/application/highlights.dart';
import '../../highlights/presentation/highlight_widgets.dart';
import '../application/reader_controller.dart';
import '../application/reader_preferences_controller.dart';
import 'opening_cover.dart';
import 'page_color_filter.dart';
import 'page_turn_gestures.dart';
import 'page_turn_transition.dart';
import 'pdf_page_filter.dart';
import 'pdf_text_selection_layer.dart';
import 'reader_scrubber.dart';
import 'reader_search_sheet.dart';
import 'reader_settings_sheet.dart';
import 'toc_sheet.dart';
import 'visited_pages.dart';
import 'zoomable_pdf_page.dart';

/// Full-screen reader (UI/UX §7.3–7.4, READER_ENGINE_SPECIFICATION.md §13).
/// The engine view fills the screen; a tap in the middle of the page shows
/// or hides the top and bottom controls. The book opens with the controls
/// hidden, so they do not cover the first lines of the page. For EPUB the
/// controls take the reading theme's colours.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.request});

  final ReaderRequest request;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final _controlsVisible = ValueNotifier<bool>(false);
  final _selecting = ValueNotifier<bool>(false);
  final _turner = GlobalKey<PageTurnTransitionState>();

  /// Kept across rebuilds: it remembers a drag's direction.
  late final _turnDrag = PageTurnDrag(() => _turner.currentState);

  /// Where the page overview opened, for the scrubber's way back.
  LocatorEnvelope? _origin;
  double? _originValue;

  /// Where the scrubber is being dragged in the overview.
  final _scrubbing = ValueNotifier<double?>(null);

  /// The bars' heights, to fit the overview's card between them.
  double _topBarHeight = 0;
  double _bottomBarHeight = 0;

  /// Pictures of EPUB pages seen in this session, for the overview.
  VisitedPages? _visited;

  /// PDF pages drawn by the app, for turns and the overview, and cropped
  /// to their print when margins are cropped. Opened when first needed, and
  /// again when cropping is switched on or off.
  Future<PdfReadingPages?>? _pdfPages;
  bool _pdfCropped = false;

  /// The cropped page (0-based) zoomed in, if any.
  int? _zoomedPage;

  /// Counts the times [_pdfPages] was opened, so a page drawn by an older
  /// one is not kept.
  int _pdfOpened = 0;

  /// PDF pages drawn so far (0-based), and those asked for.
  final _pdfFiles = <int, File>{};
  final _pdfAsked = <int>{};

  /// PDF pages that could not be drawn, and whether none can be (the PDF
  /// could not be opened for drawing): the engine's own page shows then.
  final _pdfFailed = <int>{};
  bool _pdfUnavailable = false;

  /// The part of the PDF page each drawn page shows, and whether their text
  /// can be selected (Android 15 and later).
  final _pdfRegions = <int, PdfPageRegion>{};
  bool _pdfText = false;

  /// Where the page being turned away from was.
  LocatorEnvelope? _turnFrom;
  Widget? _view;
  ReaderController? _noticeSource;
  StreamSubscription<ReaderNotice>? _notices;

  /// Held so the window brightness can be released in [dispose], when
  /// `ref` can no longer be used.
  late final ReaderBrightnessController _brightness;

  /// Held for [dispose] too: the status bar comes back on leaving.
  late final SystemBars _systemBars;

  @override
  void initState() {
    super.initState();
    // The chosen reading brightness applies only while the reader is open.
    _brightness = ref.read(readerBrightnessProvider.notifier);
    unawaited(_brightness.activate());
    _controlsVisible
      ..addListener(_markOrigin)
      ..addListener(_showStatusBar);
    // The status bar is hidden while reading and comes back with the
    // controls (UI/UX §7.3).
    _systemBars = ref.read(systemBarsProvider);
    _showStatusBar();
  }

  void _showStatusBar() =>
      unawaited(_systemBars.showStatusBar(_controlsVisible.value));

  /// Opening the overview remembers the place, so the scrubber can offer
  /// the way back.
  void _markOrigin() {
    final state = ref.read(readerControllerProvider(widget.request));
    if (_controlsVisible.value && state is ReaderOpen) {
      _origin = state.position?.locator;
      _originValue = ReaderScrubber.currentValue(state);
    } else {
      _origin = null;
      _originValue = null;
      _scrubbing.value = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The "system" reading theme follows the app's light/dark appearance,
    // which follows the device unless the app theme is set.
    final brightness = Theme.of(context).brightness;
    final controller = ref.read(
      readerControllerProvider(widget.request).notifier,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.setAppBrightness(brightness);
    });
  }

  /// Follows the controller's notices; a retry creates a new controller.
  void _listenToNotices(ReaderController controller) {
    if (identical(controller, _noticeSource)) return;
    _noticeSource = controller;
    unawaited(_notices?.cancel());
    _notices = controller.notices.listen(_onNotice);
  }

  void _onNotice(ReaderNotice notice) {
    if (!mounted) return;
    final current = ref.read(readerControllerProvider(widget.request));
    if (current is! ReaderOpen) return;
    switch (notice) {
      case EditHighlightNotice(:final highlightId):
        unawaited(
          showHighlightEditor(
            context,
            bookId: current.book.id,
            highlightId: highlightId,
          ),
        );
      case HighlightSaveFailedNotice():
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The highlight could not be saved.')),
        );
      case LookUpNotice(:final text, :final source):
        unawaited(showLookUp(context, text, source: source));
      case QuoteSavedNotice():
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Quote saved.')));
      case QuoteSaveFailedNotice():
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The quote could not be saved.')),
        );
    }
  }

  @override
  void dispose() {
    unawaited(_brightness.release());
    unawaited(_systemBars.showStatusBar(true));
    unawaited(_notices?.cancel());
    _controlsVisible
      ..removeListener(_markOrigin)
      ..removeListener(_showStatusBar)
      ..dispose();
    _selecting.dispose();
    _scrubbing.dispose();
    _visited?.dispose();
    final pdfPages = _pdfPages;
    if (pdfPages != null) {
      unawaited(pdfPages.then((pages) => pages?.close()));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = readerControllerProvider(widget.request);
    final state = ref.watch(provider);
    _listenToNotices(ref.read(provider.notifier));
    ref.listen(provider, (previous, next) {
      if (next is ReaderOpen && next.restoreFailed && previous is! ReaderOpen) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your place could not be restored, so the book opened at the '
              'beginning.',
            ),
          ),
        );
      }
      // PDF: draw the pages on either side ahead, so a turn can show the
      // right page at once.
      if (next is ReaderOpen &&
          next.position?.pageNumber != null &&
          (previous is! ReaderOpen ||
              previous.position?.pageNumber != next.position?.pageNumber)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _predrawAround(next);
        });
      }
    });

    final page = _pageColors(state);
    final scaffold = Scaffold(
      // Fills the status bar and gesture areas around the page.
      backgroundColor: page?.background,
      body: switch (state) {
        // The cover stays where it will be once the book opens: the back
        // button lies over it, not above it.
        ReaderOpening() => Stack(
          children: [
            Positioned.fill(child: OpeningCover(bookId: widget.request.bookId)),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AppBar(backgroundColor: Colors.transparent),
            ),
          ],
        ),
        ReaderUnavailable(:final problem) => _PlainFrame(
          child: _ProblemView(
            problem: problem,
            onRetry: () => ref.invalidate(provider),
          ),
        ),
        ReaderOpen() => _buildOpen(state, page),
      },
    );
    if (page == null) return scaffold;
    final dark =
        ThemeData.estimateBrightnessForColor(page.background) ==
        Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: scaffold,
    );
  }

  /// The page colours around the book: the EPUB reading theme, or black
  /// for a PDF in the dark PDF theme. Null for a light PDF, whose pages
  /// keep their own colours, and before the book opens.
  ReaderAppearance? _pageColors(ReaderState state) {
    if (state is! ReaderOpen) return null;
    final preferences = ref.watch(readerPreferencesProvider);
    if (state.book.format == PublicationFormat.pdf) {
      return preferences.pdfTheme == PdfTheme.dark
          ? ReaderAppearance(
              preferences: preferences,
              background: ReadingPageColors.pdfDarkBackground,
              foreground: AppColorTokens.dark.textPrimary,
            )
          : null;
    }
    return resolveAppearance(preferences, Theme.of(context).brightness);
  }

  Widget _buildOpen(ReaderOpen state, ReaderAppearance? page) {
    // The engine view is created once per session; rebuilding it would
    // reload the publication.
    final view = _view ??= ref
        .read(publicationReaderProvider)
        .buildView(
          initialLocator: state.initialLocator,
          controlsVisible: _controlsVisible,
          selecting: _selecting,
          // The opening cover lies over the page until it is ready.
          loading: const SizedBox.shrink(),
        );
    final controller = ref.read(
      readerControllerProvider(widget.request).notifier,
    );
    final bookmarks =
        ref.watch(bookBookmarksProvider(state.book.id)).value ?? const [];
    final here = _bookmarkAt(state.position, bookmarks);

    final preferences = ref.watch(readerPreferencesProvider);
    final isEpub = state.book.format == PublicationFormat.epub;
    final paginated =
        (isEpub ? preferences.epubLayout : preferences.pdfLayout) ==
        PageLayout.paginated;

    // Paginated pages turn with the app's own animation; scrolled layouts
    // move with the engine.
    void turn(bool forward) {
      final turner = _turner.currentState;
      if (paginated && turner != null) {
        turner.turn(forward);
      } else {
        unawaited(forward ? controller.goForward() : controller.goBackward());
      }
    }

    final chromeTheme = page == null
        ? Theme.of(context)
        : AppTheme.readingChrome(page: page.background, text: page.foreground);

    final drawnPage = _showsDrawnPdfPage(state);
    // A page shown as the app's drawing is needed from the start; in the
    // scrolling layout, drawn pages are only for turns and the overview.
    if (drawnPage) {
      _openPdfPages(state);
    } else if (_pdfCropped) {
      _closePdfPages();
    }
    final filter = isEpub
        ? PdfPageFilter.none
        : PdfPageFilter.forPage(preferences.pdfTheme, state.book.pdfDarkStyle);
    final media = MediaQuery.of(context);
    final pageTop = topCutout(media);
    final colors = _overviewColors(page, isEpub, preferences);

    return ValueListenableBuilder<bool>(
      valueListenable: _controlsVisible,
      builder: (context, visible, _) {
        // In paginated layouts, the controls come with the page overview.
        final overview = paginated && visible && state.ready;
        if (overview && !isEpub) _openPdfPages(state);
        return Stack(
          children: [
            Positioned.fill(
              // The page keeps its size whether or not the status bar is
              // showing (it comes and goes with the controls), so the
              // engine never re-lays out the book for it; only a camera
              // cutout at the top is kept clear.
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.only(top: pageTop),
                  child: Column(
                    children: [
                      Expanded(
                        child: _buildPage(
                          state: state,
                          controller: controller,
                          view: view,
                          isEpub: isEpub,
                          paginated: paginated,
                          overview: overview,
                          filter: filter,
                          colors: colors,
                          drawnPage: drawnPage,
                          verticalMargins: isEpub
                              ? preferences.verticalMargins
                              : 0,
                          pageTurn: preferences.pageTurn,
                          turn: turn,
                          insets: EdgeInsets.only(
                            top: math.max(0, _topBarHeight - pageTop),
                            bottom: math.max(
                              0,
                              _bottomBarHeight -
                                  media.padding.bottom -
                                  ReaderFooter.height,
                            ),
                          ),
                        ),
                      ),
                      // Kept in place while the controls show, so the page
                      // keeps its size; the bottom bar covers it then.
                      ReaderFooter(
                        label: readerFooterLabel(state),
                        color: colors.text,
                        visible: !visible,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: OpeningCoverOverlay(
                bookId: state.book.id,
                ready: state.ready,
                background:
                    page?.background ??
                    Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
            ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _Chrome(
                  visible: visible,
                  slideFrom: const Offset(0, -1),
                  child: _MeasuredHeight(
                    onHeight: (height) =>
                        setState(() => _topBarHeight = height),
                    child: _TopBar(
                      state: state,
                      onContents: state.toc.isEmpty
                          ? null
                          : () => _showToc(state, controller),
                      bookmarked: here != null,
                      onToggleBookmark: state.position == null
                          ? null
                          : () => _toggleBookmark(state, here),
                      onBookmarks: () => _showBookmarks(state, controller),
                      onHighlights: state.supportsHighlights
                          ? () => _showHighlights(state, controller)
                          : null,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _Chrome(
                  visible: visible,
                  slideFrom: const Offset(0, 1),
                  child: _MeasuredHeight(
                    onHeight: (height) =>
                        setState(() => _bottomBarHeight = height),
                    child: _BottomBar(
                      state: state,
                      onPrevious: () => turn(false),
                      onNext: () => turn(true),
                      onSettings: () => showReaderSettingsSheet(
                        context,
                        request: widget.request,
                        format: state.book.format,
                      ),
                      onJump: (progression) => _jumpTo(progression, controller),
                      onSearch: state.supportsSearch
                          ? () => _showSearch(controller)
                          : null,
                      onPreview: overview
                          ? (value) => _scrubbing.value = value
                          : null,
                      origin: overview ? _originValue : null,
                      onReturn: overview && _origin != null
                          ? () => _returnToOrigin(controller)
                          : null,
                    ),
                  ),
                ),
              ),
            ].map((bar) => Theme(data: chromeTheme, child: bar)),
          ],
        );
      },
    );
  }

  Widget _buildPage({
    required ReaderOpen state,
    required ReaderController controller,
    required Widget view,
    required bool isEpub,
    required bool paginated,
    required bool overview,
    required ColorFilter filter,
    required _OverviewColors colors,
    required bool drawnPage,
    required double verticalMargins,
    required PageTurnStyle pageTurn,
    required void Function(bool forward) turn,
    required EdgeInsets insets,
  }) {
    // Paginated pages turn on a swipe or an edge tap, animated by the
    // app; the engine never pans between them.
    return PageTurnGestures(
      // Zoomed in, one finger moves the page instead.
      enabled: paginated && !overview && !_zoomedIn(state, drawnPage),
      // The engine's own tap strips: 30% of the width, at least 80
      // points, for EPUB (Readium's DirectionalNavigationAdapter); the
      // plugin's 70-point strips for PDF, so a tap there does not also
      // toggle the controls.
      edgeWidth: isEpub
          ? (width) => math.min(math.max(80, width * 0.3), width / 2)
          : (_) => 70,
      // Text is selected with a long press, so only drags that start
      // straight away turn the page: EPUB, and drawn PDF pages whose text
      // can be read.
      claimWindow: isEpub || (drawnPage && _pdfText)
          ? const Duration(milliseconds: 250)
          : null,
      selecting: isEpub || (drawnPage && _pdfText) ? _selecting : null,
      onTurn: (forward) {
        _controlsVisible.value = false;
        turn(forward);
      },
      // The page follows the finger.
      onDrag: _turnDrag,
      child: ValueListenableBuilder<double?>(
        valueListenable: _scrubbing,
        builder: (context, scrubbing, live) => PageTurnTransition(
          key: _turner,
          position: state.position,
          overview: overview,
          overviewInsets: insets,
          surround: colors.surround,
          blankCard: colors.card,
          cardEdge: colors.edge,
          pageShadow: colors.shadow,
          style: pageTurn,
          card: (offset) => _card(state, offset, isEpub, filter, colors),
          // A filtered live page is drawn through a layer, which the zoom
          // would reallocate on every frame. A drawn page is a card
          // already.
          zoomWithCard: filter != PdfPageFilter.none && !drawnPage,
          centrePreview: overview && scrubbing != null
              ? _preview(state, scrubbing, isEpub, filter, colors)
              : null,
          onCloseOverview: () => _controlsVisible.value = false,
          onTurn: (forward) {
            final now = ref.read(readerControllerProvider(widget.request));
            _turnFrom = now is ReaderOpen ? now.position?.locator : null;
            return forward ? controller.goForward() : controller.goBackward();
          },
          onLeft: (forward, picture) => _rememberLeft(forward, picture, isEpub),
          onTimed: (timing) => ref
              .read(appLoggerProvider)
              .debug(
                'reader.page_turn',
                fields: {
                  'capture_ms': timing.capture.inMilliseconds,
                  'settle_ms': timing.settle.inMilliseconds,
                  'turned': timing.turned,
                },
              ),
          child: live!,
        ),
        child: _withCroppedPage(
          drawnPage ? _croppedPage(state, filter, colors, overview) : null,
          // The engine has no top and bottom margins: the space is left
          // around its view and shows the Scaffold's page colour. Not
          // animated, since every size change reflows the book.
          Padding(
            key: const ValueKey('reader-vertical-margins'),
            padding: EdgeInsets.symmetric(vertical: verticalMargins),
            child: PageColorFilter(
              filter: filter,
              identity: PdfPageFilter.none,
              child: view,
            ),
          ),
        ),
      ),
    );
  }

  /// Whether the drawn page shown is zoomed in.
  bool _zoomedIn(ReaderOpen state, bool drawnPage) {
    final page = state.position?.pageNumber;
    return drawnPage && page != null && _zoomedPage == page - 1;
  }

  /// The engine's [live] view, hidden under [cropped] when given. The tree
  /// keeps its shape either way, so the view is never recreated (which
  /// would reload the book).
  Widget _withCroppedPage(Widget? cropped, Widget live) => Stack(
    fit: StackFit.expand,
    children: [
      Offstage(offstage: cropped != null, child: live),
      ?cropped,
    ],
  );

  /// Whether the PDF's page is shown as the app's own drawing over the
  /// engine's view: in the paginated layout, cropped or whole, so its text
  /// can be selected (READER_ENGINE_SPECIFICATION.md §11.7) and it can be
  /// cropped, which the engine cannot do.
  bool _showsDrawnPdfPage(ReaderOpen state) {
    if (state.book.format != PublicationFormat.pdf) return false;
    final preferences = ref.read(readerPreferencesProvider);
    return preferences.pdfLayout == PageLayout.paginated &&
        ref.read(bookCoverServiceProvider).canUsePdfPages;
  }

  /// Whether the drawn PDF pages are cropped to their print.
  bool _cropsMargins(ReaderOpen state) {
    if (state.book.format != PublicationFormat.pdf) return false;
    // Read, not watched: also used outside build; build watches them.
    final preferences = ref.read(readerPreferencesProvider);
    return preferences.pdfCropMargins &&
        preferences.pdfLayout == PageLayout.paginated &&
        ref.read(bookCoverServiceProvider).canUsePdfPages;
  }

  /// The current PDF page drawn cropped, or null (the engine's own page
  /// shows) until it is drawn. Taps on it work as on the engine's page: in
  /// the middle they show or hide the controls; at the sides they turn
  /// the page ([PageTurnGestures] takes those first).
  Widget? _croppedPage(
    ReaderOpen state,
    ColorFilter filter,
    _OverviewColors colors,
    bool overview,
  ) {
    final page = state.position?.pageNumber;
    final index = page == null ? null : page - 1;
    if (_pdfUnavailable || _pdfFailed.contains(index)) return null;
    final file = index == null || !state.ready ? null : _pdfPage(index);
    if (index == null || file == null) {
      // The engine's uncropped page is never shown while the cropped one
      // is drawn: the opening's loading indicator stays instead, so the
      // page does not change size as it appears.
      // In the page's text colour, so it shows on a dark page too.
      return Theme(
        key: const ValueKey('reader-cropped-page-waiting'),
        data: Theme.of(context).copyWith(
          progressIndicatorTheme: ProgressIndicatorThemeData(
            color: colors.text,
          ),
        ),
        child: const AppLoadingIndicator(),
      );
    }
    final region = _pdfRegions[index];
    final selectable = _pdfText && !overview && region != null;
    return ValueListenableBuilder(
      valueListenable: _selecting,
      builder: (context, selecting, _) => ZoomablePdfPage(
        // A new page starts at its normal size.
        key: ValueKey(('reader-cropped-page', index)),
        file: file,
        panEnabled: !selecting,
        overlay: selectable
            ? (page, zoom) => PdfTextSelectionLayer(
                key: ValueKey(('reader-pdf-selection', index)),
                page: page,
                drawn: region,
                zoom: zoom,
                selecting: _selecting,
                select: (start, stop) => _selectPdfText(index, start, stop),
                onLookUp: (selection) =>
                    unawaited(_lookUpPdfText(index, selection)),
                onQuote: (selection) => ref
                    .read(readerControllerProvider(widget.request).notifier)
                    .pdfTextAction(
                      index,
                      ReaderTextAction.quote,
                      selection.text,
                    ),
                onCopied: () =>
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Copied.'))),
              )
            : null,
        paint: (file, fit) => _PdfCard(
          file: file,
          filter: filter,
          paper: colors.pdfPaper,
          fit: fit,
        ),
        drawPart: (part, width) async {
          final watch = Stopwatch()..start();
          final drawn = await (await _pdfPages)?.drawPart(
            index,
            part,
            width: width,
          );
          ref
              .read(appLoggerProvider)
              .debug(
                'reader.pdf_zoom_part',
                fields: {'ms': watch.elapsedMilliseconds, 'width': width},
              );
          return drawn;
        },
        onZoomed: (zoomed) => setState(
          () => _zoomedPage = zoomed
              ? index
              : (_zoomedPage == index ? null : _zoomedPage),
        ),
        // The overview shows the whole page.
        resetZoom: overview,
        // In the overview, the page overview handles taps itself.
        onTap: overview
            ? null
            : () => _controlsVisible.value = !_controlsVisible.value,
      ),
    );
  }

  /// The text of PDF page [index] from [start] to [stop]; null when there
  /// is none or it cannot be read.
  Future<PdfTextSelection?> _selectPdfText(
    int index,
    PdfPagePoint start,
    PdfPagePoint stop,
  ) async {
    try {
      return await (await _pdfPages)?.selectText(index, start, stop);
    } on AppError catch (error) {
      ref
          .read(appLoggerProvider)
          .warning('reader.pdf_select_failed', error: error);
    } on StateError {
      // The pages were closed (cropping switched): nothing is selected.
    }
    return null;
  }

  /// Looks up [selection] on PDF page [index], with the sentence around it
  /// when it can be found.
  Future<void> _lookUpPdfText(int index, PdfTextSelection selection) async {
    String? sentence;
    try {
      sentence = await (await _pdfPages)?.sentenceAround(index, selection);
    } on AppError catch (error) {
      // Saved without a sentence.
      ref
          .read(appLoggerProvider)
          .warning('reader.pdf_sentence_failed', error: error);
    } on StateError {
      // The pages were closed: looked up without a sentence.
    }
    if (!mounted) return;
    ref
        .read(readerControllerProvider(widget.request).notifier)
        .pdfTextAction(
          index,
          ReaderTextAction.lookUp,
          selection.text,
          sentence: sentence,
        );
  }

  /// Colours of the overview: cards in the page colour on a slightly
  /// darker (or lighter) surround.
  _OverviewColors _overviewColors(
    ReaderAppearance? page,
    bool isEpub,
    ReaderPreferences preferences,
  ) {
    final Color card;
    final Color text;
    if (page != null) {
      card = page.background;
      text = page.foreground;
    } else {
      // A light PDF: white pages, as the engine shows them.
      card = const Color(0xFFFFFFFF);
      text = context.colorTokens.textPrimary;
    }
    final dark = ThemeData.estimateBrightnessForColor(card) == Brightness.dark;
    return _OverviewColors(
      card: card,
      text: text,
      surround: Color.lerp(card, text, dark ? 0.1 : 0.08)!,
      edge: text.withValues(alpha: 0.16),
      // A dark PDF's pages are drawn white and inverted by the filter.
      pdfPaper: const Color(0xFFFFFFFF),
      // The page's own ink on light pages; on dark ones, a deeper shade of
      // the page, since a light shadow would read as a glow.
      shadow: dark
          ? Color.lerp(
              card,
              const Color(0xFF000000),
              0.7,
            )!.withValues(alpha: 0.6)
          : text.withValues(alpha: 0.22),
    );
  }

  /// The picture of the page [offset] pages away, for the overview.
  Widget? _card(
    ReaderOpen state,
    int offset,
    bool isEpub,
    ColorFilter filter,
    _OverviewColors colors,
  ) {
    final position = state.position;
    if (position == null) return null;
    if (isEpub) {
      final picture = _visited?.pictureNear(position.locator, offset);
      return picture == null
          ? null
          : RawImage(image: picture, fit: BoxFit.fill);
    }
    final page = position.pageNumber;
    final pages = state.pageCount;
    if (page == null || pages == null) return null;
    final index = page - 1 + offset;
    if (index < 0 || index >= pages) return const SizedBox.shrink();
    _openPdfPages(state);
    final file = _pdfPage(index);
    // Not drawn yet: a blank card, and a tap turn waits for the engine.
    if (file == null) return null;
    return _PdfCard(
      file: file,
      filter: filter,
      paper: colors.pdfPaper,
      fit: _pdfCardFit,
    );
  }

  /// Fits a drawn page as the engine fits the live one; a cropped page is
  /// fitted whole.
  BoxFit get _pdfCardFit =>
      !_pdfCropped &&
          ref.read(readerPreferencesProvider).pdfFit == PdfPageFit.width
      ? BoxFit.fitWidth
      : BoxFit.contain;

  /// Which pages around the one shown are drawn while reading a PDF, in
  /// order: the page itself first, for when it is shown cropped.
  static const _predrawReach = [0, 1, -1, 2];

  /// Draws the PDF pages around the one shown, in paginated layouts, so
  /// they are ready (and decoded) before the next turn.
  void _predrawAround(ReaderOpen state) {
    if (state.book.format != PublicationFormat.pdf) return;
    final preferences = ref.read(readerPreferencesProvider);
    if (preferences.pdfLayout != PageLayout.paginated) return;
    final page = state.position?.pageNumber;
    final pages = state.pageCount;
    if (page == null || pages == null) return;
    _openPdfPages(state);
    for (final offset in _predrawReach) {
      final index = page - 1 + offset;
      if (index >= 0 && index < pages) _pdfPage(index);
    }
  }

  /// PDF page [index] if drawn already; otherwise asks for it and rebuilds
  /// when it is ready. A page that cannot be drawn stays blank.
  File? _pdfPage(int index) {
    final file = _pdfFiles[index];
    if (file != null || !_pdfAsked.add(index)) return file;
    final pages = _pdfPages;
    if (pages == null) {
      _pdfAsked.remove(index);
      return null;
    }
    final opened = _pdfOpened;
    bool current() => mounted && opened == _pdfOpened;
    unawaited(
      pages
          .then<(File, PdfPageRegion, bool)?>((pages) async {
            if (pages == null) return null;
            final file = await pages.page(index);
            return (file, await pages.drawnRegion(index), pages.supportsText);
          })
          .then<void>((drawn) async {
            if (!mounted || !current()) return;
            if (drawn == null) {
              setState(() => _pdfUnavailable = true);
              return;
            }
            final (file, region, text) = drawn;
            // Decoded before it is shown, so it never appears blank.
            await precacheImage(FileImage(file), context, onError: (_, _) {});
            if (current()) {
              setState(() {
                _pdfFiles[index] = file;
                _pdfRegions[index] = region;
                _pdfText = text;
              });
            }
          })
          .catchError((Object _) {
            if (current()) setState(() => _pdfFailed.add(index));
          }),
    );
    return null;
  }

  /// What the middle card shows while the scrubber is dragged: the PDF
  /// page it points at, or a blank page with the percentage for EPUB.
  Widget _preview(
    ReaderOpen state,
    double value,
    bool isEpub,
    ColorFilter filter,
    _OverviewColors colors,
  ) {
    final pages = state.pageCount;
    if (!isEpub && pages != null) {
      return _PdfCard(
        file: _pdfPage(pdfPageForProgression(value, pages) - 1),
        filter: filter,
        paper: colors.pdfPaper,
        fit: _pdfCardFit,
      );
    }
    return Center(
      child: Text(
        ReaderScrubber.labelFor(state, value),
        style: Theme.of(context).textTheme.displayMedium
            ?.copyWith(color: colors.text),
      ),
    );
  }

  /// Closes the drawn PDF pages; they open again when next needed.
  void _closePdfPages() {
    final open = _pdfPages;
    if (open != null) unawaited(open.then((pages) => pages?.close()));
    _pdfPages = null;
    _pdfCropped = false;
    _pdfOpened++;
    _pdfFiles.clear();
    _pdfAsked.clear();
    _pdfFailed.clear();
    _pdfUnavailable = false;
    _pdfRegions.clear();
    _pdfText = false;
  }

  void _openPdfPages(ReaderOpen state) {
    final crop = _cropsMargins(state);
    if (_pdfPages != null) {
      if (crop == _pdfCropped) return;
      // Cropping was switched on or off: the pages are drawn again.
      _closePdfPages();
    }
    _pdfOpened++;
    _pdfCropped = crop;
    final covers = ref.read(bookCoverServiceProvider);
    if (!covers.canUsePdfPages) {
      _pdfPages = Future.value();
      return;
    }
    final logger = ref.read(appLoggerProvider);
    // As sharp as the screen, since a drawn page stands in for the live
    // one during a turn.
    final media = MediaQuery.of(context);
    final width = (media.size.width * media.devicePixelRatio).round().clamp(
      BookCoverService.pageRenderWidth,
      maxPdfDrawWidth,
    );
    _pdfPages = covers
        .openReadingPages(state.book.id, width: width, cropMargins: crop)
        .then<PdfReadingPages?>(
          (pages) {
            if (!mounted) {
              unawaited(pages.close());
              return null;
            }
            return pages;
          },
          onError: (Object error) {
            // The overview shows blank cards instead.
            logger.warning('reader.overview_pages_failed', error: error);
            return null;
          },
        );
  }

  /// Keeps a picture of the EPUB page just left, linked to the new one.
  Future<void> _rememberLeft(
    bool forward,
    ui.Image picture,
    bool isEpub,
  ) async {
    final from = _turnFrom;
    final now = ref.read(readerControllerProvider(widget.request));
    final to = now is ReaderOpen ? now.position?.locator : null;
    if (!isEpub || from == null || to == null || !mounted) {
      picture.dispose();
      return;
    }
    final visited = _visited ??= VisitedPages(
      isSameLocation: ref.read(locatorInterpreterProvider).isSameLocation,
    );
    try {
      final small = await shrinkPicture(picture);
      visited.remember(from, small);
      if (forward) {
        visited.link(from, to);
      } else {
        visited.link(to, from);
      }
    } finally {
      picture.dispose();
    }
    if (mounted) setState(() {});
  }

  Future<void> _returnToOrigin(ReaderController controller) async {
    final origin = _origin;
    if (origin == null) return;
    if (!await controller.goToLocator(origin) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That position could not be opened.')),
      );
    }
  }

  /// The bookmark at the current position, if any.
  BookmarkEntry? _bookmarkAt(
    ReaderPosition? position,
    List<BookmarkEntry> bookmarks,
  ) {
    if (position == null) return null;
    final interpreter = ref.read(locatorInterpreterProvider);
    for (final entry in bookmarks) {
      final locator = entry.locator;
      if (locator != null &&
          interpreter.isSameLocation(locator, position.locator)) {
        return entry;
      }
    }
    return null;
  }

  Future<void> _toggleBookmark(ReaderOpen state, BookmarkEntry? here) async {
    if (here != null) {
      return deleteBookmarkWithUndo(context, ref, here.bookmark);
    }
    final position = state.position;
    if (position == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(bookmarkActionsProvider)
          .add(state.book.id, position.locator);
    } on Object {
      messenger.showSnackBar(
        const SnackBar(content: Text('The bookmark could not be saved.')),
      );
      return;
    }
    messenger.showSnackBar(const SnackBar(content: Text('Bookmark added.')));
  }

  Future<void> _showBookmarks(
    ReaderOpen state,
    ReaderController controller,
  ) async {
    final entry = await showModalBottomSheet<BookmarkEntry>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BookmarksSheet(bookId: state.book.id),
    );
    if (entry == null || !mounted) return;
    final locator = entry.locator;
    final found = locator != null && await controller.goToLocator(locator);
    if (!found && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This bookmark\'s location could not be found. '
            'The bookmark has been kept.',
          ),
        ),
      );
    }
  }

  Future<void> _showHighlights(
    ReaderOpen state,
    ReaderController controller,
  ) async {
    final entry = await showModalBottomSheet<HighlightEntry>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => HighlightsSheet(bookId: state.book.id),
    );
    if (entry == null || !mounted) return;
    final locator = entry.locator;
    final found = locator != null && await controller.goToLocator(locator);
    if (!found && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This highlight\'s location could not be found. '
            'The highlight and its note have been kept.',
          ),
        ),
      );
    }
  }

  Future<bool> _jumpTo(double progression, ReaderController controller) async {
    final jumped = await controller.goToProgression(progression);
    if (!jumped && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That position could not be opened.')),
      );
    }
    return jumped;
  }

  Future<void> _showSearch(ReaderController controller) async {
    final result = await showReaderSearchSheet(
      context,
      request: widget.request,
    );
    if (result == null || !mounted) return;
    if (!await controller.goToSearchResult(result) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That match could not be opened.')),
      );
    }
  }

  Future<void> _showToc(ReaderOpen state, ReaderController controller) async {
    final entry = await showTocSheet(
      context,
      state.toc,
      currentTitle: state.position?.chapterTitle,
    );
    if (entry == null || !mounted) return;
    final found = await controller.goToTocEntry(entry);
    if (!found && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That section could not be opened.')),
      );
    }
  }
}

/// Scaffold body for states without the engine view.
class _PlainFrame extends StatelessWidget {
  const _PlainFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppBar(),
        Expanded(child: child),
      ],
    );
  }
}

/// Slides and fades reader controls. Hidden controls ignore input and are
/// removed from the accessibility tree.
class _Chrome extends StatelessWidget {
  const _Chrome({
    required this.visible,
    required this.slideFrom,
    required this.child,
  });

  final bool visible;
  final Offset slideFrom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 180);
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : slideFrom,
          duration: duration,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: duration,
            child: Material(
              color: context.colorTokens.surfaceElevated,
              elevation: 1,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.state,
    required this.onContents,
    required this.bookmarked,
    required this.onToggleBookmark,
    required this.onBookmarks,
    required this.onHighlights,
  });

  final ReaderOpen state;
  final VoidCallback? onContents;
  final bool bookmarked;

  /// Null until the reader has reported a position.
  final VoidCallback? onToggleBookmark;
  final VoidCallback onBookmarks;

  /// Null when the publication has no highlight support (PDF).
  final VoidCallback? onHighlights;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final chapter = state.position?.chapterTitle;
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            const BackButton(),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.book.title,
                    style: text.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (chapter != null && chapter.trim().isNotEmpty)
                    Text(
                      chapter,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: bookmarked ? 'Remove bookmark' : 'Add bookmark',
              isSelected: bookmarked,
              icon: const Icon(Icons.bookmark_add_outlined),
              selectedIcon: const Icon(Icons.bookmark),
              onPressed: onToggleBookmark,
            ),
            IconButton(
              tooltip: 'Bookmarks',
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: onBookmarks,
            ),
            if (onHighlights != null)
              IconButton(
                tooltip: 'Highlights',
                icon: const Icon(Icons.format_color_text),
                onPressed: onHighlights,
              ),
            // Shown only when the publication has a table of contents.
            if (onContents != null)
              IconButton(
                tooltip: 'Contents',
                icon: const Icon(Icons.toc),
                onPressed: onContents,
              ),
            const SizedBox(width: AppSpacing.space4),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.state,
    required this.onPrevious,
    required this.onNext,
    required this.onSettings,
    required this.onJump,
    this.onSearch,
    this.onPreview,
    this.origin,
    this.onReturn,
  });

  final ValueChanged<double?>? onPreview;
  final double? origin;
  final VoidCallback? onReturn;

  final ReaderOpen state;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSettings;
  final Future<bool> Function(double progression) onJump;

  /// Null when the publication cannot be searched (PDF).
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final label = readerProgressLabel(state);
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Shown only where the engine can place a whole-book position.
          if (state.ready && state.supportsProgressionJump)
            ReaderScrubber(
              state: state,
              onJump: onJump,
              onPreview: onPreview,
              origin: origin,
              onReturn: onReturn,
            ),
          SizedBox(
            height: 56,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous page',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: state.ready ? onPrevious : null,
                ),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next page',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: state.ready ? onNext : null,
                ),
                if (onSearch != null)
                  IconButton(
                    tooltip: 'Search in book',
                    icon: const Icon(Icons.search),
                    onPressed: state.ready ? onSearch : null,
                  ),
                IconButton(
                  tooltip: 'Reading settings',
                  // Text settings for EPUB; PDF has only page settings.
                  icon: Icon(
                    state.book.format == PublicationFormat.epub
                        ? Icons.text_fields
                        : Icons.tune,
                  ),
                  onPressed: state.ready ? onSettings : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The dim line under the page: "34% · Page 12 of 240" for PDF, "34% ·
/// Loc 312 of 1,480" for EPUB, the percentage alone while the page or
/// location is unknown, and empty until the first position.
String readerFooterLabel(ReaderOpen state) {
  final position = state.position;
  if (position == null) return '';
  final progression = position.progression;
  final parts = [if (progression != null) '${(progression * 100).round()}%'];
  final pdf = state.book.format == PublicationFormat.pdf;
  final (at, of) = pdf
      ? (position.pageNumber, state.pageCount)
      : (position.location, state.locationCount);
  if (at != null && of != null && at <= of) {
    parts.add('${pdf ? 'Page' : 'Loc'} ${_grouped(at)} of ${_grouped(of)}');
  }
  return parts.join(' · ');
}

/// [value] with thousands separated by commas.
String _grouped(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

/// A small, dim line of progress under the page while reading.
class ReaderFooter extends StatelessWidget {
  const ReaderFooter({
    super.key,
    required this.label,
    required this.color,
    required this.visible,
  });

  /// Space kept for it under the page.
  static const double height = 28;

  final String label;

  /// The page's text colour; shown faint.
  final Color color;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // Its own size whatever the text scale: there is only this
            // much room, and the same is shown, larger, in the bottom bar.
            textScaler: TextScaler.noScaling,
            style: style?.copyWith(
              color: color.withValues(alpha: 0.45),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Page 3 of 120" for PDF ("Page 3" when the count is unknown), "34%" for
/// EPUB, empty until the first position.
/// EPUB page counts depend on font and screen, so only progression is shown
/// (spec §9.5: approximate display value).
String readerProgressLabel(ReaderOpen state) {
  final position = state.position;
  if (position == null) return '';
  if (state.book.format == PublicationFormat.pdf) {
    final page = position.pageNumber;
    if (page != null) {
      final pages = state.pageCount;
      return pages == null ? 'Page $page' : 'Page $page of $pages';
    }
  }
  final progression = position.progression;
  if (progression == null) return '';
  return '${(progression * 100).round()}%';
}

class _ProblemView extends StatelessWidget {
  const _ProblemView({required this.problem, required this.onRetry});

  final ReaderProblem problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    void back() => Navigator.of(context).maybePop();
    final (title, message) = switch (problem) {
      ReaderProblem.bookNotFound => (
        'Book not found',
        'This book is no longer in your library.',
      ),
      ReaderProblem.missingFile => (
        'The book file is missing',
        'Its file is no longer in the app. You can remove the book and import '
            'the file again.',
      ),
      ReaderProblem.unreadable => (
        'This book could not be opened',
        'The file may be damaged. Your library and reading data have not been '
            'changed.',
      ),
      ReaderProblem.unsupported => (
        'This book is not supported',
        'Reado can open EPUB and PDF files without DRM protection.',
      ),
      ReaderProblem.failed => (
        'Something went wrong',
        'The book could not be shown. Your reading position has been kept.',
      ),
    };
    final canRetry = problem == ReaderProblem.failed;
    return AppErrorState(
      title: title,
      message: message,
      retryLabel: canRetry ? 'Try again' : 'Back to library',
      onRetry: canRetry ? onRetry : back,
    );
  }
}

/// Bookmarks of the open book; returns the one to go to.
class _BookmarksSheet extends ConsumerWidget {
  const _BookmarksSheet({required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarks = ref.watch(bookBookmarksProvider(bookId));
    final text = Theme.of(context).textTheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, scrollController) => SheetMessenger(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenEdge,
                0,
                AppSpacing.screenEdge,
                AppSpacing.space8,
              ),
              child: Text('Bookmarks', style: text.titleMedium),
            ),
            Expanded(
              child: bookmarks.when(
                loading: () => const AppLoadingIndicator(),
                error: (_, _) => const AppErrorState(
                  title: 'Bookmarks could not be loaded',
                  message: 'Your bookmarks have not been changed.',
                ),
                data: (list) => list.isEmpty
                    ? const AppEmptyState(
                        icon: Icons.bookmark_border,
                        title: 'No bookmarks in this book',
                        message:
                            'Tap the bookmark button at the top to save the '
                            'current page.',
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final entry = list[index];
                          return BookmarkTile(
                            key: ValueKey(entry.bookmark.id),
                            entry: entry,
                            showBookTitle: false,
                            onOpen: () => Navigator.of(context).pop(entry),
                            onRename: () =>
                                renameBookmark(context, ref, entry.bookmark),
                            onDelete: () => deleteBookmarkWithUndo(
                              context,
                              ref,
                              entry.bookmark,
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reports its child's height after layout, for fitting the overview's card
/// between the bars.
class _MeasuredHeight extends SingleChildRenderObjectWidget {
  const _MeasuredHeight({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasuredHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasuredHeight renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderMeasuredHeight extends RenderProxyBox {
  _RenderMeasuredHeight(this.onHeight);

  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _reported) return;
    _reported = height;
    // After this frame: reporting rebuilds the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(height);
    });
  }
}

final class _OverviewColors {
  const _OverviewColors({
    required this.card,
    required this.text,
    required this.surround,
    required this.edge,
    required this.pdfPaper,
    required this.shadow,
  });

  final Color card;
  final Color text;
  final Color surround;
  final Color edge;
  final Color pdfPaper;

  /// Under a page turning over another (cover).
  final Color shadow;
}

/// One PDF page drawn for the overview, on the engine's white surround and
/// through the same colour filter as the live page; blank until drawn.
class _PdfCard extends StatelessWidget {
  const _PdfCard({
    required this.file,
    required this.filter,
    required this.paper,
    required this.fit,
  });

  final File? file;
  final ColorFilter filter;
  final Color paper;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final file = this.file;
    // Recoloured as it is painted, not through a layer of its own: a layer
    // is a buffer the card's size, and the size changes on every frame of
    // the zoom into the overview, so the GPU allocated and freed one per
    // card per frame (up to 227 ms a frame on the phone when memory was
    // short; Perfetto traces, 27 Nov 2026). The file is precached, so the
    // image is there from the first frame.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PdfPageFilter.recolor(filter, paper),
        image: file == null
            ? null
            : DecorationImage(
                image: FileImage(file),
                fit: fit,
                colorFilter: filter == PdfPageFilter.none ? null : filter,
              ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// The widest a PDF page is drawn for reading, in pixels; wider screens
/// show it slightly scaled up.
const int maxPdfDrawWidth = 2000;

/// How far a camera cutout reaches down from the top of the screen, if
/// there is one there; the page stays clear of it. Visible for testing.
double topCutout(MediaQueryData media) {
  var bottom = 0.0;
  for (final feature in media.displayFeatures) {
    final bounds = feature.bounds;
    if (feature.type == ui.DisplayFeatureType.cutout &&
        bounds.top <= 0 &&
        bounds.bottom < media.size.height / 4) {
      bottom = math.max(bottom, bounds.bottom);
    }
  }
  return bottom;
}

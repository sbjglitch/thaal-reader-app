import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_readium/flutter_readium.dart' hide PublicationFormat;

import '../../app/theme/highlight_colors.dart';
import '../../app/theme/reading_page_colors.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/locator_envelope.dart';
import '../../domain/entities/reader_preferences.dart';
import '../../domain/services/sentence_around.dart';
import 'epub_progression_map.dart';
import 'pdf_page_turns.dart';
import 'publication_reader.dart';

/// [PublicationReader] backed by `flutter_readium` 0.9.0. The only place,
/// with `ReadiumPublicationInspector`, that touches plugin types.
///
/// `FlutterReadium` is a singleton with one global publication, so this
/// class enforces a single session and tags every subscription with a
/// generation number: events that arrive after [close] or after a newer
/// [open] are dropped.
class ReadiumPublicationReader implements PublicationReader {
  ReadiumPublicationReader(this._readium);

  final FlutterReadium _readium;
  final _events = StreamController<ReaderEvent>.broadcast();
  final List<StreamSubscription<Object?>> _subscriptions = [];

  int _generation = 0;

  /// Serialises open/close so a close from a disposed screen can never run
  /// in the middle of the next open.
  Future<void> _lastOperation = Future.value();
  Publication? _publication;
  PublicationFormat? _format;
  List<Link> _toc = const [];

  /// Whole-book position map of the open EPUB; null for PDF or when the
  /// file could not be read.
  EpubProgressionMap? _epubProgression;

  /// Where PDF page turns go, while a paginated PDF is open: turns jump to
  /// the page instead of playing the engine's own slide under the app's
  /// turn animation; null otherwise.
  PdfPageTurns? _pdfTurns;
  bool _pdfPaginated = false;

  @override
  Stream<ReaderEvent> get events => _events.stream;

  @override
  bool get isOpen => _publication != null;

  Future<T> _serial<T>(Future<T> Function() operation) {
    final result = _lastOperation.then((_) => operation());
    _lastOperation = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<OpenedPublication> open({
    required String filePath,
    required PublicationFormat format,
    required ReaderAppearance appearance,
  }) => _serial(() => _open(filePath, format, appearance));

  Future<OpenedPublication> _open(
    String filePath,
    PublicationFormat format,
    ReaderAppearance appearance,
  ) async {
    await _close();
    final generation = ++_generation;
    // Defaults are what the navigator starts with, so the first page renders
    // with the user's preferences instead of reflowing after load.
    switch (format) {
      case PublicationFormat.epub:
        _readium.setDefaultPreferences(epubPreferencesFrom(appearance));
      case PublicationFormat.pdf:
        _readium.setDefaultPDFPreferences(pdfPreferencesFrom(appearance));
    }
    _pdfPaginated = appearance.preferences.pdfLayout == PageLayout.paginated;

    final Publication publication;
    try {
      publication = await _readium.openPublication(
        Uri.file(filePath).toString(),
      );
    } on ReadiumException catch (error) {
      throw mapReadiumError(error.error);
    } on Exception {
      throw const ReaderFailure(ReaderFailureKind.engine, code: 'open_failed');
    }
    if (generation != _generation) {
      // close() ran while opening; do not leave the publication open.
      await _closeQuietly();
      throw const ReaderFailure(ReaderFailureKind.engine, code: 'cancelled');
    }

    _publication = publication;
    _format = format;
    _toc = publication.tocFlattened;
    final pages = publication.metadata.numberOfPages ?? 0;
    _pdfTurns = format == PublicationFormat.pdf && pages > 0
        ? PdfPageTurns(pages)
        : null;
    if (format == PublicationFormat.epub) {
      _epubProgression = EpubProgressionMap.fromFile(filePath, [
        for (final link in publication.readingOrder) link.href,
      ]);
    }
    _listen(generation);
    return OpenedPublication(
      title: publication.metadata.title,
      toc: tocEntriesFrom(publication.tableOfContents),
    );
  }

  /// Flattens [links] in the same order as `Publication.tocFlattened`
  /// (depth-first, parent before children) so [TocEntry.index] matches.
  /// Visible for tests.
  static List<TocEntry> tocEntriesFrom(List<Link> links) {
    final entries = <TocEntry>[];
    void visit(List<Link> level, int depth) {
      for (final link in level) {
        final title = link.title?.trim();
        entries.add(
          TocEntry(
            index: entries.length,
            title: title == null || title.isEmpty ? 'Untitled section' : title,
            depth: depth,
          ),
        );
        visit(link.children, depth + 1);
      }
    }

    visit(links, 0);
    return entries;
  }

  void _listen(int generation) {
    bool current() => generation == _generation;

    _subscriptions
      ..add(
        _readium.onReaderStatusChanged.listen((status) {
          if (!current()) return;
          switch (status) {
            case ReadiumReaderStatus.ready:
              _events.add(const ReaderReady());
            case ReadiumReaderStatus.reachedEndOfPublication:
              _events.add(const ReaderReachedEnd());
            case ReadiumReaderStatus.loading:
            case ReadiumReaderStatus.closed:
            case ReadiumReaderStatus.error:
              break;
          }
        }),
      )
      ..add(
        _readium.onTextLocatorChanged.listen((locator) {
          final format = _format;
          if (!current() || format == null) return;
          final position = positionFrom(locator, format);
          if (position.pageNumber case final page?) {
            _pdfTurns?.reported(page);
          }
          _events.add(ReaderPositionChanged(position));
        }),
      )
      ..add(
        _readium.onErrorEvent.listen((error) {
          if (!current()) return;
          _events.add(
            ReaderErrorEvent(mapReadiumError(error), fatal: error.isFatal),
          );
        }),
      );
  }

  @override
  Widget buildView({
    LocatorEnvelope? initialLocator,
    required ValueNotifier<bool> controlsVisible,
    ValueNotifier<bool>? selecting,
    required Widget loading,
  }) {
    final publication = _publication;
    if (publication == null) {
      throw StateError('buildView called without an open publication');
    }
    final generation = _generation;
    bool current() => generation == _generation;
    final highlights = supportsHighlights;
    return ReadiumReaderWidget(
      publication: publication,
      selectionActions: highlights ? _textActions : const [],
      // The selected text is user content and is not kept here.
      onTextSelected: selecting == null
          ? null
          : (_) {
              if (current()) selecting.value = true;
            },
      onSelectionAction: highlights
          ? (event) {
              // The engine closes the selection after an action.
              selecting?.value = false;
              final action = textActionFor(event.actionId);
              if (!current() || action == null) return;
              _events.add(
                textActionEvent(action, event.locator, event.selectedText),
              );
            }
          : null,
      onDecorationInteraction: highlights
          ? (event) {
              if (!current() || event.group != _highlightGroup) return;
              if (event.type != DecorationInteractionType.tap) return;
              _events.add(ReaderHighlightTapped(event.decorationId));
            }
          : null,
      initialLocator: initialLocator == null
          ? null
          : Locator.fromJson(initialLocator.locator),
      shouldShowControls: controlsVisible,
      loadingWidget: loading,
      goBackwardSemanticLabel: 'Previous page',
      goForwardSemanticLabel: 'Next page',
      toggleShowControlsSemanticLabel: 'Show or hide reader controls',
      // Offline app: external links are not followed (spec §7.5). A
      // confirm-and-open policy can be added later.
      onExternalLinkActivated: (_) {},
    );
  }

  @override
  Future<void> goForward() => _ifOpen(() => _turn(forward: true));

  @override
  Future<void> goBackward() => _ifOpen(() => _turn(forward: false));

  /// A paginated PDF jumps to the page, which the engine shows without a
  /// slide of its own; otherwise the engine turns (and reports the ends of
  /// the book).
  Future<void> _turn({required bool forward}) async {
    final turns = _pdfTurns;
    final page = _pdfPaginated ? turns?.turn(forward: forward) : null;
    if (turns == null || page == null) {
      return forward ? _readium.goForward() : _readium.goBackward();
    }
    await _readium.goToProgression(pdfProgressionForPage(page, turns.pages));
  }

  @override
  Future<bool> goToTocEntry(TocEntry entry) async {
    final publication = _publication;
    if (publication == null || entry.index >= _toc.length) return false;
    _pdfTurns?.movedElsewhere();
    try {
      return await _readium.goByLink(_toc[entry.index], publication);
    } on ReadiumException {
      return false;
    }
  }

  @override
  Future<bool> applyAppearance(ReaderAppearance appearance) async {
    final format = _format;
    if (format == null) return false;
    try {
      switch (format) {
        case PublicationFormat.epub:
          final preferences = epubPreferencesFrom(appearance);
          await _readium.setEPUBPreferences(preferences);
          // Also the default, so a reload keeps it.
          _readium.setDefaultPreferences(preferences);
        case PublicationFormat.pdf:
          _pdfPaginated =
              appearance.preferences.pdfLayout == PageLayout.paginated;
          // setPDFPreferences replaces the whole set (spike finding 4); the
          // mapping always sends every field.
          final preferences = pdfPreferencesFrom(appearance);
          await _readium.setPDFPreferences(preferences);
          _readium.setDefaultPDFPreferences(preferences);
      }
      return true;
    } on ReadiumException {
      return false;
    }
  }

  @override
  Future<bool> goToLocator(LocatorEnvelope locator) async {
    final target = Locator.fromJson(locator.locator);
    if (_publication == null || target == null) return false;
    _pdfTurns?.movedElsewhere();
    try {
      return await _readium.goToLocator(target);
    } on ReadiumException {
      return false;
    }
  }

  @override
  bool get supportsProgressionJump => switch (_format) {
    PublicationFormat.epub =>
      _epubProgression?.resourceCount == _publication?.readingOrder.length,
    PublicationFormat.pdf => (pageCount ?? 0) > 0,
    null => false,
  };

  @override
  int? get pageCount => _format == PublicationFormat.pdf
      ? _publication?.metadata.numberOfPages
      : null;

  /// From the app's own map of Readium's positions, used only when it
  /// matches the publication (as for [supportsProgressionJump]).
  @override
  int? get locationCount =>
      _format == PublicationFormat.epub && supportsProgressionJump
      ? _epubProgression?.total
      : null;

  @override
  Future<bool> goToProgression(double progression) async {
    final publication = _publication;
    if (publication == null || !supportsProgressionJump) return false;
    _pdfTurns?.movedElsewhere();
    try {
      switch (_format) {
        case PublicationFormat.pdf:
          // Sent as the progression of a whole page, which the Android PDF
          // navigator rounds back to that page.
          final pages = pageCount!;
          final page = pdfPageForProgression(progression, pages);
          return await _readium.goToProgression(
            pdfProgressionForPage(page, pages),
          );
        case PublicationFormat.epub:
          final target = _epubProgression!.resolve(progression);
          final link = publication.readingOrder[target.index];
          return await _readium.goToLocator(
            Locator(
              href: link.href,
              type: link.type ?? 'application/xhtml+xml',
              locations: Locations(progression: target.progression),
            ),
          );
        case null:
          return false;
      }
    } on ReadiumException {
      return false;
    }
  }

  static const _highlightGroup = 'thaal_highlights';
  static const _textActions = [
    SelectionAction(id: 'thaal_look_up', title: 'Look up'),
    SelectionAction(id: 'thaal_highlight', title: 'Highlight'),
    SelectionAction(id: 'thaal_note', title: 'Note'),
    SelectionAction(id: 'thaal_quote', title: 'Save quote'),
  ];

  /// Visible for tests.
  /// The app's event for [action] on a selection at [locator]: the
  /// sentence around it is found from the text the engine gives near it.
  /// Visible for testing.
  static ReaderTextActionEvent textActionEvent(
    ReaderTextAction action,
    Locator locator,
    String? selectedText,
  ) {
    final text = locator.text;
    return ReaderTextActionEvent(
      action: action,
      locator: LocatorEnvelope(
        format: PublicationFormat.epub,
        locator: locator.toJson(),
      ),
      selectedText: selectedText ?? text?.highlight,
      sentence: sentenceAround(
        before: text?.before,
        selected: text?.highlight ?? selectedText,
        after: text?.after,
      ),
    );
  }

  static ReaderTextAction? textActionFor(String actionId) => switch (actionId) {
    'thaal_look_up' => ReaderTextAction.lookUp,
    'thaal_highlight' => ReaderTextAction.highlight,
    'thaal_note' => ReaderTextAction.note,
    'thaal_quote' => ReaderTextAction.quote,
    _ => null,
  };

  @override
  // Readium's Android PDF engine (Pdfium adapter, toolkit 3.4.0) only acts
  // on fit width; "whole page" is passed through and ignored, so pages are
  // always fitted to the width. Not yet verified on iOS (on hold).
  bool get supportsPdfPageFit => false;

  @override
  bool get supportsHighlights =>
      _publication != null && _format == PublicationFormat.epub;

  @override
  Future<bool> showHighlights(List<ReaderHighlight> highlights) async {
    if (!supportsHighlights) return false;
    try {
      await _readium.applyDecorations(
        _highlightGroup,
        decorationsFrom(highlights),
      );
      return true;
    } on Exception {
      return false;
    }
  }

  static const _searchGroup = 'thaal_search';

  @override
  bool get supportsSearch =>
      _publication != null && _format == PublicationFormat.epub;

  @override
  Future<List<ReaderSearchResult>> search(String query) async {
    if (!supportsSearch) {
      throw const ReaderFailure(ReaderFailureKind.unsupported, code: 'search');
    }
    final generation = _generation;
    final List<TextSearchResult> found;
    try {
      found = await _readium.searchInPublication(query);
    } on ReadiumException catch (error) {
      throw mapReadiumError(error.error);
    }
    // A search that outlived its session would point into another book.
    if (generation != _generation) return const [];
    return [for (final result in found) ?searchResultFrom(result)];
  }

  /// Maps an engine search result, or returns null when it has no matched
  /// text to show. Visible for tests.
  static ReaderSearchResult? searchResultFrom(TextSearchResult result) {
    final text = result.locator.text;
    final match = _collapse(text?.highlight ?? '').trim();
    if (match.isEmpty) return null;
    final title = result.chapterTitle ?? result.locator.title;
    return ReaderSearchResult(
      locator: LocatorEnvelope(
        format: PublicationFormat.epub,
        locator: result.locator.toJson(),
      ),
      before: _collapse(text?.before ?? '').trimLeft(),
      match: match,
      after: _collapse(text?.after ?? '').trimRight(),
      chapterTitle: title == null || title.trim().isEmpty ? null : title.trim(),
    );
  }

  static final _whitespace = RegExp(r'\s+');
  static String _collapse(String text) => text.replaceAll(_whitespace, ' ');

  @override
  Future<bool> showSearchMatch(LocatorEnvelope? locator) async {
    if (!supportsSearch) return false;
    final target = locator == null ? null : Locator.fromJson(locator.locator);
    if (locator != null && target == null) return false;
    try {
      await _readium.applyDecorations(_searchGroup, [
        if (target != null)
          ReaderDecoration(
            id: 'search_match',
            locator: target,
            style: const ReaderDecorationStyle(
              style: DecorationStyle.underline,
              tint: ReadingPageColors.searchMatch,
            ),
          ),
      ]);
      return true;
    } on Exception {
      return false;
    }
  }

  /// Rebuilt from app records each time: the plugin's decoration JSON does
  /// not round-trip in 0.9.0 (spike finding 12). Visible for tests.
  static List<ReaderDecoration> decorationsFrom(
    List<ReaderHighlight> highlights,
  ) => [
    for (final highlight in highlights)
      if (Locator.fromJson(highlight.locator.locator) case final locator?)
        ReaderDecoration(
          id: highlight.id,
          locator: locator,
          style: ReaderDecorationStyle(
            style: DecorationStyle.highlight,
            tint: highlight.color.tint,
          ),
        ),
  ];

  /// Visible for tests. `fontSize` is a ratio in 0.9.0 (spike finding 5).
  ///
  /// Each call replaces the engine's EPUB preferences as a whole (Android
  /// `setPreferences` builds a fresh set), so a null field means "the
  /// publication's own value". Readium applies `textAlign` only while
  /// publisher styles are off, so a forced alignment turns them off and
  /// "original" turns them back on.
  static EPUBPreferences epubPreferencesFrom(ReaderAppearance appearance) {
    final preferences = appearance.preferences;
    final alignment = preferences.textAlignment;
    return EPUBPreferences(
      fontSize: preferences.fontScale,
      scroll: preferences.epubLayout == PageLayout.scroll,
      backgroundColor: appearance.background,
      textColor: appearance.foreground,
      pageMargins: preferences.pageMargins,
      publisherStyles: alignment == TextAlignment.original,
      textAlign: switch (alignment) {
        TextAlignment.original => null,
        TextAlignment.start => TextAlign.start,
        TextAlignment.justify => TextAlign.justify,
      },
      // Generic CSS families resolve to the device's own fonts.
      fontFamily: switch (preferences.fontFace) {
        FontFace.original => null,
        FontFace.serif => 'serif',
        FontFace.sansSerif => 'sans-serif',
      },
    );
  }

  /// Visible for tests.
  static PDFPreferences pdfPreferencesFrom(ReaderAppearance appearance) {
    final preferences = appearance.preferences;
    return PDFPreferences(
      layout: switch (preferences.pdfLayout) {
        PageLayout.paginated => PDFLayout.paginated,
        PageLayout.scroll => PDFLayout.scrollVertical,
      },
      fit: switch (preferences.pdfFit) {
        PdfPageFit.width => PDFFit.width,
        PdfPageFit.page => PDFFit.page,
      },
    );
  }

  @override
  Future<void> close() => _serial(_close);

  Future<void> _close() async {
    _generation++;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    if (_publication == null) return;
    _publication = null;
    _format = null;
    _toc = const [];
    _epubProgression = null;
    _pdfTurns = null;
    await _closeQuietly();
  }

  Future<void> _closeQuietly() async {
    try {
      await _readium.closePublication();
    } on Object {
      // The next open replaces the engine's publication anyway.
    }
  }

  Future<void> _ifOpen(Future<void> Function() command) async {
    if (_publication == null) return;
    try {
      await command();
    } on ReadiumException {
      // A failed page turn leaves the reader where it was.
    }
  }

  /// Maps an engine locator to an app position. Visible for tests.
  static ReaderPosition positionFrom(
    Locator locator,
    PublicationFormat format,
  ) {
    final locations = locator.locations;
    final total = locations?.totalProgression ?? locations?.progression;
    final page = locations?.position;
    return ReaderPosition(
      locator: LocatorEnvelope(format: format, locator: locator.toJson()),
      progression: total == null || total.isNaN ? null : total.clamp(0.0, 1.0),
      // In PDF locators `position` is the page number (spike finding).
      pageNumber: format == PublicationFormat.pdf && page != null && page > 0
          ? page
          : null,
      location: format == PublicationFormat.epub && page != null && page > 0
          ? page
          : null,
      chapterTitle: locator.title,
    );
  }

  /// Maps engine errors to app failures without their messages, which can
  /// be technical or contain paths. Visible for tests.
  static ReaderFailure mapReadiumError(ReadiumError error) {
    final code = error.codeEnum;
    final kind = switch (code) {
      ReadiumErrorCode.readingError ||
      ReadiumErrorCode.resourceReadError ||
      ReadiumErrorCode.notFound => ReaderFailureKind.unreadable,
      ReadiumErrorCode.formatNotSupported ||
      ReadiumErrorCode.unsupportedScheme ||
      ReadiumErrorCode.forbidden ||
      ReadiumErrorCode.incorrectCredentials => ReaderFailureKind.unsupported,
      _ => ReaderFailureKind.engine,
    };
    return ReaderFailure(kind, code: code.name);
  }
}

/// [LocatorInterpreter] for Readium locators.
class ReadiumLocatorInterpreter implements LocatorInterpreter {
  const ReadiumLocatorInterpreter();

  /// EPUB progression within a resource is a float; positions this close
  /// are treated as the same page.
  static const double _sameProgressionTolerance = 0.001;

  @override
  ReaderPosition describe(LocatorEnvelope locator) {
    final parsed = Locator.fromJson(locator.locator);
    if (parsed == null) return ReaderPosition(locator: locator);
    return ReadiumPublicationReader.positionFrom(parsed, locator.format);
  }

  @override
  bool isSameLocation(LocatorEnvelope a, LocatorEnvelope b) {
    if (a.format != b.format) return false;
    final first = Locator.fromJson(a.locator);
    final second = Locator.fromJson(b.locator);
    if (first == null || second == null || first.href != second.href) {
      return false;
    }
    final locationsA = first.locations;
    final locationsB = second.locations;
    if (a.format == PublicationFormat.pdf) {
      return locationsA?.position == locationsB?.position;
    }
    final progressionA = locationsA?.progression;
    final progressionB = locationsB?.progression;
    if (progressionA == null || progressionB == null) {
      return progressionA == progressionB;
    }
    return (progressionA - progressionB).abs() <= _sameProgressionTolerance;
  }
}

import 'dart:async';
import 'dart:io';

import '../../core/errors/app_errors.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/managed_path.dart';
import '../../domain/entities/pdf_page_region.dart';
import '../../domain/entities/pdf_page_text.dart';
import '../../domain/services/pdf_book_crop.dart';
import '../../domain/services/pdf_ink_bounds.dart';
import '../../domain/services/pdf_page_renderer.dart';
import '../../domain/services/pdf_sentence_around.dart';
import '../storage/library_storage.dart';

/// Pages of the PDF being read, drawn by the app (not the engine) for page
/// turns, the page overview and, when [cropMargins] is set, the page shown
/// with its blank margins cropped away. Each page is drawn once and kept
/// until [close], which also closes the PDF.
class PdfReadingPages {
  PdfReadingPages({
    required this._storage,
    required this._session,
    required this._area,
    required this._width,
    required this.cropMargins,
    required this._logger,
  });

  /// Width of the small grey pages the margins are found on: enough to
  /// place them within half a percent of the page.
  static const grayWidth = 240;

  final LibraryStorage _storage;
  final PdfDrawingSession _session;
  final ManagedPath _area;
  final int _width;
  final AppLogger _logger;
  final Map<int, Future<File>> _drawn = {};

  /// The part of each page drawn by [page], once known.
  final Map<int, Future<PdfPageRegion>> _regions = {};

  /// The last drawing of [drawPart], deleted when the next one is made.
  File? _part;
  int _parts = 0;

  /// The whole text of each page asked for by [sentenceAround].
  final Map<int, Future<String>> _texts = {};

  /// Printed parts of the pages looked at so far (null: blank page).
  final Map<int, PdfPageRegion?> _ink = {};
  Future<PdfBookCrop?>? _crop;
  bool _closed = false;

  /// Whether pages are drawn cropped to their printed part.
  final bool cropMargins;

  int get pageCount => _session.pageCount;

  /// Whether the pages' text can be selected ([selectText]).
  bool get supportsText => _session.supportsText;

  /// The part of page [pageIndex] that its drawing ([page]) shows.
  Future<PdfPageRegion> drawnRegion(int pageIndex) {
    if (_closed) throw StateError('pages are closed');
    RangeError.checkValueInInterval(pageIndex, 0, pageCount - 1, 'pageIndex');
    return _drawnRegion(pageIndex);
  }

  /// The text of page [pageIndex] from [start] to [stop] (fractions of the
  /// whole page), as [PdfDrawingSession.selectText]. Throws [CoverError]
  /// when it cannot be read.
  Future<PdfTextSelection?> selectText(
    int pageIndex,
    PdfPagePoint start,
    PdfPagePoint stop,
  ) {
    if (_closed) throw StateError('pages are closed');
    return _session.selectText(pageIndex, start, stop);
  }

  /// The sentence around [selection] on page [pageIndex], or null when it
  /// cannot be found (READER_ENGINE_SPECIFICATION.md §11.7). Throws
  /// [CoverError] when the page's text cannot be read.
  Future<String?> sentenceAround(
    int pageIndex,
    PdfTextSelection selection,
  ) async {
    if (_closed) throw StateError('pages are closed');
    final first = selection.boxes.firstOrNull;
    if (first == null) return null;
    final text = await _textOf(pageIndex);
    // Selected from the page's start to the middle of the selection's
    // first box: its length says where the selection is in the text.
    final before = await _session.selectText(
      pageIndex,
      null,
      PdfPagePoint(
        ((first.left + first.right) / 2).clamp(0, 1),
        ((first.top + first.bottom) / 2).clamp(0, 1),
      ),
    );
    if (before == null) return null;
    return pdfSentenceAround(
      pageText: text,
      selected: selection.text,
      near: before.text.length,
    );
  }

  Future<String> _textOf(int pageIndex) {
    final known = _texts[pageIndex];
    if (known != null) return known;
    final reading = _session
        .pageText(pageIndex)
        .then((runs) => runs.map((run) => run.text).join());
    _texts[pageIndex] = reading;
    reading.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_texts[pageIndex], reading)) _texts.remove(pageIndex);
      },
    );
    return reading;
  }

  /// The drawn image of page [pageIndex] (0-based): cropped when
  /// [cropMargins] is set and the book's margins are worth cropping, the
  /// whole page otherwise.
  Future<File> page(int pageIndex) {
    if (_closed) throw StateError('pages are closed');
    RangeError.checkValueInInterval(pageIndex, 0, pageCount - 1, 'pageIndex');
    final cached = _drawn[pageIndex];
    if (cached != null) return cached;
    final drawing = _draw(pageIndex);
    _drawn[pageIndex] = drawing;
    // A page that failed is drawn again next time it is asked for.
    drawing.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_drawn[pageIndex], drawing)) _drawn.remove(pageIndex);
      },
    );
    return drawing;
  }

  Future<File> _draw(int pageIndex) async {
    final region = await _drawnRegion(pageIndex);
    final output = _storage.file(
      _storage.stagedFile(_area, 'page-$pageIndex.png'),
    );
    await _session.drawPage(
      pageIndex,
      output.path,
      width: _width,
      region: region,
    );
    return output;
  }

  /// Draws [part] of page [pageIndex] as drawn by [page] (fractions of that
  /// drawing), [width] pixels wide: the part of a zoomed-in page on screen,
  /// at the screen's own sharpness. Replaces the previous part's file.
  Future<File> drawPart(
    int pageIndex,
    PdfPageRegion part, {
    required int width,
  }) async {
    if (_closed) throw StateError('pages are closed');
    RangeError.checkValueInInterval(pageIndex, 0, pageCount - 1, 'pageIndex');
    final drawn = await _drawnRegion(pageIndex);
    final region = PdfPageRegion(
      drawn.left + part.left * drawn.width,
      drawn.top + part.top * drawn.height,
      drawn.left + part.right * drawn.width,
      drawn.top + part.bottom * drawn.height,
    );
    // A new name each time, so an image cached for an older part is never
    // shown for this one.
    final output = _storage.file(
      _storage.stagedFile(_area, 'part-${_parts++}.png'),
    );
    await _session.drawPage(
      pageIndex,
      output.path,
      width: width,
      region: region,
    );
    final previous = _part;
    _part = output;
    if (previous != null) {
      try {
        await previous.delete();
      } on FileSystemException {
        // Removed with the staging area on close.
      }
    }
    return output;
  }

  Future<PdfPageRegion> _drawnRegion(int pageIndex) {
    if (!cropMargins) return Future.value(PdfPageRegion.whole);
    final known = _regions[pageIndex];
    if (known != null) return known;
    final finding = _regionOf(pageIndex);
    _regions[pageIndex] = finding;
    finding.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_regions[pageIndex], finding)) {
          _regions.remove(pageIndex);
        }
      },
    );
    return finding;
  }

  Future<PdfPageRegion> _regionOf(int pageIndex) async {
    final crop = await (_crop ??= _findCrop());
    if (crop == null) return PdfPageRegion.whole;
    try {
      return crop.forPage(pageIndex, inkBounds: await _inkOf(pageIndex));
    } on CoverError {
      // Its print is unknown, so none of it is risked.
      return PdfPageRegion.whole;
    }
  }

  /// The book's crop, from its sample pages. Null when it is not worth
  /// cropping, or the pages could not be looked at.
  Future<PdfBookCrop?> _findCrop() async {
    final watch = Stopwatch()..start();
    final samples = pdfCropSamplePages(pageCount);
    final found = <int, PdfPageRegion?>{};
    for (final index in samples) {
      if (_closed) return null;
      try {
        found[index] = await _inkOf(index);
      } on CoverError catch (error) {
        // A page that cannot be drawn is left out of the sample.
        _logger.warning('reader.pdf_crop_sample_failed', error: error);
      }
    }
    final crop = PdfBookCrop.fromSamples(found);
    _logger.debug(
      'reader.pdf_crop',
      fields: {
        'samples': found.length,
        'cropped': crop != null,
        'ms': watch.elapsedMilliseconds,
      },
    );
    return crop;
  }

  /// The printed part of page [pageIndex], or null when it is blank or
  /// cannot be looked at (then its book crop is used as it is).
  Future<PdfPageRegion?> _inkOf(int pageIndex) async {
    if (_ink.containsKey(pageIndex)) return _ink[pageIndex];
    final gray = await _session.grayPage(pageIndex, width: grayWidth);
    return _ink[pageIndex] = pdfInkBounds(gray);
  }

  /// Closes the PDF and deletes the drawn pages, once those still being
  /// drawn have finished. Safe to call more than once.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await Future.wait([
      for (final drawing in _drawn.values)
        drawing.then<void>((_) {}, onError: (Object _) {}),
    ]);
    await _session.close();
    try {
      await _storage.discardStagingArea(_area);
    } on StorageError catch (error) {
      // Startup staging cleanup removes anything left behind.
      _logger.warning('reader.pdf_pages_cleanup_deferred', error: error);
    }
  }
}

// Phase 5 check of Android's PDF text tools (IMPLEMENTATION_PLAN.md,
// "Quotes, vocabulary and dictionary"). Not part of the app: a separate
// entry point built into a debug APK with the app's package name, so it
// can read the library's PDFs, then installed with `adb install -r`
// (never uninstalling, so the library stays):
//
//   flutter build apk --debug -t tool/pdf_text_probe.dart
//
// It measures every PDF in the library and logs only numbers ("pdf_text
// ..." lines in logcat): never titles, paths or text. With
// `--dart-define=PROBE_DRAW=true` (emulator test PDFs only) it also draws
// the text boxes over drawn pages into the app's cache folder, and logs
// the start of each page's text to check its reading order.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/entities/pdf_page_text.dart';
import 'package:thaal/domain/services/pdf_book_crop.dart';
import 'package:thaal/domain/services/pdf_page_renderer.dart';
import 'package:thaal/services/platform/android_pdf_page_renderer.dart';

const _draw = bool.fromEnvironment('PROBE_DRAW');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final status = ValueNotifier('Measuring PDF text…');
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: ValueListenableBuilder(
            valueListenable: status,
            builder: (_, text, _) => Text(text),
          ),
        ),
      ),
    ),
  );
  unawaited(
    _probe().then(
      (_) => status.value = 'Done',
      onError: (Object error) {
        debugPrint('pdf_text failed ${error.runtimeType} $error');
        status.value = 'Failed';
      },
    ),
  );
}

void _log(String line) => debugPrint('pdf_text $line');

Future<void> _probe() async {
  final support = await getApplicationSupportDirectory();
  final books = Directory(p.join(support.path, 'library', 'books'));
  final pdfs = [
    if (books.existsSync())
      for (final dir in books.listSync().whereType<Directory>())
        if (File(p.join(dir.path, 'publication.pdf')) case final file
            when file.existsSync())
          file,
  ];
  _log('start pdfs=${pdfs.length} draw=$_draw');
  final out = await getTemporaryDirectory();
  for (final (number, pdf) in pdfs.indexed) {
    await _probeBook(number, pdf, out);
  }
  _log('end');
}

Future<void> _probeBook(int number, File pdf, Directory out) async {
  final PdfDrawingSession session;
  final open = Stopwatch()..start();
  try {
    session = await const AndroidPdfPageRenderer().openSession(pdf.path);
  } on Object catch (error) {
    _log('book=$number open_failed=${error.runtimeType}');
    return;
  }
  _log(
    'book=$number pages=${session.pageCount} '
    'supported=${session.supportsText} open_ms=${open.elapsedMilliseconds}',
  );
  try {
    if (!session.supportsText) return;
    final pages = {0, ...pdfCropSamplePages(session.pageCount)}.toList()
      ..sort();
    var drawn = false;
    for (final page in pages) {
      final hasText = await _probePage(number, session, page);
      if (_draw && hasText && !drawn) {
        drawn = true;
        await _drawBoxes(number, session, page, out);
      }
    }
  } finally {
    await session.close();
  }
}

/// Logs one page's numbers; true when it has text.
Future<bool> _probePage(int book, PdfDrawingSession session, int page) async {
  final watch = Stopwatch()..start();
  final List<PdfPageTextRun> runs;
  try {
    runs = await session.pageText(page);
  } on Object catch (error) {
    _log('book=$book page=$page text_failed=${error.runtimeType}');
    return false;
  }
  final textMs = watch.elapsedMilliseconds;
  final chars = runs.fold(0, (sum, run) => sum + run.text.length);
  final boxes = [for (final run in runs) ...run.boxes];
  final withoutBoxes = runs.where((run) => run.boxes.isEmpty).length;
  // Reading order: each run starts below the previous one's top, or on the
  // same line to its right.
  var ordered = 0;
  for (var i = 1; i < runs.length; i++) {
    final before = runs[i - 1].boxes.firstOrNull;
    final now = runs[i].boxes.firstOrNull;
    if (before == null || now == null) continue;
    final sameLine = (now.top - before.top).abs() < before.height / 2;
    if (sameLine ? now.left >= before.left : now.top > before.top) ordered++;
  }
  final orderedShare = runs.length < 2 ? 1.0 : ordered / (runs.length - 1);
  final textLine =
      'book=$book page=$page runs=${runs.length} chars=$chars '
      'boxes=${boxes.length} runs_without_boxes=$withoutBoxes '
      'ordered=${orderedShare.toStringAsFixed(2)} text_ms=$textMs';
  if (runs.isEmpty) {
    _log('$textLine scanned_or_empty=true');
    return false;
  }
  if (boxes.isEmpty) {
    await _probeSelectionOnly(
      book,
      session,
      page,
      textLine,
      runs.map((run) => run.text).join(),
    );
    return true;
  }

  // A long press on the middle of a word.
  final target = runs
      .expand((run) => run.boxes)
      .firstWhere((box) => box.width > 0.01, orElse: () => boxes.first);
  final centre = PdfPagePoint(
    (target.left + target.right) / 2,
    (target.top + target.bottom) / 2,
  );
  watch.reset();
  final word = await session.selectText(page, centre, centre);
  final wordMs = watch.elapsedMilliseconds;
  final wordText = word?.text ?? '';
  final wordBox = word?.boxes.firstOrNull;
  final underFinger =
      wordBox != null &&
      wordBox.left <= centre.x &&
      centre.x <= wordBox.right &&
      wordBox.top <= centre.y &&
      centre.y <= wordBox.bottom;

  // A drag across several lines.
  final last = boxes[(boxes.length - 1).clamp(0, 30)];
  watch.reset();
  final drag = await session.selectText(
    page,
    PdfPagePoint(target.left, (target.top + target.bottom) / 2),
    PdfPagePoint(last.right, (last.top + last.bottom) / 2),
  );
  final dragMs = watch.elapsedMilliseconds;

  _log(
    '$textLine word_chars=${wordText.length} '
    'word_has_space=${wordText.trim().contains(RegExp(r'\s'))} '
    'word_boxes=${word?.boxes.length ?? 0} under_finger=$underFinger '
    'word_ms=$wordMs drag_chars=${drag?.text.length ?? 0} '
    'drag_boxes=${drag?.boxes.length ?? 0} drag_ms=$dragMs',
  );
  if (_draw) {
    final start = runs.take(6).map((run) => run.text).join(' | ');
    _log(
      'book=$book page=$page sample="${start.substring(0, start.length.clamp(0, 160))}" '
      'word="$wordText"',
    );
  }
  return true;
}

/// Draws page [page] whole, cropped and as a zoomed part, each with the
/// text boxes over it, into [out].
Future<void> _drawBoxes(
  int book,
  PdfDrawingSession session,
  int page,
  Directory out,
) async {
  final runs = await session.pageText(page);
  var boxes = [for (final run in runs) ...run.boxes];
  if (boxes.isEmpty) {
    final all = await session.selectText(
      page,
      const PdfPagePoint(0.02, 0.02),
      const PdfPagePoint(0.98, 0.98),
    );
    boxes = all?.boxes ?? const [];
  }
  PdfTextSelection? word;
  for (var row = 1; row < 20 && word == null; row++) {
    final point = PdfPagePoint(0.3, row / 20);
    word = await session.selectText(page, point, point);
  }
  final centre = word?.boxes.firstOrNull ?? boxes.firstOrNull;
  if (centre == null) return;
  final views = {
    'whole': PdfPageRegion.whole,
    'cropped': const PdfPageRegion(0.1, 0.08, 0.9, 0.92),
    'zoomed': PdfPageRegion(
      (centre.left - 0.05).clamp(0, 0.7),
      (centre.top - 0.03).clamp(0, 0.8),
      (centre.left - 0.05).clamp(0, 0.7) + 0.3,
      (centre.top - 0.03).clamp(0, 0.8) + 0.2,
    ),
  };
  for (final MapEntry(key: name, value: region) in views.entries) {
    final file = File(p.join(out.path, 'pdf-text-$book-$page-$name.png'));
    await session.drawPage(page, file.path, width: 1080, region: region);
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    final image = (await codec.getNextFrame()).image;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawImage(image, Offset.zero, Paint());
    final size = Size(image.width.toDouble(), image.height.toDouble());
    void mark(PdfPageRegion box, Color color, double width) {
      final onImage = pdfBoxWithin(box, region);
      if (onImage == null) return;
      canvas.drawRect(
        Rect.fromLTRB(
          onImage.left * size.width,
          onImage.top * size.height,
          onImage.right * size.width,
          onImage.bottom * size.height,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
    }

    for (final box in boxes) {
      mark(box, const Color(0xCCFF0000), 1);
    }
    for (final box in word?.boxes ?? const <PdfPageRegion>[]) {
      mark(box, const Color(0xFF0066FF), 3);
    }
    final marked = await recorder.endRecording().toImage(
      image.width,
      image.height,
    );
    final png = await marked.toByteData(format: ui.ImageByteFormat.png);
    await file.writeAsBytes(png!.buffer.asUint8List());
    _log('drew $name ${file.path}');
  }
}

/// The page text came without positions: tries selection alone, at points
/// down the middle of the page, and as a drag over the whole page.
Future<void> _probeSelectionOnly(
  int book,
  PdfDrawingSession session,
  int page,
  String textLine,
  String pageText,
) async {
  final watch = Stopwatch()..start();
  final all = await session.selectText(
    page,
    const PdfPagePoint(0.02, 0.02),
    const PdfPagePoint(0.98, 0.98),
  );
  final allMs = watch.elapsedMilliseconds;
  var hits = 0;
  var hitsUnder = 0;
  var hitsWithSpace = 0;
  var hitChars = 0;
  var slowest = 0;
  String? firstWord;
  // Selecting from the page's start to the point under the word: the start
  // of the page text, ending on a letter of the word (ends_only: the start
  // of the page text, but not on the word).
  var prefixMatches = 0;
  var prefixEndsOnly = 0;
  var prefixWrong = 0;
  var prefixNone = 0;
  var prefixSlowest = 0;
  // For ends_only: how many characters lie between that letter and the
  // nearest copy of the word in the page text.
  var near1 = 0;
  var near5 = 0;
  var near40 = 0;
  var nearFar = 0;
  var nearMissing = 0;
  for (var row = 1; row < 20; row++) {
    for (final x in const [0.3, 0.5, 0.7]) {
      final point = PdfPagePoint(x, row / 20);
      watch.reset();
      final word = await session.selectText(page, point, point);
      if (watch.elapsedMilliseconds > slowest) {
        slowest = watch.elapsedMilliseconds;
      }
      if (word == null) continue;
      hits++;
      hitChars += word.text.length;
      firstWord ??= word.text;
      watch.reset();
      // Aimed at the middle of the word's first box, not the touch point,
      // which may lie between lines.
      final aim = switch (word.boxes.firstOrNull) {
        final box? => PdfPagePoint(
          (box.left + box.right) / 2,
          (box.top + box.bottom) / 2,
        ),
        null => point,
      };
      final prefix = await session.selectText(page, null, aim);
      if (watch.elapsedMilliseconds > prefixSlowest) {
        prefixSlowest = watch.elapsedMilliseconds;
      }
      if (prefix == null) {
        prefixNone++;
      } else if (pageText.startsWith(prefix.text) &&
          _wordCovers(pageText, word.text, prefix.text.length - 1)) {
        prefixMatches++;
      } else if (pageText.startsWith(prefix.text)) {
        prefixEndsOnly++;
        final gap = _nearestGap(pageText, word.text, prefix.text.length - 1);
        if (gap == null) {
          nearMissing++;
        } else if (gap <= 1) {
          near1++;
        } else if (gap <= 5) {
          near5++;
        } else if (gap <= 40) {
          near40++;
        } else {
          nearFar++;
        }
      } else {
        prefixWrong++;
        if (_draw && prefixWrong == 1) {
          String ends(String text) =>
              text.substring((text.length - 50).clamp(0, text.length));
          _log(
            'book=$book page=$page prefix_len=${prefix.text.length} '
            'page_len=${pageText.length} word="${word.text}" '
            'prefix_start="${prefix.text.substring(0, prefix.text.length.clamp(0, 50))}" '
            'prefix_end="${ends(prefix.text)}" '
            'page_start="${pageText.substring(0, pageText.length.clamp(0, 50))}"',
          );
        }
      }
      if (word.text.trim().contains(RegExp(r'\s'))) hitsWithSpace++;
      if (word.boxes.any(
        (box) =>
            box.left - 0.005 <= point.x &&
            point.x <= box.right + 0.005 &&
            box.top - 0.005 <= point.y &&
            point.y <= box.bottom + 0.005,
      )) {
        hitsUnder++;
      }
    }
  }
  _log(
    '$textLine selection_only=true all_chars=${all?.text.length ?? 0} '
    'all_boxes=${all?.boxes.length ?? 0} all_ms=$allMs '
    'word_hits=$hits/57 hits_under_finger=$hitsUnder '
    'hits_with_space=$hitsWithSpace avg_word_chars='
    '${hits == 0 ? 0 : (hitChars / hits).toStringAsFixed(1)} '
    'slowest_word_ms=$slowest prefix_matches=$prefixMatches '
    'prefix_ends_only=$prefixEndsOnly prefix_wrong=$prefixWrong '
    'prefix_none=$prefixNone prefix_slowest_ms=$prefixSlowest '
    'gap1=$near1 gap5=$near5 gap40=$near40 gap_far=$nearFar '
    'word_not_in_page=$nearMissing',
  );
  if (_draw) {
    _log('book=$book page=$page first_word="${firstWord ?? ''}"');
  }
}

/// Whether [word] appears in [text] covering character [at].
bool _wordCovers(String text, String word, int at) {
  if (word.isEmpty || at < 0) return false;
  final from = (at - word.length + 1).clamp(0, text.length);
  final found = text.indexOf(word, from);
  return found >= 0 && found <= at;
}

/// Characters between [at] and the nearest copy of [word] in [text]; null
/// when [word] is not in [text].
int? _nearestGap(String text, String word, int at) {
  int? best;
  for (
    var found = text.indexOf(word);
    found >= 0;
    found = text.indexOf(word, found + 1)
  ) {
    final end = found + word.length - 1;
    final gap = at < found ? found - at : (at > end ? at - end : 0);
    if (best == null || gap < best) best = gap;
  }
  return best;
}

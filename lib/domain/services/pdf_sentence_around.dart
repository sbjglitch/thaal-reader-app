import 'sentence_around.dart';

/// The sentence containing [selected] on a PDF page whose whole text is
/// [pageText], or null when [selected] is not in it.
///
/// Android gives no character positions with a selection, so [near] says
/// where it is: the length of the text selected from the page's start to
/// the middle of the selection's first box. That ends on a letter of the
/// selection in nearly every case (99% on the checked PDFs) and within a
/// few letters otherwise, so the copy of [selected] nearest it is taken.
///
/// [context] characters on either side are looked at for the sentence's
/// ends, as [sentenceAround] does with a reader engine's selection.
String? pdfSentenceAround({
  required String pageText,
  required String selected,
  required int near,
  int context = 300,
}) {
  if (selected.trim().isEmpty) return null;
  final at = near - 1;
  int? best;
  int? bestGap;
  for (
    var found = pageText.indexOf(selected);
    found >= 0;
    found = pageText.indexOf(selected, found + 1)
  ) {
    final end = found + selected.length - 1;
    final gap = at < found ? found - at : (at > end ? at - end : 0);
    if (bestGap == null || gap < bestGap) {
      best = found;
      bestGap = gap;
    }
    if (found > at) break;
  }
  if (best == null) return null;
  final stop = best + selected.length;
  return sentenceAround(
    before: pageText.substring((best - context).clamp(0, best), best),
    selected: selected,
    after: pageText.substring(
      stop,
      (stop + context).clamp(stop, pageText.length),
    ),
  );
}

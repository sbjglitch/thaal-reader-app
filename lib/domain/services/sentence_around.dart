/// The sentence containing [selected], from the text just [before] and
/// [after] it, as a reader engine gives it with a selection: cut at the
/// nearest sentence ends (. ! ? … and line breaks) on either side, spaces
/// collapsed. Null when there is no selected text.
///
/// The context is limited, so a very long sentence may be cut where the
/// context ends; it is then marked with "…".
String? sentenceAround({
  String? before,
  required String? selected,
  String? after,
}) {
  final middle = selected?.trim() ?? '';
  if (middle.isEmpty) return null;
  final ends = RegExp(r'[.!?…]+["”’)\]]*\s|\n');

  var start = before ?? '';
  final lastEnd = ends.allMatches(start).lastOrNull;
  final cutBefore = lastEnd == null && start.isNotEmpty;
  if (lastEnd != null) start = start.substring(lastEnd.end);

  var end = after ?? '';
  final firstEnd = RegExp(r'[.!?…]+["”’)\]]*(?=\s|$)|\n').firstMatch(end);
  final cutAfter = firstEnd == null && end.trim().isNotEmpty;
  if (firstEnd != null) end = end.substring(0, firstEnd.end);

  // A selection that itself ends a sentence needs nothing after it.
  if (RegExp(r'[.!?…]["”’)\]]*$').hasMatch(middle) &&
      (after == null || after.startsWith(RegExp(r'\s')))) {
    end = '';
  }
  final joined = '$start${selected!}$end'
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return '${cutBefore ? '…' : ''}$joined${cutAfter ? '…' : ''}';
}

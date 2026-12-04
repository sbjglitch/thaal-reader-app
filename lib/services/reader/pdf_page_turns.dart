/// Works out where a PDF page turn goes, for turning by jumping to the page
/// instead of the engine's animated turn (READER_ENGINE_SPECIFICATION.md
/// §13.2). A jump plays no slide of its own, so the engine view is not
/// redrawn under the app's turn animation.
///
/// The engine may report the page turned from again after the new one
/// (seen on Android: the new page, the old one, the new one), so for
/// [settle] after a jump the page asked for is what the next turn counts
/// from, and reports of other pages are not believed.
class PdfPageTurns {
  PdfPageTurns(this.pages, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// How long after a jump only the page asked for is believed.
  static const settle = Duration(seconds: 1);

  /// The publication's page count.
  final int pages;
  final DateTime Function() _now;

  int? _shown;
  int? _asked;
  DateTime? _askedAt;

  /// The page a turn counts from, if known.
  int? get current {
    final at = _askedAt;
    if (at != null && _now().difference(at) >= settle) {
      _asked = null;
      _askedAt = null;
    }
    return _asked ?? _shown;
  }

  /// The engine reported one-based [page].
  void reported(int page) {
    final asked = _asked;
    final at = _askedAt;
    if (asked != null && at != null) {
      if (_now().difference(at) < settle) {
        if (page == asked) _shown = page;
        return;
      }
      _asked = null;
      _askedAt = null;
    }
    _shown = page;
  }

  /// The page to jump to for a turn forward (or back), and remembers it as
  /// asked for; null when the turn is not a jump: the page is not known, or
  /// it would go past the first or last page (the engine's own turn then
  /// reports the end).
  int? turn({required bool forward}) {
    final from = current;
    if (from == null) return null;
    final to = from + (forward ? 1 : -1);
    if (to < 1 || to > pages) return null;
    _asked = to;
    _askedAt = _now();
    return to;
  }

  /// The reader was sent somewhere other than by a turn (a jump to a
  /// place, the contents); count from the next report.
  void movedElsewhere() {
    _asked = null;
    _askedAt = null;
  }
}

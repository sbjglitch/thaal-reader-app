import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_color_tokens.dart';
import '../../../domain/entities/pdf_page_region.dart';
import '../../../domain/entities/pdf_page_text.dart';

/// Text selection on a PDF page drawn by the app (UI/UX spec, PDF
/// selection; READER_ENGINE_SPECIFICATION.md §11.7).
///
/// A long press selects the word under the finger; moving the finger before
/// lifting it, or dragging either handle, extends the selection a word at a
/// time. The selection's menu offers Look up, Save quote and Copy. A tap
/// anywhere else on the page clears it. While a selection is shown,
/// [selecting] is true, so the page does not turn under the handles.
///
/// Laid over the page in the same coordinates as its drawing, which lies at
/// [page]; when the page is zoomed in, this layer is transformed with it,
/// and [zoom] keeps the handles their normal size.
class PdfTextSelectionLayer extends StatefulWidget {
  const PdfTextSelectionLayer({
    super.key,
    required this.page,
    required this.drawn,
    required this.select,
    required this.selecting,
    required this.onLookUp,
    required this.onQuote,
    required this.onCopied,
    this.zoom = 1,
  });

  /// Where the page's drawing lies in this layer.
  final Rect page;

  /// The part of the PDF page the drawing shows.
  final PdfPageRegion drawn;

  /// The text from start to stop (fractions of the whole PDF page), or null
  /// when there is none there or it cannot be read.
  final Future<PdfTextSelection?> Function(
    PdfPagePoint start,
    PdfPagePoint stop,
  )
  select;

  final ValueNotifier<bool> selecting;
  final ValueChanged<PdfTextSelection> onLookUp;
  final ValueChanged<PdfTextSelection> onQuote;

  /// Told once the text is on the clipboard.
  final VoidCallback onCopied;

  /// How much the page is enlarged.
  final double zoom;

  /// Size of a handle's dot, and of the area around it that can be dragged.
  static const handleSize = 18.0;
  static const handleTouchSize = 44.0;

  @override
  State<PdfTextSelectionLayer> createState() => PdfTextSelectionLayerState();
}

enum _End { start, stop }

/// Visible for testing.
class PdfTextSelectionLayerState extends State<PdfTextSelectionLayer> {
  final _menu = ContextMenuController();
  PdfTextSelection? _selection;

  /// Where the selection starts and stops on the PDF page: within its
  /// first and last letters, so selecting again from them keeps whole
  /// words.
  PdfPagePoint? _start;
  PdfPagePoint? _stop;

  /// The end being moved, the latest point it was moved to and whether a
  /// selection for an earlier point is still being made.
  _End? _moving;
  PdfPagePoint? _pending;
  bool _busy = false;

  /// Counts selections, so an answer for a cleared one is dropped.
  int _generation = 0;

  /// The selected text, for tests.
  String? get selectedText => _selection?.text;

  @override
  void initState() {
    super.initState();
    widget.selecting.addListener(_onSelectingChanged);
  }

  /// The page-turn gestures end a selection on a tap too.
  void _onSelectingChanged() {
    if (!widget.selecting.value && _selection != null) _clear();
  }

  @override
  void didUpdateWidget(PdfTextSelectionLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selecting != widget.selecting) {
      oldWidget.selecting.removeListener(_onSelectingChanged);
      widget.selecting.addListener(_onSelectingChanged);
    }
    // The menu follows the selection when the page moves or is zoomed.
    if (_selection != null &&
        _moving == null &&
        (oldWidget.page != widget.page || oldWidget.zoom != widget.zoom)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selection != null && _moving == null) _showMenu();
      });
    }
  }

  @override
  void dispose() {
    widget.selecting.removeListener(_onSelectingChanged);
    _menu.remove();
    if (widget.selecting.value) {
      // Not while the tree is locked: the page-turn gestures listen.
      final selecting = widget.selecting;
      scheduleMicrotask(() => selecting.value = false);
    }
    super.dispose();
  }

  /// [local] (in this layer) as a point on the whole PDF page.
  PdfPagePoint _onPage(Offset local) {
    final page = widget.page;
    return pdfPointOnPage(
      PdfPagePoint(
        ((local.dx - page.left) / page.width).clamp(0, 1),
        ((local.dy - page.top) / page.height).clamp(0, 1),
      ),
      widget.drawn,
    );
  }

  /// [box] (on the whole PDF page) in this layer; null when the drawing
  /// does not show it.
  Rect? _rectOf(PdfPageRegion box) {
    final within = pdfBoxWithin(box, widget.drawn);
    if (within == null) return null;
    final page = widget.page;
    return Rect.fromLTRB(
      page.left + within.left * page.width,
      page.top + within.top * page.height,
      page.left + within.right * page.width,
      page.top + within.bottom * page.height,
    );
  }

  /// Just inside the left (or right) edge of [box], halfway down: within
  /// its first (or last) letter, whether the box is a letter or a word.
  static PdfPagePoint _inside(PdfPageRegion box, {required bool right}) {
    final inset = (box.width / 2).clamp(0.0, 0.002);
    return PdfPagePoint(
      (right ? box.right - inset : box.left + inset).clamp(0, 1),
      ((box.top + box.bottom) / 2).clamp(0, 1),
    );
  }

  Future<void> _onLongPress(LongPressStartDetails details) async {
    _menu.remove();
    final point = _onPage(details.localPosition);
    final generation = ++_generation;
    _moving = _End.stop;
    final word = await widget.select(point, point);
    if (!mounted || generation != _generation) return;
    if (word == null || word.boxes.isEmpty) {
      _moving = null;
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    _show(word);
  }

  void _onLongPressMove(LongPressMoveUpdateDetails details) {
    if (_selection == null) return;
    _moveTo(_onPage(details.localPosition));
  }

  void _onLongPressEnd(LongPressEndDetails details) => _endMove();

  void _show(PdfTextSelection selection) {
    setState(() {
      _selection = selection;
      _start = _inside(selection.boxes.first, right: false);
      _stop = _inside(selection.boxes.last, right: true);
    });
    widget.selecting.value = true;
    if (_moving == null) _showMenu();
  }

  void _startMove(_End end) {
    _moving = end;
    _menu.remove();
  }

  void _endMove() {
    _moving = null;
    if (_selection != null && !_busy) _showMenu();
  }

  /// Moves the end being moved to [point], one selection at a time: while
  /// one is being made, only the latest point waits for the next.
  void _moveTo(PdfPagePoint point) {
    _pending = point;
    if (!_busy) unawaited(_selectPending());
  }

  Future<void> _selectPending() async {
    final generation = _generation;
    _busy = true;
    try {
      while (_pending != null && mounted && generation == _generation) {
        final point = _pending!;
        _pending = null;
        // Between two different points Android selects letter by letter,
        // so the end snaps to the whole word under the finger: from its
        // first letter, or to its last.
        final word = await widget.select(point, point);
        if (!mounted || generation != _generation) return;
        // Off the text, the selection stays as it was.
        if (word == null || word.boxes.isEmpty) continue;
        final movingStart = _moving == _End.start;
        final start = movingStart
            ? _inside(word.boxes.first, right: false)
            : _start!;
        final stop = movingStart
            ? _stop!
            : _inside(word.boxes.last, right: true);
        final selected = await widget.select(start, stop);
        if (!mounted || generation != _generation) return;
        if (selected != null && selected.boxes.isNotEmpty) {
          setState(() {
            _selection = selected;
            _start = start;
            _stop = stop;
          });
        }
      }
    } finally {
      _busy = false;
    }
    if (mounted && _moving == null && _selection != null) _showMenu();
  }

  void _clear() {
    _generation++;
    _menu.remove();
    _pending = null;
    _moving = null;
    setState(() {
      _selection = null;
      _start = null;
      _stop = null;
    });
    if (widget.selecting.value) widget.selecting.value = false;
  }

  void _showMenu() {
    final selection = _selection;
    final box = context.findRenderObject() as RenderBox?;
    if (selection == null || box == null || !box.attached) return;
    final rects = selection.boxes.map(_rectOf).nonNulls;
    if (rects.isEmpty) return;
    final bounds = rects.reduce((a, b) => a.expandToInclude(b));
    _menu.show(
      context: context,
      contextMenuBuilder: (menuContext) =>
          AdaptiveTextSelectionToolbar.buttonItems(
            anchors: TextSelectionToolbarAnchors(
              primaryAnchor: box.localToGlobal(bounds.topCenter),
              secondaryAnchor: box.localToGlobal(bounds.bottomCenter),
            ),
            buttonItems: [
              ContextMenuButtonItem(
                label: 'Look up',
                onPressed: () {
                  _clear();
                  widget.onLookUp(selection);
                },
              ),
              ContextMenuButtonItem(
                label: 'Save quote',
                onPressed: () {
                  _clear();
                  widget.onQuote(selection);
                },
              ),
              ContextMenuButtonItem(
                label: 'Copy',
                onPressed: () async {
                  _clear();
                  await Clipboard.setData(ClipboardData(text: selection.text));
                  widget.onCopied();
                },
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selection = _selection;
    final rects = selection == null
        ? const <Rect>[]
        : selection.boxes.map(_rectOf).nonNulls.toList();
    // Warm, so it shows on light and dark pages alike.
    final color = context.colorTokens.accentWarm;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: _onLongPress,
      onLongPressMoveUpdate: _onLongPressMove,
      onLongPressEnd: _onLongPressEnd,
      // A tap elsewhere clears the selection instead of showing the
      // controls.
      onTap: selection == null ? null : _clear,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (rects.isNotEmpty) ...[
            IgnorePointer(
              child: CustomPaint(
                key: const ValueKey('pdf-selection-boxes'),
                painter: _BoxesPainter(rects, color.withValues(alpha: 0.3)),
              ),
            ),
            _handle(_End.start, rects.first.bottomLeft, color),
            _handle(_End.stop, rects.last.bottomRight, color),
          ],
        ],
      ),
    );
  }

  /// A handle hanging below [anchor], which drags that end.
  Widget _handle(_End end, Offset anchor, Color color) {
    const touch = PdfTextSelectionLayer.handleTouchSize;
    const dot = PdfTextSelectionLayer.handleSize;
    return Positioned(
      left: anchor.dx - touch / 2,
      top: anchor.dy,
      width: touch,
      height: touch,
      child: Transform.scale(
        // The page's zoom would enlarge it too.
        scale: 1 / widget.zoom,
        alignment: Alignment.topCenter,
        child: Semantics(
          label: end == _End.start ? 'Selection start' : 'Selection end',
          child: GestureDetector(
            key: ValueKey(('pdf-selection-handle', end.name)),
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => _startMove(end),
            onPanUpdate: (details) {
              final box = context.findRenderObject() as RenderBox?;
              if (box == null) return;
              // The finger is on the dot, below the text it points at.
              final local = box.globalToLocal(details.globalPosition);
              _moveTo(_onPage(local - Offset(0, dot / widget.zoom)));
            },
            onPanEnd: (_) => _endMove(),
            onPanCancel: _endMove,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoxesPainter extends CustomPainter {
  _BoxesPainter(this.rects, this.color);

  final List<Rect> rects;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final rect in rects) {
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_BoxesPainter old) =>
      old.color != color || !_sameRects(old.rects, rects);

  static bool _sameRects(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

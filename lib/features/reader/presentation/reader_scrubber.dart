import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing_tokens.dart';
import '../../../domain/entities/enums.dart';
import '../../../services/reader/publication_reader.dart';
import '../application/reader_controller.dart';

/// Slider across the whole publication (UI/UX §7.3 "progress navigation
/// control"). While dragging it shows where the book will open, "Page 120"
/// for PDF or "45%" for EPUB, and jumps only when released, so the engine
/// is not asked to render every step.
///
/// In the page overview it also reports where a drag is ([onPreview], null
/// when it ends) and marks [origin], where the overview started, with a
/// button back to it ([onReturn]) once the reader has moved away.
class ReaderScrubber extends StatefulWidget {
  const ReaderScrubber({
    super.key,
    required this.state,
    required this.onJump,
    this.onPreview,
    this.origin,
    this.onReturn,
  });

  final ReaderOpen state;
  final ValueChanged<double?>? onPreview;

  /// Whole-book progression where the overview started.
  final double? origin;
  final VoidCallback? onReturn;

  /// Called once, on release, with the chosen whole-book progression;
  /// completes with false when the jump failed.
  final Future<bool> Function(double progression) onJump;

  /// The thumb position for [state]'s current location, or null before the
  /// first position arrives.
  static double? currentValue(ReaderOpen state) {
    final position = state.position;
    if (position == null) return null;
    final pages = state.pageCount;
    final page = position.pageNumber;
    if (state.book.format == PublicationFormat.pdf &&
        pages != null &&
        page != null) {
      return pdfProgressionForPage(page, pages);
    }
    return position.progression?.clamp(0.0, 1.0);
  }

  /// What [value] would open, for the label and screen readers.
  static String labelFor(ReaderOpen state, double value) {
    final pages = state.pageCount;
    if (state.book.format == PublicationFormat.pdf && pages != null) {
      return 'Page ${pdfPageForProgression(value, pages)} of $pages';
    }
    return '${(value * 100).round()}%';
  }

  @override
  State<ReaderScrubber> createState() => _ReaderScrubberState();
}

class _ReaderScrubberState extends State<ReaderScrubber> {
  double? _dragging;

  /// Where a released jump is going, held until the next position arrives
  /// so the thumb does not spring back meanwhile.
  double? _pending;

  @override
  void didUpdateWidget(ReaderScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.position != oldWidget.state.position) _pending = null;
  }

  @override
  Widget build(BuildContext context) {
    final value =
        _dragging ?? _pending ?? ReaderScrubber.currentValue(widget.state);
    if (value == null) return const SizedBox.shrink();
    final origin = widget.origin;
    final current = ReaderScrubber.currentValue(widget.state);
    final away =
        _dragging == null &&
        current != null &&
        origin != null &&
        (current - origin).abs() > 0.0005;
    // Inset from the screen edges so dragging the thumb at either end is
    // not taken for Android's back gesture.
    final slider = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space24),
      child: SliderTheme(
        data: SliderTheme.of(context)
            .copyWith(showValueIndicator: ShowValueIndicator.onDrag),
        child: Slider(
          value: value,
          label: ReaderScrubber.labelFor(widget.state, value),
          semanticFormatterCallback: (value) =>
              'Position in book, ${ReaderScrubber.labelFor(widget.state, value)}',
          onChanged: (value) {
            setState(() => _dragging = value);
            widget.onPreview?.call(value);
          },
          onChangeEnd: (value) async {
            setState(() {
              _dragging = null;
              _pending = value;
            });
            widget.onPreview?.call(null);
            final jumped = await widget.onJump(value);
            if (!jumped && mounted) setState(() => _pending = null);
          },
        ),
      ),
    );
    if (origin == null || widget.onReturn == null) return slider;
    final label = ReaderScrubber.labelFor(widget.state, origin);
    // "Page 12 of 40" reads as "Back to page 12 of 40".
    final place = label[0].toLowerCase() + label.substring(1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The row is kept while the overview is open, so the bar (and the
        // page card above it) does not change size when the button shows.
        SizedBox(
          height: 48,
          child: away
              ? Padding(
                  // Roughly above the place on the track; the slider keeps
                  // its own inset at each end.
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.space24,
                  ),
                  child: Align(
                    alignment: Alignment(origin * 2 - 1, 0),
                    child: IconButton(
                      key: const ValueKey('scrubber-origin'),
                      tooltip: 'Back to $place',
                      icon: const Icon(Icons.place_outlined),
                      onPressed: widget.onReturn,
                    ),
                  ),
                )
              : null,
        ),
        slider,
      ],
    );
  }
}

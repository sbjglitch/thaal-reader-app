import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/pdf_page_region.dart';

/// A PDF page drawn by the app, which can be pinched to zoom in (up to
/// [maxScale]) and moved with one finger while zoomed in. The engine's own
/// zoom cannot be used, since the page shown is the app's cropped drawing.
///
/// Zoomed in, the drawing is enlarged at first; once the page has stopped
/// moving, the part on screen is drawn again at the screen's sharpness
/// ([drawPart]) and laid over it, until the page moves again.
class ZoomablePdfPage extends StatefulWidget {
  const ZoomablePdfPage({
    super.key,
    required this.file,
    required this.paint,
    required this.drawPart,
    required this.onZoomed,
    this.onTap,
    this.resetZoom = false,
    this.overlay,
    this.panEnabled = true,
  });

  /// The most the page can be enlarged.
  static const maxScale = 5.0;

  /// How long the page must stay still before its sharp part is drawn.
  static const settleDelay = Duration(milliseconds: 150);

  /// The drawn page.
  final File file;

  /// Paints a drawn image fitted as given (with the reading theme's
  /// colours).
  final Widget Function(File file, BoxFit fit) paint;

  /// Draws [part] of the page (fractions of [file]'s drawing), [width]
  /// pixels wide; null when it cannot.
  final Future<File?> Function(PdfPageRegion part, int width) drawPart;

  /// Told when the page becomes zoomed in or back to its normal size.
  final ValueChanged<bool> onZoomed;

  final VoidCallback? onTap;

  /// When this becomes true, the page goes back to its normal size.
  final bool resetZoom;

  /// Laid over the page and moved and zoomed with it, above its sharp
  /// part: given where the drawing lies (unzoomed) and how much it is
  /// enlarged. Touches it does not take reach the page.
  final Widget Function(Rect page, double zoom)? overlay;

  /// Whether one finger moves the zoomed-in page; off while text is
  /// selected, so the handles can be dragged. Pinches still zoom.
  final bool panEnabled;

  @override
  State<ZoomablePdfPage> createState() => ZoomablePdfPageState();
}

/// Visible for testing.
class ZoomablePdfPageState extends State<ZoomablePdfPage> {
  final _transform = TransformationController();
  bool _zoomed = false;
  Size? _imageSize;
  Size _viewport = Size.zero;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  bool _resolving = false;

  /// The sharp drawing of the part on screen, and where it goes.
  ({File file, Rect rect})? _sharp;
  Timer? _settle;

  /// Counts moves, so a sharp part drawn for an older position is dropped.
  int _moves = 0;

  /// Whether the page is enlarged. Visible for testing.
  bool get zoomed => _zoomed;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onMoved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveSize();
  }

  @override
  void didUpdateWidget(ZoomablePdfPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) _resolveSize();
    if (widget.resetZoom && !oldWidget.resetZoom && _zoomed) {
      // Not during build: the change is reported to the parent.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _transform.value = Matrix4.identity();
      });
    }
  }

  @override
  void dispose() {
    _settle?.cancel();
    _stream?.removeListener(_listener!);
    _transform
      ..removeListener(_onMoved)
      ..dispose();
    final sharp = _sharp;
    if (sharp != null) unawaited(FileImage(sharp.file).evict());
    super.dispose();
  }

  /// Finds the drawing's size in pixels, to know where it lies on screen.
  void _resolveSize() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    final stream = FileImage(widget.file)
        .resolve(createLocalImageConfiguration(context));
    final next = ImageStreamListener((info, _) {
      final size = Size(
        info.image.width.toDouble(),
        info.image.height.toDouble(),
      );
      info.dispose();
      if (!mounted || size == _imageSize) return;
      // A cached image is reported straight away, while resolving.
      if (_resolving) {
        _imageSize = size;
      } else {
        setState(() => _imageSize = size);
      }
    });
    _resolving = true;
    stream.addListener(next);
    _resolving = false;
    _stream = stream;
    _listener = next;
  }

  void _onMoved() {
    _moves++;
    _settle?.cancel();
    _clearSharp();
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) {
      setState(() => _zoomed = zoomed);
      widget.onZoomed(zoomed);
    }
    if (zoomed) _settle = Timer(ZoomablePdfPage.settleDelay, _drawSharp);
  }

  void _clearSharp() {
    final sharp = _sharp;
    if (sharp == null) return;
    setState(() => _sharp = null);
    unawaited(FileImage(sharp.file).evict());
  }

  /// Where the drawing lies, unzoomed, in a [viewport]-sized page.
  static Rect pageRect(Size image, Size viewport) {
    final fitted = applyBoxFit(BoxFit.contain, image, viewport).destination;
    return Alignment.center.inscribe(fitted, Offset.zero & viewport);
  }

  Future<void> _drawSharp() async {
    final image = _imageSize;
    if (image == null || _viewport.isEmpty) return;
    final page = pageRect(image, _viewport);
    final transform = _transform.value.clone();
    final visible = MatrixUtils.inverseTransformRect(
      transform,
      Offset.zero & _viewport,
    ).intersect(page);
    if (visible.width < 1 || visible.height < 1) return;
    double share(double value) => value.clamp(0.0, 1.0);
    final part = PdfPageRegion(
      share((visible.left - page.left) / page.width),
      share((visible.top - page.top) / page.height),
      share((visible.right - page.left) / page.width),
      share((visible.bottom - page.top) / page.height),
    );
    final scale = transform.getMaxScaleOnAxis();
    final width =
        (visible.width * scale * MediaQuery.devicePixelRatioOf(context))
            .round();
    final moves = _moves;
    final File? file;
    try {
      file = await widget.drawPart(part, width);
    } on Object {
      // The enlarged drawing stays; it is only less sharp.
      return;
    }
    if (file == null || !mounted || moves != _moves) return;
    await precacheImage(FileImage(file), context, onError: (_, _) {});
    if (!mounted || moves != _moves) {
      unawaited(FileImage(file).evict());
      return;
    }
    setState(
      () => _sharp = (
        file: file!,
        rect: MatrixUtils.transformRect(transform, visible),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sharp = _sharp;
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = constraints.biggest;
        return Stack(
          fit: StackFit.expand,
          children: [
            MediaQuery(
              // At normal size, a one-finger drag belongs to the page
              // turns above: the zoom sees each move first and would take
              // a fast swipe past its pan slop, so it gets none. Pinches
              // are recognised by their spread, not by this slop.
              data: _zoomed
                  ? media
                  : media.copyWith(
                      gestureSettings: const DeviceGestureSettings(
                        touchSlop: double.infinity,
                      ),
                    ),
              child: InteractiveViewer(
                transformationController: _transform,
                maxScale: ZoomablePdfPage.maxScale,
                panEnabled: widget.panEnabled,
                child: MediaQuery(
                  // Taps on the page keep the device's own slop.
                  data: media,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onTap,
                    child: widget.paint(widget.file, BoxFit.contain),
                  ),
                ),
              ),
            ),
            if (sharp != null)
              Positioned.fromRect(
                rect: sharp.rect,
                child: IgnorePointer(
                  child: KeyedSubtree(
                    key: const ValueKey('zoomed-page-part'),
                    child: widget.paint(sharp.file, BoxFit.fill),
                  ),
                ),
              ),
            if (widget.overlay case final overlay?)
              if (_imageSize case final image?)
                ListenableBuilder(
                  listenable: _transform,
                  builder: (context, _) => Transform(
                    transform: _transform.value,
                    child: overlay(
                      pageRect(image, _viewport),
                      _transform.value.getMaxScaleOnAxis(),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

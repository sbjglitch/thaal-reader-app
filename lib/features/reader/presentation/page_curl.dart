import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// What the page curl needs to draw: the shader (`shaders/page_curl.frag`)
/// and a blank image for drawing plain paper. Owned by one transition and
/// disposed with it.
final class PageCurlKit {
  PageCurlKit._(this.shader, this.blank);

  /// Null when the shader cannot be loaded; turns then fall back to
  /// another style.
  static Future<PageCurlKit?> load() async {
    try {
      final program = _program ??= await ui.FragmentProgram.fromAsset(
        'shaders/page_curl.frag',
      );
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawPaint(ui.Paint());
      final picture = recorder.endRecording();
      try {
        return PageCurlKit._(
          program.fragmentShader(),
          await picture.toImage(1, 1),
        );
      } finally {
        picture.dispose();
      }
    } on Object {
      return null;
    }
  }

  /// Kept once loaded; it is the same for every transition.
  static ui.FragmentProgram? _program;

  final ui.FragmentShader shader;
  final ui.Image blank;

  void dispose() {
    shader.dispose();
    blank.dispose();
  }
}

/// A page curling away from its right edge, [progress] from 0 (flat) to 1
/// (gone off the left). Draws [page], or plain [paper] while it is null.
class PageCurl extends StatelessWidget {
  const PageCurl({
    super.key,
    required this.kit,
    required this.progress,
    required this.page,
    required this.paper,
    required this.shadow,
  });

  final PageCurlKit kit;
  final double progress;
  final ui.Image? page;
  final Color paper;
  final Color shadow;

  /// Where the roll's axis is for [progress] across [width], with a roll
  /// of [radius]: from the right edge to past the left one, far enough
  /// that the roll and its shadow have gone.
  static double axis(double progress, double width, double radius) =>
      width - progress * (width + 2.5 * radius);

  static double radiusFor(double width) => (width * 0.12).clamp(24.0, 72.0);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _CurlPainter(kit, progress, page, paper, shadow),
  );
}

class _CurlPainter extends CustomPainter {
  _CurlPainter(this.kit, this.progress, this.page, this.paper, this.shadow);

  final PageCurlKit kit;
  final double progress;
  final ui.Image? page;
  final Color paper;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = PageCurl.radiusFor(size.width);
    final shader = kit.shader;
    var i = 0;
    shader
      ..setFloat(i++, size.width)
      ..setFloat(i++, size.height)
      ..setFloat(i++, PageCurl.axis(progress, size.width, radius))
      ..setFloat(i++, radius)
      ..setFloat(i++, page == null ? 0 : 1);
    for (final colour in [paper, shadow]) {
      shader
        ..setFloat(i++, colour.r)
        ..setFloat(i++, colour.g)
        ..setFloat(i++, colour.b)
        ..setFloat(i++, colour.a);
    }
    shader.setImageSampler(0, page ?? kit.blank);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_CurlPainter old) =>
      old.progress != progress ||
      old.page != page ||
      old.paper != paper ||
      old.shadow != shadow;
}

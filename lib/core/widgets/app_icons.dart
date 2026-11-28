import 'package:flutter/material.dart';

/// Line icons drawn from the app's design (24-unit grid, 1.8 stroke), for
/// the bottom navigation. They take their colour and size from the nearest
/// [IconTheme], like Material icons.
enum AppIconGlyph { library, collections, bookmarks, settings }

class AppIcon extends StatelessWidget {
  const AppIcon(this.glyph, {super.key});

  final AppIconGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = theme.size ?? 24;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _AppIconPainter(glyph, theme.color ?? Colors.black),
      ),
    );
  }
}

class _AppIconPainter extends CustomPainter {
  _AppIconPainter(this.glyph, this.color);

  final AppIconGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case AppIconGlyph.library:
        // An open book: two pages side by side.
        const radius = Radius.circular(1.5);
        canvas
          ..drawRRect(
            RRect.fromLTRBAndCorners(
              4,
              4,
              11,
              20,
              topLeft: radius,
              bottomLeft: radius,
            ),
            stroke,
          )
          ..drawRRect(
            RRect.fromLTRBAndCorners(
              13,
              4,
              20,
              20,
              topRight: radius,
              bottomRight: radius,
            ),
            stroke,
          );
      case AppIconGlyph.collections:
        // A stack: a box with two shelves above it.
        canvas
          ..drawRect(const Rect.fromLTRB(4, 9, 20, 20), stroke)
          ..drawLine(const Offset(6, 6), const Offset(18, 6), stroke)
          ..drawLine(const Offset(8, 3), const Offset(16, 3), stroke);
      case AppIconGlyph.bookmarks:
        canvas.drawPath(
          Path()
            ..moveTo(7, 4)
            ..lineTo(17, 4)
            ..lineTo(17, 20)
            ..lineTo(12, 16.5)
            ..lineTo(7, 20)
            ..close(),
          stroke,
        );
      case AppIconGlyph.settings:
        // Two sliders.
        canvas
          ..drawLine(const Offset(4, 7), const Offset(14, 7), stroke)
          ..drawLine(const Offset(18, 7), const Offset(20, 7), stroke)
          ..drawLine(const Offset(4, 17), const Offset(6, 17), stroke)
          ..drawLine(const Offset(10, 17), const Offset(20, 17), stroke)
          ..drawCircle(const Offset(16, 7), 2, stroke)
          ..drawCircle(const Offset(8, 17), 2, stroke);
    }
  }

  @override
  bool shouldRepaint(_AppIconPainter old) =>
      old.glyph != glyph || old.color != color;
}

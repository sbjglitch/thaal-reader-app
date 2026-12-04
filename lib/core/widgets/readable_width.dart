import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Keeps a text-heavy screen to a comfortable width on tablets and phones
/// in landscape (UI_UX_SPECIFICATION.md §6.3).
///
/// The list itself stays as wide as the screen, so it scrolls from anywhere
/// and its scroll bar stays at the edge; [builder] gets the side padding to
/// add to it. The padding centres the content within [maxWidth] and keeps
/// it clear of display cutouts at the sides, which a list with its own
/// padding would otherwise not avoid.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.builder});

  /// The widest that text-heavy content grows.
  static const double maxWidth = 640;

  final Widget Function(BuildContext context, EdgeInsets sides) builder;

  /// The side padding for content [width] wide, given the screen's
  /// [safeArea].
  static EdgeInsets sidesFor(double width, EdgeInsets safeArea) {
    final centring = math.max(0.0, (width - maxWidth) / 2);
    return EdgeInsets.only(
      left: math.max(centring, safeArea.left),
      right: math.max(centring, safeArea.right),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeArea = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, constraints) =>
          builder(context, sidesFor(constraints.maxWidth, safeArea)),
    );
  }
}

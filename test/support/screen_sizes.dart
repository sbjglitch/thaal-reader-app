import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/widgets/readable_width.dart';

/// A 1280×800 tablet in landscape.
const Size tabletSize = Size(1280, 800);

/// A phone in landscape, 800×360, with its camera cutout on the left.
const Size landscapePhoneSize = Size(800, 360);
const double landscapeCutout = 40;

void useTablet(WidgetTester tester) => _use(tester, tabletSize);

/// Renders as a phone held sideways: short, wide and with a cutout at the
/// left edge that content must stay clear of.
void useLandscapePhone(WidgetTester tester) => _use(
  tester,
  landscapePhoneSize,
  padding: const FakeViewPadding(left: landscapeCutout * 2),
);

void _use(WidgetTester tester, Size size, {FakeViewPadding? padding}) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  if (padding != null) tester.view.padding = padding;
  addTearDown(tester.view.reset);
}

/// Every widget [finder] matches lies within the centred readable width of
/// a screen [screenWidth] wide.
void expectReadableWidth(
  WidgetTester tester,
  Finder finder, {
  double screenWidth = 1280,
}) {
  final side = (screenWidth - ReadableWidth.maxWidth) / 2;
  final rects = [
    for (final element in finder.evaluate())
      tester.getRect(find.byElementPredicate((e) => e == element)),
  ];
  expect(rects, isNotEmpty);
  for (final rect in rects) {
    expect(rect.left, greaterThanOrEqualTo(side - 0.5), reason: '$rect');
    expect(rect.right, lessThanOrEqualTo(screenWidth - side + 0.5));
  }
}

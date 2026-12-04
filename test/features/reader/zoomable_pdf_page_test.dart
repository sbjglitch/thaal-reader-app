import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/features/reader/presentation/zoomable_pdf_page.dart';

/// A white PNG of one pixel.
final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC',
);

void main() {
  late Directory folder;
  late File page;
  late File part;
  late List<(PdfPageRegion, int)> parts;
  late List<bool> zoomed;
  late int taps;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('zoomable-page');
    page = File('${folder.path}/page.png')..writeAsBytesSync(_onePixelPng);
    part = File('${folder.path}/part.png')..writeAsBytesSync(_onePixelPng);
    parts = [];
    zoomed = [];
    taps = 0;
  });
  tearDown(() => folder.delete(recursive: true));

  Widget subject({bool resetZoom = false}) => MaterialApp(
    home: Center(
      child: SizedBox(
        width: 400,
        height: 400,
        child: ZoomablePdfPage(
          file: page,
          paint: (file, fit) => Image.file(file, fit: fit),
          drawPart: (region, width) async {
            parts.add((region, width));
            return part;
          },
          onZoomed: zoomed.add,
          onTap: () => taps++,
          resetZoom: resetZoom,
        ),
      ),
    ),
  );

  Future<void> show(WidgetTester tester, {bool resetZoom = false}) async {
    // Reading and decoding the files take real time, which passes only in
    // runAsync; they are cached before the page asks for them.
    await tester.pumpWidget(const SizedBox(key: ValueKey('host')));
    await tester.runAsync(() async {
      final context = tester.element(find.byKey(const ValueKey('host')));
      await precacheImage(FileImage(page), context);
      await precacheImage(FileImage(part), context);
    });
    await tester.pumpWidget(subject(resetZoom: resetZoom));
    await tester.pump();
  }

  /// Spreads two fingers from 40 to 120 points apart around the centre:
  /// three times larger.
  Future<void> pinchOut(WidgetTester tester) async {
    final centre = tester.getCenter(find.byType(ZoomablePdfPage));
    final left = await tester.startGesture(
      centre - const Offset(20, 0),
      pointer: 11,
    );
    final right = await tester.startGesture(
      centre + const Offset(20, 0),
      pointer: 12,
    );
    for (var step = 1; step <= 4; step++) {
      await left.moveTo(centre - Offset(20.0 + 10 * step, 0));
      await right.moveTo(centre + Offset(20.0 + 10 * step, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
  }

  Finder sharpPart() => find.byKey(const ValueKey('zoomed-page-part'));

  testWidgets('a pinch zooms in, then the part on screen is drawn sharp', (
    tester,
  ) async {
    await show(tester);
    await pinchOut(tester);
    expect(zoomed, [true]);
    expect(
      tester.state<ZoomablePdfPageState>(find.byType(ZoomablePdfPage)).zoomed,
      isTrue,
    );

    await tester.pump(ZoomablePdfPage.settleDelay);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    final (region, width) = parts.single;
    // The middle of the page, as wide as the screen in pixels.
    final scale = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    expect(scale, greaterThan(1.5));
    expect(region.width, closeTo(1 / scale, 0.01));
    expect(region.height, closeTo(1 / scale, 0.01));
    expect(region.left + region.right, closeTo(1, 0.05));
    expect(width, closeTo(400 * tester.view.devicePixelRatio, 40));
    expect(sharpPart(), findsOneWidget);
  });

  testWidgets('moving the page hides the sharp part until it settles', (
    tester,
  ) async {
    await show(tester);
    await pinchOut(tester);
    await tester.pump(ZoomablePdfPage.settleDelay);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(sharpPart(), findsOneWidget);

    final drag = await tester.startGesture(
      tester.getCenter(find.byType(ZoomablePdfPage)),
      pointer: 13,
    );
    // Past the slop, then moving.
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    await drag.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(sharpPart(), findsNothing);
    await drag.up();
    await tester.pumpAndSettle();
    await tester.pump(ZoomablePdfPage.settleDelay);
    expect(parts, hasLength(2));
  });

  testWidgets('the page goes back to its normal size when asked', (
    tester,
  ) async {
    await show(tester);
    await pinchOut(tester);
    await tester.pumpWidget(subject(resetZoom: true));
    await tester.pump();
    expect(zoomed, [true, false]);
  });

  testWidgets('a tap is passed on', (tester) async {
    await show(tester);
    await tester.tap(find.byType(ZoomablePdfPage));
    expect(taps, 1);
    expect(zoomed, isEmpty);
  });

  test('the drawing is centred, fitted whole', () {
    expect(
      ZoomablePdfPageState.pageRect(const Size(100, 200), const Size(400, 400)),
      const Rect.fromLTWH(100, 0, 200, 400),
    );
  });
}

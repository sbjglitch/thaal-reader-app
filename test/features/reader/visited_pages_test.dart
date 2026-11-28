import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/features/reader/presentation/visited_pages.dart';

LocatorEnvelope at(String href) =>
    LocatorEnvelope(format: PublicationFormat.epub, locator: {'href': href});

Future<ui.Image> image(int width, int height) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawPaint(ui.Paint());
  return recorder.endRecording().toImage(width, height);
}

void main() {
  late VisitedPages pages;

  setUp(
    () => pages = VisitedPages(
      isSameLocation: (a, b) => a.locator['href'] == b.locator['href'],
      capacity: 3,
    ),
  );

  tearDown(() => pages.dispose());

  testWidgets('finds pictures by following the turns', (tester) async {
    await tester.runAsync(() async {
      final a = await image(2, 2);
      final b = await image(2, 2);
      pages
        ..remember(at('a'), a)
        ..remember(at('b'), b)
        ..link(at('a'), at('b'))
        ..link(at('b'), at('c'));

      expect(pages.pictureNear(at('c'), -1), same(b));
      expect(pages.pictureNear(at('c'), -2), same(a));
      expect(pages.pictureNear(at('a'), 1), same(b));
      // Seen but no picture yet, unknown, and the page itself.
      expect(pages.pictureNear(at('b'), 1), isNull);
      expect(pages.pictureNear(at('a'), -1), isNull);
      expect(pages.pictureNear(at('a'), 0), isNull);
      expect(pages.pictureNear(at('z'), 1), isNull);
    });
  });

  testWidgets('a newer picture of a page replaces the old one', (tester) async {
    await tester.runAsync(() async {
      final old = await image(2, 2);
      final fresh = await image(2, 2);
      pages
        ..remember(at('a'), old)
        ..remember(at('a'), fresh)
        ..link(at('a'), at('b'));
      expect(pages.pictureNear(at('b'), -1), same(fresh));
      expect(old.debugDisposed, isTrue);
    });
  });

  testWidgets('keeps only the most recent pages', (tester) async {
    await tester.runAsync(() async {
      final first = await image(2, 2);
      pages
        ..remember(at('a'), first)
        ..link(at('a'), at('b'))
        ..link(at('b'), at('c'))
        ..link(at('c'), at('d'));
      expect(first.debugDisposed, isTrue);
      expect(pages.pictureNear(at('b'), -1), isNull);
    });
  });

  testWidgets('a page is never linked to itself', (tester) async {
    await tester.runAsync(() async {
      pages
        ..remember(at('a'), await image(2, 2))
        ..link(at('a'), at('a'));
      expect(pages.pictureNear(at('a'), 1), isNull);
    });
  });

  testWidgets('after dispose, new pictures are dropped', (tester) async {
    await tester.runAsync(() async {
      final kept = await image(2, 2);
      pages.remember(at('a'), kept);
      pages.dispose();
      expect(kept.debugDisposed, isTrue);
      final late = await image(2, 2);
      pages.remember(at('b'), late);
      expect(late.debugDisposed, isTrue);
    });
  });

  testWidgets('pictures are shrunk to card width', (tester) async {
    await tester.runAsync(() async {
      final big = await image(1080, 1920);
      final small = await shrinkPicture(big);
      expect(small.width, VisitedPages.pictureWidth);
      expect(small.height, 960);
      final tiny = await image(100, 200);
      final same = await shrinkPicture(tiny);
      expect(same.width, 100);
      for (final picture in [big, small, tiny, same]) {
        picture.dispose();
      }
    });
  });
}

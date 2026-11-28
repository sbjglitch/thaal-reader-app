import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/entities/pdf_page_text.dart';
import 'package:thaal/services/platform/android_pdf_page_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.sbjglitch.thaal/pdf_pages');
  late List<MethodCall> calls;
  late Object? Function(MethodCall call) answer;
  const renderer = AndroidPdfPageRenderer(onAndroid: true);

  setUp(() {
    calls = [];
    answer = (call) => switch (call.method) {
      'openSession' => {'session': 7, 'pageCount': 12},
      'grayPage' => {
        'width': 2,
        'height': 1,
        'pixels': Uint8List.fromList([0, 255]),
      },
      _ => null,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final result = answer(call);
          if (result is PlatformException) throw result;
          return result;
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test('a session draws a region of a page', () async {
    final session = await renderer.openSession('/books/b/book.pdf');
    expect(session.pageCount, 12);

    await session.drawPage(
      3,
      '/staging/p.png',
      width: 1080,
      region: const PdfPageRegion(0.1, 0.05, 0.9, 0.95),
    );
    expect(calls.last.method, 'drawPage');
    expect(calls.last.arguments, {
      'session': 7,
      'page': 3,
      'output': '/staging/p.png',
      'width': 1080,
      'region': [0.1, 0.05, 0.9, 0.95],
    });
  });

  test('a whole page is drawn by default', () async {
    final session = await renderer.openSession('/b.pdf');
    await session.drawPage(0, '/p.png', width: 500);
    expect((calls.last.arguments as Map)['region'], [0.0, 0.0, 1.0, 1.0]);
  });

  test('a grey page comes back as pixels', () async {
    final session = await renderer.openSession('/b.pdf');
    final gray = await session.grayPage(1, width: 300);
    expect(calls.last.arguments, {'session': 7, 'page': 1, 'width': 300});
    expect((gray.width, gray.height), (2, 1));
    expect(gray.at(0, 0), 0);
    expect(gray.at(1, 0), 255);
  });

  test('a protected PDF cannot be opened', () async {
    answer = (_) => PlatformException(code: 'protected');
    await expectLater(
      renderer.openSession('/b.pdf'),
      throwsA(
        isA<CoverError>().having(
          (e) => e.kind,
          'kind',
          CoverErrorKind.protectedPdf,
        ),
      ),
    );
  });

  test('a page that cannot be drawn is unavailable', () async {
    final session = await renderer.openSession('/b.pdf');
    answer = (_) => PlatformException(code: 'bad_page');
    await expectLater(
      session.drawPage(99, '/p.png', width: 500),
      throwsA(
        isA<CoverError>().having(
          (e) => e.kind,
          'kind',
          CoverErrorKind.pageUnavailable,
        ),
      ),
    );
  });

  test('closing closes once, and a closed session draws nothing', () async {
    final session = await renderer.openSession('/b.pdf');
    await session.close();
    await session.close();
    expect(calls.where((c) => c.method == 'closeSession').length, 1);
    expect(calls.last.arguments, {'session': 7});

    await expectLater(
      session.drawPage(0, '/p.png', width: 500),
      throwsA(isA<CoverError>()),
    );
    await expectLater(
      session.grayPage(0, width: 300),
      throwsA(isA<CoverError>()),
    );
    expect(calls.last.method, 'closeSession');
  });

  test('without Android there is no session', () async {
    await expectLater(
      const AndroidPdfPageRenderer(onAndroid: false).openSession('/b.pdf'),
      throwsA(isA<CoverError>()),
    );
    expect(calls, isEmpty);
  });

  test('reads page text and selections with their boxes', () async {
    answer = (call) => switch (call.method) {
      'openSession' => {'session': 7, 'pageCount': 12, 'textSupported': true},
      'pageText' => {
        'runs': [
          {
            'text': 'Hello world',
            'bounds': Float64List.fromList([0.1, 0.1, 0.5, 0.12]),
          },
          {
            'text': 'Two boxes',
            // A second box that is empty, and one that spills off the page.
            'bounds': [
              0.1,
              0.2,
              0.3,
              0.22,
              0.4,
              0.2,
              0.4,
              0.22,
              0.9,
              0.3,
              1.2,
              0.32,
            ],
          },
        ],
      },
      'selectText' => {
        'text': 'world',
        'bounds': Float64List.fromList([0.3, 0.1, 0.5, 0.12]),
      },
      _ => null,
    };
    final session = await renderer.openSession('/b.pdf');
    expect(session.supportsText, isTrue);

    final runs = await session.pageText(2);
    expect(calls.last.arguments, {'session': 7, 'page': 2});
    expect(runs.map((run) => run.text), ['Hello world', 'Two boxes']);
    expect(runs.first.boxes, [const PdfPageRegion(0.1, 0.1, 0.5, 0.12)]);
    expect(runs.last.boxes, [
      const PdfPageRegion(0.1, 0.2, 0.3, 0.22),
      const PdfPageRegion(0.9, 0.3, 1, 0.32),
    ]);

    final selection = await session.selectText(
      2,
      const PdfPagePoint(0.4, 0.11),
      const PdfPagePoint(0.4, 0.11),
    );
    expect(calls.last.arguments, {
      'session': 7,
      'page': 2,
      'start': [0.4, 0.11],
      'stop': [0.4, 0.11],
    });
    expect(selection?.text, 'world');
    expect(selection?.boxes.single, const PdfPageRegion(0.3, 0.1, 0.5, 0.12));

    // From the beginning of the page's text: no start is sent.
    await session.selectText(2, null, const PdfPagePoint(0.4, 0.11));
    expect(calls.last.arguments, {
      'session': 7,
      'page': 2,
      'stop': [0.4, 0.11],
    });
  });

  test(
    'no text under the finger is no selection; text needs Android 15',
    () async {
      answer = (call) => switch (call.method) {
        'openSession' => {'session': 7, 'pageCount': 12},
        'selectText' => null,
        'pageText' => PlatformException(code: 'unsupported'),
        _ => null,
      };
      final session = await renderer.openSession('/b.pdf');
      expect(session.supportsText, isFalse);
      expect(
        await session.selectText(
          0,
          const PdfPagePoint(0, 0),
          const PdfPagePoint(1, 1),
        ),
        isNull,
      );
      await expectLater(session.pageText(0), throwsA(isA<CoverError>()));
    },
  );
}

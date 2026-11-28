import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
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
}

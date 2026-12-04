import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/services/library/ui_cover_image_processor.dart';

/// A [width] × [height] PNG drawn with dart:ui.
Future<List<int>> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFCB795E),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<(int, int)> _size(File file) async {
  final codec = await ui.instantiateImageCodec(await file.readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final size = (image.width, image.height);
  image.dispose();
  codec.dispose();
  return size;
}

void main() {
  late Directory temp;

  setUp(() async => temp = await Directory.systemTemp.createTemp('thaal_img'));
  tearDown(() => temp.delete(recursive: true));

  testWidgets('scales large images down, keeping their shape', (tester) async {
    await tester.runAsync(() async {
      final source = File('${temp.path}/in.png')
        ..writeAsBytesSync(await _png(400, 600));
      final output = File('${temp.path}/out.png');

      await const UiCoverImageProcessor().toCoverPng(
        source.path,
        output.path,
        maxDimension: 300,
      );

      expect(await _size(output), (200, 300));
    });
  });

  testWidgets('keeps small images at their size', (tester) async {
    await tester.runAsync(() async {
      final source = File('${temp.path}/in.png')
        ..writeAsBytesSync(await _png(120, 80));
      final output = File('${temp.path}/out.png');

      await const UiCoverImageProcessor().toCoverPng(
        source.path,
        output.path,
        maxDimension: 300,
      );

      expect(await _size(output), (120, 80));
    });
  });

  testWidgets('a file that is not an image is reported', (tester) async {
    await tester.runAsync(() async {
      final source = File('${temp.path}/in.jpg')
        ..writeAsStringSync('not an image');

      await expectLater(
        const UiCoverImageProcessor().toCoverPng(
          source.path,
          '${temp.path}/out.png',
          maxDimension: 300,
        ),
        throwsA(
          isA<CoverError>().having(
            (e) => e.kind,
            'kind',
            CoverErrorKind.unreadableImage,
          ),
        ),
      );
      expect(File('${temp.path}/out.png').existsSync(), isFalse);
    });
  });
}

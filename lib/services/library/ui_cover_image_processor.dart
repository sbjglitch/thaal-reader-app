import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../core/errors/app_errors.dart';
import '../../domain/services/cover_image_processor.dart';

/// Decodes with Flutter's image codecs (JPEG, PNG, WebP, GIF, BMP, and
/// what the platform decoder adds, such as HEIF on Android 9+) and writes
/// a PNG. Decoding at the target size keeps memory low for large photos.
class UiCoverImageProcessor implements CoverImageProcessor {
  const UiCoverImageProcessor();

  @override
  Future<void> toCoverPng(
    String sourcePath,
    String outputPath, {
    required int maxDimension,
  }) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(sourcePath);
      codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          final longest = math.max(width, height);
          if (longest <= maxDimension) {
            return ui.TargetImageSize(width: width, height: height);
          }
          final scale = maxDimension / longest;
          return ui.TargetImageSize(
            width: math.max(1, (width * scale).round()),
            height: math.max(1, (height * scale).round()),
          );
        },
      );
      image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException('no png');
      await File(outputPath).writeAsBytes(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
        flush: true,
      );
    } on FileSystemException catch (error) {
      throw StorageError(
        error.osError?.errorCode == 28
            ? StorageErrorKind.insufficientSpace
            : StorageErrorKind.ioFailure,
        'cover write failed',
      );
    } on Exception {
      // Flutter reports undecodable data as a plain Exception.
      throw const CoverError(CoverErrorKind.unreadableImage, 'not an image');
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}

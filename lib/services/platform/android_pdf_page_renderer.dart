import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/errors/app_errors.dart';
import '../../domain/entities/pdf_page_region.dart';
import '../../domain/services/pdf_page_renderer.dart';

/// Android's `PdfRenderer` through a small channel in MainActivity. iOS
/// support is deferred with the rest of iOS work, so the option is hidden
/// there.
class AndroidPdfPageRenderer implements PdfPageRenderer {
  const AndroidPdfPageRenderer({@visibleForTesting this._onAndroid});

  final bool? _onAndroid;

  static const MethodChannel _channel = MethodChannel(
    'com.sbjglitch.thaal/pdf_pages',
  );

  @override
  bool get isSupported => _onAndroid ?? Platform.isAndroid;

  @override
  Future<int> pageCount(String pdfPath) => _call(() async {
    final count = await _channel.invokeMethod<int>('pageCount', {
      'path': pdfPath,
    });
    return count ?? 0;
  });

  @override
  Future<void> renderPage(
    String pdfPath,
    int pageIndex,
    String outputPath, {
    required int width,
  }) => _call(
    () => _channel.invokeMethod<void>('renderPage', {
      'path': pdfPath,
      'page': pageIndex,
      'output': outputPath,
      'width': width,
    }),
  );

  @override
  Future<PdfDrawingSession> openSession(String pdfPath) => _call(() async {
    final opened = await _channel.invokeMapMethod<String, Object?>(
      'openSession',
      {'path': pdfPath},
    );
    final id = opened?['session'];
    final pages = opened?['pageCount'];
    if (id is! int || pages is! int) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'no session');
    }
    return _AndroidPdfDrawingSession(this, id, pages);
  });

  Future<T> _call<T>(Future<T> Function() body) async {
    if (!isSupported) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'unsupported');
    }
    try {
      return await body();
    } on PlatformException catch (error) {
      throw CoverError(
        error.code == 'protected'
            ? CoverErrorKind.protectedPdf
            : CoverErrorKind.pageUnavailable,
        error.code,
      );
    } on MissingPluginException {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'no channel');
    }
  }
}

class _AndroidPdfDrawingSession implements PdfDrawingSession {
  _AndroidPdfDrawingSession(this._renderer, this._id, this.pageCount);

  final AndroidPdfPageRenderer _renderer;
  final int _id;
  bool _closed = false;

  @override
  final int pageCount;

  @override
  Future<void> drawPage(
    int pageIndex,
    String outputPath, {
    required int width,
    PdfPageRegion region = PdfPageRegion.whole,
  }) => _open(
    () => AndroidPdfPageRenderer._channel.invokeMethod<void>('drawPage', {
      'session': _id,
      'page': pageIndex,
      'output': outputPath,
      'width': width,
      'region': [region.left, region.top, region.right, region.bottom],
    }),
  );

  @override
  Future<GrayPdfPage> grayPage(int pageIndex, {required int width}) =>
      _open(() async {
        final drawn = await AndroidPdfPageRenderer._channel
            .invokeMapMethod<String, Object?>('grayPage', {
              'session': _id,
              'page': pageIndex,
              'width': width,
            });
        final w = drawn?['width'];
        final h = drawn?['height'];
        final pixels = drawn?['pixels'];
        if (w is! int || h is! int || pixels is! Uint8List) {
          throw const CoverError(CoverErrorKind.pageUnavailable, 'no pixels');
        }
        return GrayPdfPage(w, h, pixels);
      });

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _renderer._call(
        () => AndroidPdfPageRenderer._channel.invokeMethod<void>(
          'closeSession',
          {'session': _id},
        ),
      );
    } on CoverError {
      // Already gone on the native side; nothing is left open.
    }
  }

  Future<T> _open<T>(Future<T> Function() body) {
    if (_closed) {
      return Future.error(
        const CoverError(CoverErrorKind.pageUnavailable, 'closed'),
      );
    }
    return _renderer._call(body);
  }
}

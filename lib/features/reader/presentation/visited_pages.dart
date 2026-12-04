import 'dart:ui' as ui;

import '../../../domain/entities/locator_envelope.dart';

/// Small pictures of the EPUB pages seen in this reader session, and which
/// page followed which, so the page overview can show the pages beside the
/// current one (UI/UX §7.3, page overview). The engine draws only the page
/// it shows, so pages not seen yet have no picture.
///
/// Pictures stay in memory only and are dropped with the session; at most
/// [capacity] are kept, the least recently used going first.
class VisitedPages {
  VisitedPages({required this.isSameLocation, this.capacity = 12});

  final bool Function(LocatorEnvelope a, LocatorEnvelope b) isSameLocation;
  final int capacity;

  final _pages = <_Page>[];

  /// Width of the kept pictures, in pixels; enough for a card.
  static const double pictureWidth = 540;

  bool _disposed = false;

  /// Keeps a picture of the page at [at], taking ownership of [picture].
  void remember(LocatorEnvelope at, ui.Image picture) {
    if (_disposed) {
      picture.dispose();
      return;
    }
    final page = _find(at) ?? _add(at);
    page.picture?.dispose();
    page.picture = picture;
    _touch(page);
  }

  /// Records that [to] came right after [from] when turning forward.
  void link(LocatorEnvelope from, LocatorEnvelope to) {
    if (_disposed || isSameLocation(from, to)) return;
    final before = _find(from) ?? _add(from);
    final after = _find(to) ?? _add(to);
    before.next = after;
    after.previous = before;
    _trim();
  }

  /// The picture [steps] pages after (negative: before) [at], if that page
  /// is known and has one.
  ui.Image? pictureNear(LocatorEnvelope at, int steps) {
    var page = _find(at);
    for (var i = 0; i < steps.abs() && page != null; i++) {
      page = steps > 0 ? page.next : page.previous;
    }
    return steps == 0 ? null : page?.picture;
  }

  void dispose() {
    _disposed = true;
    for (final page in _pages) {
      page.picture?.dispose();
    }
    _pages.clear();
  }

  _Page? _find(LocatorEnvelope at) {
    for (final page in _pages) {
      if (isSameLocation(page.locator, at)) return page;
    }
    return null;
  }

  _Page _add(LocatorEnvelope at) {
    final page = _Page(at);
    _pages.add(page);
    _trim();
    return page;
  }

  void _touch(_Page page) {
    _pages
      ..remove(page)
      ..add(page);
  }

  void _trim() {
    while (_pages.length > capacity) {
      final oldest = _pages.removeAt(0);
      oldest.picture?.dispose();
      if (oldest.next?.previous == oldest) oldest.next?.previous = null;
      if (oldest.previous?.next == oldest) oldest.previous?.next = null;
    }
  }
}

class _Page {
  _Page(this.locator);

  final LocatorEnvelope locator;
  ui.Image? picture;
  _Page? next;
  _Page? previous;
}

/// A copy of [picture] [VisitedPages.pictureWidth] pixels wide.
Future<ui.Image> shrinkPicture(ui.Image picture) async {
  final scale = VisitedPages.pictureWidth / picture.width;
  if (scale >= 1) return picture.clone();
  final width = VisitedPages.pictureWidth.round();
  final height = (picture.height * scale).round();
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..scale(scale)
    ..drawImage(
      picture,
      ui.Offset.zero,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final drawn = recorder.endRecording();
  try {
    return await drawn.toImage(width, height);
  } finally {
    drawn.dispose();
  }
}

import 'package:flutter/services.dart';

/// Shows or hides the status bar (time, battery) while reading. The
/// navigation bar is never hidden.
abstract interface class SystemBars {
  /// Hides the status bar when [visible] is false and brings it back when
  /// true.
  Future<void> showStatusBar(bool visible);
}

/// Flutter's [SystemChrome]: the status bar is left out of the enabled
/// overlays while hidden; showing it again goes back to edge-to-edge, the
/// app's normal mode.
class PlatformSystemBars implements SystemBars {
  const PlatformSystemBars();

  @override
  Future<void> showStatusBar(bool visible) async {
    try {
      if (visible) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } else {
        await SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: const [SystemUiOverlay.bottom],
        );
      }
    } on PlatformException {
      // The bars stay as they are; reading is unaffected.
    } on MissingPluginException {
      // Likewise.
    }
  }
}

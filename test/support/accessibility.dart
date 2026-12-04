import 'package:flutter_test/flutter_test.dart';

/// Checks the screen on show against Flutter's Android accessibility
/// guidelines: tap targets of at least 48×48 points, every tap target
/// labelled, and text contrast of at least 4.5:1 (3:1 for large text).
///
/// [tapTargetSize] false skips the size check for a screen with selectable
/// text, whose long press (to select) the guideline counts as a target.
Future<void> expectAccessible(
  WidgetTester tester, {
  bool tapTargetSize = true,
}) async {
  final semantics = tester.ensureSemantics();
  if (tapTargetSize) {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  }
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  semantics.dispose();
}

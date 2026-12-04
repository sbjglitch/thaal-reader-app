import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/widgets/readable_width.dart';

void main() {
  test('phones in portrait get no extra sides', () {
    expect(ReadableWidth.sidesFor(390, EdgeInsets.zero), EdgeInsets.zero);
    expect(ReadableWidth.sidesFor(640, EdgeInsets.zero), EdgeInsets.zero);
  });

  test('wider screens centre the content within the readable width', () {
    expect(
      ReadableWidth.sidesFor(1280, EdgeInsets.zero),
      const EdgeInsets.symmetric(horizontal: 320),
    );
  });

  test('a cutout wider than the centring gap is kept clear', () {
    expect(
      ReadableWidth.sidesFor(700, const EdgeInsets.only(left: 48)),
      const EdgeInsets.only(left: 48, right: 30),
    );
    expect(
      ReadableWidth.sidesFor(1280, const EdgeInsets.only(left: 48)),
      const EdgeInsets.symmetric(horizontal: 320),
    );
  });
}

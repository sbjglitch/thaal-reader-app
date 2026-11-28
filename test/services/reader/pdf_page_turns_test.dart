import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/services/reader/pdf_page_turns.dart';

void main() {
  var now = DateTime(2026, 11, 27, 12);
  setUp(() => now = DateTime(2026, 11, 27, 12));
  PdfPageTurns pdf(int pages) => PdfPageTurns(pages, now: () => now);

  test('turns count from the page shown', () {
    final turns = pdf(20)..reported(5);
    expect(turns.turn(forward: true), 6);
  });

  test('without a page shown there is no jump', () {
    expect(pdf(20).turn(forward: true), isNull);
  });

  test('turns quicker than the engine reports count from the page asked', () {
    final turns = pdf(20)..reported(5);
    expect(turns.turn(forward: true), 6);
    expect(turns.turn(forward: true), 7);
    expect(turns.turn(forward: false), 6);
  });

  test('a late report of an older page does not count', () {
    final turns = pdf(20)..reported(5);
    turns.turn(forward: true);
    // Seen on Android: the new page, the old one again, then the new one.
    for (final page in [6, 5, 6]) {
      turns.reported(page);
      expect(turns.current, 6);
    }
    turns.reported(5);
    expect(turns.turn(forward: true), 7);
  });

  test('once settled, reports count again', () {
    final turns = pdf(20)..reported(5);
    turns.turn(forward: true);
    now = now.add(PdfPageTurns.settle);
    // The jump did not happen (or the engine moved on its own).
    turns.reported(5);
    expect(turns.current, 5);
  });

  test('a jump that is never reported stops counting once settled', () {
    final turns = pdf(20)..reported(5);
    turns.turn(forward: true);
    now = now.add(PdfPageTurns.settle);
    expect(turns.current, 5);
  });

  test('past the first or last page the engine turns itself', () {
    final turns = pdf(3)..reported(3);
    expect(turns.turn(forward: true), isNull);
    turns.reported(1);
    expect(turns.turn(forward: false), isNull);
  });

  test('a jump elsewhere counts from the next report', () {
    final turns = pdf(20)..reported(5);
    turns.turn(forward: true);
    turns.movedElsewhere();
    turns.reported(12);
    expect(turns.turn(forward: true), 13);
  });
}

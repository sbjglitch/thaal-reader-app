import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/features/reader/presentation/page_color_filter.dart';
import 'package:thaal/features/reader/presentation/pdf_page_filter.dart';

void main() {
  Widget filtered(ColorFilter filter, GlobalKey key) => PageColorFilter(
    filter: filter,
    identity: PdfPageFilter.none,
    child: SizedBox.expand(key: key),
  );

  int colorFilterLayers(WidgetTester tester) {
    var count = 0;
    void visit(Layer? layer) {
      while (layer != null) {
        if (layer is ColorFilterLayer) count++;
        if (layer is ContainerLayer) visit(layer.firstChild);
        layer = layer.nextSibling;
      }
    }

    visit(tester.binding.renderViews.first.debugLayer);
    return count;
  }

  testWidgets('without a change of colour, no filter layer is drawn', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(filtered(PdfPageFilter.none, key));
    expect(colorFilterLayers(tester), 0);
  });

  testWidgets('a dark page is drawn through the filter', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(filtered(PdfPageFilter.invertAll, key));
    expect(colorFilterLayers(tester), 1);
  });

  testWidgets('switching the filter keeps the child', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(filtered(PdfPageFilter.none, key));
    final child = key.currentContext!;

    await tester.pumpWidget(filtered(PdfPageFilter.keepColors, key));
    expect(colorFilterLayers(tester), 1);
    expect(identical(key.currentContext, child), isTrue);

    await tester.pumpWidget(filtered(PdfPageFilter.none, key));
    expect(colorFilterLayers(tester), 0);
    expect(identical(key.currentContext, child), isTrue);
  });
}

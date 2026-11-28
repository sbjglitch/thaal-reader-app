import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:thaal/app/router.dart';

void main() {
  late List<String> opened;

  Future<GoRouter> pumpApp(WidgetTester tester) async {
    opened = [];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  // Two opens in a row, as a quick double tap does.
                  onPressed: () {
                    openReader(context, 'a');
                    openReader(context, 'b');
                  },
                  child: const Text('double'),
                ),
                TextButton(
                  onPressed: () => openReader(context, 'c', bookmarkId: 'm'),
                  child: const Text('single'),
                ),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/reader/:bookId',
          builder: (context, state) {
            final id = state.pathParameters['bookId']!;
            final mark = state.uri.queryParameters['bookmark'];
            opened.add(mark == null ? id : '$id@$mark');
            return Scaffold(appBar: AppBar(), body: Text('reader $id'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    return router;
  }

  testWidgets('a second open while one is opening is ignored', (tester) async {
    final router = await pumpApp(tester);
    await tester.tap(find.text('double'));
    await tester.pumpAndSettle();

    expect(find.text('reader a'), findsOneWidget);
    expect(opened, ['a']);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('single'));
    await tester.pumpAndSettle();
    // Allowed again once the first reader has closed.
    expect(find.text('reader c'), findsOneWidget);
    expect(opened.last, 'c@m');
  });
}

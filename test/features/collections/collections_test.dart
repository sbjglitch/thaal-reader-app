import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/features/collections/application/collections.dart';
import 'package:thaal/features/collections/presentation/collection_details_screen.dart';
import 'package:thaal/features/collections/presentation/collections_screen.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/library/presentation/widgets/book_list_item.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/screen_sizes.dart';
import 'fake_collection_repository.dart';

Collection collection(String id, String name) =>
    Collection(id: id, name: name, createdAt: fixedTime, updatedAt: fixedTime);

LibraryItem item(String id, String title, {bool available = true}) =>
    LibraryItem(
      book: sampleBook(id: id, title: title),
      fileAvailable: available,
    );

void main() {
  group('CollectionActions', () {
    test('cleanName trims, cuts long names and rejects blank ones', () {
      expect(CollectionActions.cleanName('  Poetry  '), 'Poetry');
      expect(CollectionActions.cleanName('   '), isNull);
      final long = 'a' * 100;
      expect(
        CollectionActions.cleanName(long),
        hasLength(CollectionActions.maxNameLength),
      );
    });

    test('create stores a trimmed collection; blank names throw', () async {
      final repo = FakeCollectionRepository();
      final actions = CollectionActions(
        repo,
        clock: () => fixedTime,
        newId: () => 'c-1',
      );

      final created = await actions.create('  To read ');
      expect(created.id, 'c-1');
      expect(created.name, 'To read');
      expect(repo.collections.single.name, 'To read');
      expect(() => actions.create('  '), throwsArgumentError);
    });

    test('setMember adds and removes', () async {
      final repo = FakeCollectionRepository()..seed(collection('c', 'C'));
      final actions = CollectionActions(repo);
      await actions.setMember('c', 'b', true);
      await actions.setMember('c', 'b', true);
      expect(repo.membersOf('c'), ['b']);
      await actions.setMember('c', 'b', false);
      expect(repo.membersOf('c'), isEmpty);
    });
  });

  late FakeCollectionRepository repo;
  late List<LibraryItem> library;

  setUp(() {
    repo = FakeCollectionRepository();
    library = [
      item('a', 'Alpha'),
      item('b', 'Beta'),
      item('m', 'Missing', available: false),
    ];
  });

  Future<void> pumpApp(WidgetTester tester, {String initial = '/c'}) async {
    final router = GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
          path: '/c',
          builder: (_, _) => const CollectionsScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => CollectionDetailsScreen(
                collectionId: state.pathParameters['id']!,
              ),
            ),
          ],
        ),
        GoRoute(
          path: '/collections/:id',
          builder: (_, state) => CollectionDetailsScreen(
            collectionId: state.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: '/reader/:id',
          builder: (_, state) => Text('reader ${state.pathParameters['id']}'),
        ),
        GoRoute(
          path: '/library/books/:id',
          builder: (_, state) => Text('details ${state.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          collectionRepositoryProvider.overrideWithValue(repo),
          libraryItemsProvider.overrideWith((ref) => Stream.value(library)),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Collections tab', () {
    testWidgets('empty state creates a collection', (tester) async {
      await pumpApp(tester);
      expect(find.text('No collections yet'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'New collection'));
      await tester.pumpAndSettle();
      final create = find.widgetWithText(TextButton, 'Create');
      expect(tester.widget<TextButton>(create).onPressed, isNull);

      await tester.enterText(find.byType(TextField), '  Poetry ');
      await tester.pump();
      await tester.tap(create);
      await tester.pumpAndSettle();

      expect(find.text('Poetry'), findsOneWidget);
      expect(find.text('No books'), findsOneWidget);
    });

    testWidgets('lists collections with book counts', (tester) async {
      repo
        ..seed(collection('c1', 'Poetry'), ['a'])
        ..seed(collection('c2', 'History'), ['a', 'b']);
      await pumpApp(tester);
      await expectAccessible(tester);

      expect(find.text('1 book'), findsOneWidget);
      expect(find.text('2 books'), findsOneWidget);
      // Ordered by name.
      expect(
        tester.getTopLeft(find.text('History')).dy,
        lessThan(tester.getTopLeft(find.text('Poetry')).dy),
      );
    });

    testWidgets('renames a collection', (tester) async {
      repo.seed(collection('c1', 'Poetry'));
      await pumpApp(tester);

      await tester.tap(find.byTooltip('More for Poetry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Verse');
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.text('Verse'), findsOneWidget);
      expect(find.text('Poetry'), findsNothing);
    });

    testWidgets('delete confirms that the books stay', (tester) async {
      repo.seed(collection('c1', 'Poetry'), ['a', 'b']);
      await pumpApp(tester);

      await tester.tap(find.byTooltip('More for Poetry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('The 2 books in it stay in your library.'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(repo.collections, isEmpty);
      expect(find.text('No collections yet'), findsOneWidget);
    });

    testWidgets('a failed create is reported', (tester) async {
      repo.failWrites = true;
      await pumpApp(tester);

      await tester.tap(find.byTooltip('New collection'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Poetry');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Create'));
      await tester.pumpAndSettle();

      expect(find.text('The collection could not be created.'), findsOneWidget);
      expect(find.text('No collections yet'), findsOneWidget);
    });

    testWidgets('tapping a collection opens it', (tester) async {
      repo.seed(collection('c1', 'Poetry'), ['b']);
      await pumpApp(tester);

      await tester.tap(find.text('Poetry'));
      await tester.pumpAndSettle();

      expect(find.text('Beta'), findsOneWidget);
    });
  });

  group('Collection screen', () {
    testWidgets('lists its books in added order', (tester) async {
      repo.seed(collection('c1', 'Poetry'), ['b', 'a']);
      await pumpApp(tester, initial: '/c/c1');
      await expectAccessible(tester);

      expect(find.widgetWithText(AppBar, 'Poetry'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Beta')).dy,
        lessThan(tester.getTopLeft(find.text('Alpha')).dy),
      );
    });

    testWidgets('opens the reader, or details when the file is missing', (
      tester,
    ) async {
      repo.seed(collection('c1', 'Poetry'), ['a', 'm']);
      await pumpApp(tester, initial: '/c/c1');

      await tester.tap(find.text('Missing'));
      await tester.pumpAndSettle();
      expect(find.text('details m'), findsOneWidget);
    });

    testWidgets('empty collection adds books through the picker', (
      tester,
    ) async {
      repo.seed(collection('c1', 'Poetry'));
      await pumpApp(tester, initial: '/c/c1');
      expect(find.text('No books in this collection'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Add books'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'alp');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(CheckboxListTile, 'Beta'), findsNothing);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Alpha'));
      await tester.pumpAndSettle();

      expect(repo.membersOf('c1'), ['a']);
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, 'Alpha'),
      );
      expect(tile.value, isTrue);
    });

    testWidgets('removes a book from the collection with undo', (tester) async {
      repo.seed(collection('c1', 'Poetry'), ['a', 'b']);
      await pumpApp(tester, initial: '/c/c1');

      await tester.longPress(find.text('Alpha'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Remove from this collection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from this collection'));
      await tester.pumpAndSettle();

      expect(repo.membersOf('c1'), ['b']);
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('Removed from “Poetry”.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(repo.membersOf('c1'), ['b', 'a']);
    });

    testWidgets('deleting it returns to the list', (tester) async {
      repo.seed(collection('c1', 'Poetry'));
      await pumpApp(tester);
      await tester.tap(find.text('Poetry'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More for Poetry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('No collections yet'), findsOneWidget);
    });

    testWidgets('an unknown collection says it was deleted', (tester) async {
      await pumpApp(tester, initial: '/c/gone');
      expect(find.text('Collection not found'), findsOneWidget);
    });
  });

  group('Add to collection', () {
    testWidgets('the book menu toggles membership and creates new ones', (
      tester,
    ) async {
      repo
        ..seed(collection('c1', 'Poetry'), ['a'])
        ..seed(collection('c2', 'History'), ['a']);
      await pumpApp(tester, initial: '/c/c1');

      await tester.longPress(find.text('Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to collection…'));
      await tester.pumpAndSettle();

      final history = find.widgetWithText(CheckboxListTile, 'History');
      expect(tester.widget<CheckboxListTile>(history).value, isTrue);
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(repo.membersOf('c2'), isEmpty);
      expect(tester.widget<CheckboxListTile>(history).value, isFalse);

      await tester.tap(find.text('New collection'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Favourites');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Create'));
      await tester.pumpAndSettle();

      final created = repo.collections.firstWhere(
        (c) => c.name == 'Favourites',
      );
      expect(repo.membersOf(created.id), ['a']);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'Favourites'),
            )
            .value,
        isTrue,
      );
    });
  });

  group('Small phone with large text', () {
    setUp(() {
      library = [item('a', longTitle), item('b', 'Beta')];
    });

    testWidgets('the empty state fits', (tester) async {
      useSmallPhoneWithLargeText(tester);
      await pumpApp(tester);
      expect(find.text('No collections yet'), findsOneWidget);
    });

    testWidgets('a list with a long name fits', (tester) async {
      useSmallPhoneWithLargeText(tester);
      repo.seed(collection('c1', longTitle.substring(0, 60)), ['a', 'b']);
      await pumpApp(tester);
      expect(find.text('2 books'), findsOneWidget);
    });

    testWidgets('a collection, its picker and the book menu fit', (
      tester,
    ) async {
      useSmallPhoneWithLargeText(tester);
      repo
        ..seed(collection('c1', longTitle.substring(0, 60)), ['a'])
        ..seed(collection('c2', 'History'));
      await pumpApp(tester, initial: '/c/c2');
      expect(find.text('No books in this collection'), findsOneWidget);
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Add books'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add books'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(CheckboxListTile, longTitle), findsOneWidget);

      await pumpApp(tester, initial: '/c/c1');
      await tester.longPress(find.text(longTitle));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add to collection…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to collection…'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(CheckboxListTile, 'History'), findsOneWidget);
    });
  });

  testWidgets('on a tablet both screens keep to the readable width', (
    tester,
  ) async {
    useTablet(tester);
    repo.seed(collection('c1', 'Poetry'), ['a', 'b']);
    await pumpApp(tester);
    expectReadableWidth(tester, find.byType(CollectionTile));
    await pumpApp(tester, initial: '/c/c1');
    expectReadableWidth(tester, find.byType(BookListItem));
  });
}

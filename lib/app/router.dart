import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/app_error_state.dart';
import '../features/collections/presentation/collection_details_screen.dart';
import '../features/collections/presentation/collections_screen.dart';
import '../features/library/presentation/book_details_screen.dart';
import '../features/library/presentation/edit_book_screen.dart';
import '../features/library/presentation/library_screen.dart';
import '../features/reader/application/reader_controller.dart';
import '../features/reader/presentation/reader_screen.dart';
import '../features/saved/presentation/saved_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import 'app_shell.dart';

/// Central route names and paths (ADR-006). Routes that need data take stable
/// identifiers such as a book ID, never domain objects.
abstract final class AppRoutes {
  static const library = (name: 'library', path: '/library');
  static const collections = (name: 'collections', path: '/collections');
  static const saved = (name: 'saved', path: '/saved');
  static const settings = (name: 'settings', path: '/settings');

  /// Book details, nested under the library so back returns to it.
  static const bookDetails = (name: 'bookDetails', path: 'books/:bookId');

  /// One collection's books, nested under the collections tab.
  static const collectionDetails = (
    name: 'collectionDetails',
    path: ':collectionId',
  );

  /// Full-screen reader, outside the bottom-navigation shell (UI/UX §6.1).
  static const reader = (name: 'reader', path: '/reader/:bookId');

  /// Editing a book's details, full screen above the tabs.
  static const bookEdit = (name: 'bookEdit', path: '/edit-book/:bookId');

  static String bookEditLocation(String bookId) =>
      '/edit-book/${Uri.encodeComponent(bookId)}';

  /// Opens [bookId] at its saved position, or at [bookmarkId], [quoteId]
  /// or the saved word [wordId] when given.
  static String readerLocation(
    String bookId, {
    String? bookmarkId,
    String? quoteId,
    String? wordId,
  }) {
    final query = {'bookmark': ?bookmarkId, 'quote': ?quoteId, 'word': ?wordId};
    return Uri(
      path: '/reader/$bookId',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  static String bookDetailsLocation(String bookId) =>
      '${library.path}/books/${Uri.encodeComponent(bookId)}';

  static String collectionDetailsLocation(String collectionId) =>
      '${collections.path}/${Uri.encodeComponent(collectionId)}';

  static const initialLocation = '/library';
}

/// Routers with a reader open or opening, so a second open is ignored.
final Expando<bool> _readerOpen = Expando('readerOpen');

/// Opens [bookId] in the reader, or at [bookmarkId], [quoteId] or the
/// saved word [wordId] when given. Ignored while
/// a reader is already open or opening, so a quick second tap cannot stack
/// two readers: the app has one reader session at a time.
Future<void> openReader(
  BuildContext context,
  String bookId, {
  String? bookmarkId,
  String? quoteId,
  String? wordId,
}) async {
  final router = GoRouter.of(context);
  if (_readerOpen[router] ?? false) return;
  _readerOpen[router] = true;
  try {
    await router.push<void>(
      AppRoutes.readerLocation(
        bookId,
        bookmarkId: bookmarkId,
        quoteId: quoteId,
        wordId: wordId,
      ),
    );
  } finally {
    _readerOpen[router] = null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.initialLocation,
    routes: [
      GoRoute(
        name: AppRoutes.reader.name,
        path: AppRoutes.reader.path,
        builder: (context, state) => ReaderScreen(
          request: ReaderRequest(
            state.pathParameters['bookId']!,
            bookmarkId: state.uri.queryParameters['bookmark'],
            quoteId: state.uri.queryParameters['quote'],
            wordId: state.uri.queryParameters['word'],
          ),
        ),
      ),
      GoRoute(
        name: AppRoutes.bookEdit.name,
        path: AppRoutes.bookEdit.path,
        builder: (context, state) =>
            EditBookScreen(bookId: state.pathParameters['bookId']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          _branch(
            AppRoutes.library,
            (_) => const LibraryScreen(),
            routes: [
              GoRoute(
                name: AppRoutes.bookDetails.name,
                path: AppRoutes.bookDetails.path,
                builder: (context, state) =>
                    BookDetailsScreen(bookId: state.pathParameters['bookId']!),
              ),
            ],
          ),
          _branch(
            AppRoutes.collections,
            (_) => const CollectionsScreen(),
            routes: [
              GoRoute(
                name: AppRoutes.collectionDetails.name,
                path: AppRoutes.collectionDetails.path,
                builder: (context, state) => CollectionDetailsScreen(
                  collectionId: state.pathParameters['collectionId']!,
                ),
              ),
            ],
          ),
          _branch(AppRoutes.saved, (_) => const SavedScreen()),
          _branch(AppRoutes.settings, (_) => const SettingsScreen()),
        ],
      ),
    ],
    errorBuilder: (context, state) => const _RouteNotFoundScreen(),
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(
  ({String name, String path}) route,
  WidgetBuilder screen, {
  List<RouteBase> routes = const [],
}) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        name: route.name,
        path: route.path,
        builder: (context, state) => screen(context),
        routes: routes,
      ),
    ],
  );
}

class _RouteNotFoundScreen extends StatelessWidget {
  const _RouteNotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: AppErrorState(
        title: 'Page not found',
        message: 'This screen does not exist.',
        retryLabel: 'Go to library',
        onRetry: () => context.go(AppRoutes.library.path),
      ),
    );
  }
}

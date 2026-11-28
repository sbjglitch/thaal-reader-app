import 'package:flutter/services.dart';
import 'package:flutter_readium/flutter_readium.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/logging/app_logger.dart';
import '../data/database/app_database.dart';
import '../data/preferences/app_preferences_store.dart';
import '../data/preferences/backup_preferences.dart';
import '../data/preferences/reader_preferences_store.dart';
import '../data/repositories/drift_book_repository.dart';
import '../data/repositories/drift_bookmark_repository.dart';
import '../data/repositories/drift_collection_repository.dart';
import '../data/repositories/drift_highlight_repository.dart';
import '../data/repositories/drift_library_snapshot_repository.dart';
import '../data/repositories/drift_quote_repository.dart';
import '../data/repositories/drift_reading_progress_repository.dart';
import '../data/repositories/drift_vocabulary_repository.dart';
import '../domain/repositories/book_repository.dart';
import '../domain/repositories/bookmark_repository.dart';
import '../domain/repositories/collection_repository.dart';
import '../domain/repositories/highlight_repository.dart';
import '../domain/repositories/library_snapshot_repository.dart';
import '../domain/repositories/quote_repository.dart';
import '../domain/repositories/reading_progress_repository.dart';
import '../domain/repositories/vocabulary_repository.dart';
import '../domain/services/dictionary.dart';
import '../domain/services/pdf_page_renderer.dart';
import '../domain/services/publication_inspector.dart';
import '../services/backup/backup_export_service.dart';
import '../services/backup/backup_format.dart';
import '../services/backup/backup_restore_service.dart';
import '../services/backup/backup_saver.dart';
import '../services/dictionary/sqlite_dictionary.dart';
import '../services/import/document_picker.dart';
import '../services/import/import_service.dart';
import '../services/library/book_cover_service.dart';
import '../services/library/book_removal_service.dart';
import '../services/library/ui_cover_image_processor.dart';
import '../services/platform/android_pdf_page_renderer.dart';
import '../services/platform/screen_brightness.dart';
import '../services/platform/system_bars.dart';
import '../services/reader/publication_reader.dart';
import '../services/reader/readium_publication_inspector.dart';
import '../services/reader/readium_publication_reader.dart';
import '../services/storage/library_storage.dart';

// Composition root. Features depend on the domain contracts exposed here;
// only this file knows the Drift-backed implementations.

/// App-wide logger. Bootstrap overrides this with the instance it uses for
/// global error handlers, so there is a single logger per app run.
final appLoggerProvider = Provider<AppLogger>((ref) => AppLogger());

/// The app's version as shown in Settings, e.g. "1.0.0 (3)".
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

/// The opened database. Bootstrap (or a test) must override this.
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('appDatabaseProvider is not overridden'),
);

/// The opened library storage. Bootstrap (or a test) must override this.
final libraryStorageProvider = Provider<LibraryStorage>(
  (ref) => throw UnimplementedError('libraryStorageProvider is not overridden'),
);

/// Small global settings (CLAUDE.md §5). Bootstrap (or a test) must override
/// this with a loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('sharedPreferencesProvider is not overridden'),
);

final appPreferencesStoreProvider = Provider<AppPreferencesStore>(
  (ref) => AppPreferencesStore(ref.watch(sharedPreferencesProvider)),
);

final readerPreferencesStoreProvider = Provider<ReaderPreferencesStore>(
  (ref) => ReaderPreferencesStore(ref.watch(sharedPreferencesProvider)),
);

final bookRepositoryProvider = Provider<BookRepository>(
  (ref) => DriftBookRepository(ref.watch(appDatabaseProvider)),
);

final readingProgressRepositoryProvider = Provider<ReadingProgressRepository>(
  (ref) => DriftReadingProgressRepository(ref.watch(appDatabaseProvider)),
);

final bookmarkRepositoryProvider = Provider<BookmarkRepository>(
  (ref) => DriftBookmarkRepository(ref.watch(appDatabaseProvider)),
);

final highlightRepositoryProvider = Provider<HighlightRepository>(
  (ref) => DriftHighlightRepository(ref.watch(appDatabaseProvider)),
);

final quoteRepositoryProvider = Provider<QuoteRepository>(
  (ref) => DriftQuoteRepository(ref.watch(appDatabaseProvider)),
);

final vocabularyRepositoryProvider = Provider<VocabularyRepository>(
  (ref) => DriftVocabularyRepository(ref.watch(appDatabaseProvider)),
);

/// The bundled offline dictionary, unpacked into app-private storage on its
/// first look-up.
final dictionaryProvider = Provider<Dictionary>((ref) {
  final dictionary = SqliteDictionary(
    directory: getApplicationSupportDirectory,
    loadAsset: () => rootBundle.load(SqliteDictionary.assetPath),
    logger: ref.watch(appLoggerProvider),
  );
  ref.onDispose(dictionary.close);
  return dictionary;
});

final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => DriftCollectionRepository(ref.watch(appDatabaseProvider)),
);

/// The plugin instance. Only reader-service adapters may use it
/// (ADR-012); features depend on app-owned contracts instead.
final readiumProvider = Provider<FlutterReadium>((ref) => FlutterReadium());

/// The single reader engine session (READER_ENGINE_SPECIFICATION.md §5.3).
final publicationReaderProvider = Provider<PublicationReader>(
  (ref) => ReadiumPublicationReader(ref.watch(readiumProvider)),
);

final locatorInterpreterProvider = Provider<LocatorInterpreter>(
  (ref) => const ReadiumLocatorInterpreter(),
);

final publicationInspectorProvider = Provider<PublicationInspector>((ref) {
  final reader = ref.watch(publicationReaderProvider);
  return ReadiumPublicationInspector(
    ref.watch(readiumProvider),
    readerIsOpen: () => reader.isOpen,
  );
});

final documentPickerProvider = Provider<DocumentPicker>(
  (ref) => const FilePickerDocumentPicker(),
);

final importServiceProvider = Provider<ImportService>(
  (ref) => ImportService(
    storage: ref.watch(libraryStorageProvider),
    books: ref.watch(bookRepositoryProvider),
    inspector: ref.watch(publicationInspectorProvider),
    logger: ref.watch(appLoggerProvider),
  ),
);

final bookRemovalServiceProvider = Provider<BookRemovalService>(
  (ref) => BookRemovalService(
    storage: ref.watch(libraryStorageProvider),
    books: ref.watch(bookRepositoryProvider),
    logger: ref.watch(appLoggerProvider),
  ),
);

final pdfPageRendererProvider = Provider<PdfPageRenderer>(
  (ref) => const AndroidPdfPageRenderer(),
);

final bookCoverServiceProvider = Provider<BookCoverService>(
  (ref) => BookCoverService(
    storage: ref.watch(libraryStorageProvider),
    books: ref.watch(bookRepositoryProvider),
    images: const UiCoverImageProcessor(),
    pages: ref.watch(pdfPageRendererProvider),
    inspector: ref.watch(publicationInspectorProvider),
    logger: ref.watch(appLoggerProvider),
  ),
);

final librarySnapshotRepositoryProvider = Provider<LibrarySnapshotRepository>(
  (ref) => DriftLibrarySnapshotRepository(ref.watch(appDatabaseProvider)),
);

final screenBrightnessProvider = Provider<ScreenBrightness>(
  (ref) => const PlatformScreenBrightness(),
);

final systemBarsProvider = Provider<SystemBars>(
  (ref) => const PlatformSystemBars(),
);

final backupSaverProvider = Provider<BackupSaver>(
  (ref) => const PlatformBackupSaver(),
);

final backupExportServiceProvider = Provider<BackupExportService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return BackupExportService(
    snapshots: ref.watch(librarySnapshotRepositoryProvider),
    storage: ref.watch(libraryStorageProvider),
    saver: ref.watch(backupSaverProvider),
    appInfo: () async {
      final info = await PackageInfo.fromPlatform();
      return BackupAppInfo(
        name: info.appName,
        version: info.version,
        buildNumber: info.buildNumber,
      );
    },
    readPreferences: () => BackupPreferences.read(prefs),
    logger: ref.watch(appLoggerProvider),
  );
});

final backupRestoreServiceProvider = Provider<BackupRestoreService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return BackupRestoreService(
    snapshots: ref.watch(librarySnapshotRepositoryProvider),
    books: ref.watch(bookRepositoryProvider),
    storage: ref.watch(libraryStorageProvider),
    applyPreferences: prefs.applyBackupPreferences,
    logger: ref.watch(appLoggerProvider),
  );
});

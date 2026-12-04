import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import '../../core/logging/app_logger.dart';
import '../../domain/entities/dictionary_entry.dart';
import '../../domain/services/dictionary.dart';

/// The bundled Open English WordNet dictionary, read with SQLite on a
/// background isolate (READER_ENGINE_SPECIFICATION.md §11.6).
///
/// The app carries it compressed. On the first look-up it is unpacked into
/// `dictionary/` under [directory] (written to a `.part` file, then
/// renamed, so a half-written file is never opened), and kept there. Files
/// of other dictionary versions in that folder are deleted then.
class SqliteDictionary implements Dictionary {
  SqliteDictionary({
    required this._directory,
    required this._loadAsset,
    required this._logger,
  });

  /// The asset, built by tool/build_dictionary.py.
  static const assetPath = 'assets/dictionary/oewn-2025.sqlite.gz';
  static const fileName = 'oewn-2025.sqlite';

  final Future<Directory> Function() _directory;
  final Future<ByteData> Function() _loadAsset;
  final AppLogger _logger;
  Future<QueryExecutor>? _opening;
  bool _closed = false;

  @override
  Future<List<DictionaryEntry>> lookUp(String key) async {
    final watch = Stopwatch()..start();
    final db = await _database();
    final List<DictionaryEntry> entries;
    try {
      entries = await _find(db, key);
    } on Object catch (error) {
      _logger.warning('dictionary.lookup_failed', error: error);
      throw const DictionaryUnavailable('query');
    }
    _logger.debug(
      'dictionary.lookup',
      fields: {'entries': entries.length, 'ms': watch.elapsedMilliseconds},
    );
    return entries;
  }

  Future<List<DictionaryEntry>> _find(QueryExecutor db, String key) async {
    final irregular = [
      for (final row in await db.runSelect(
        'SELECT lemma FROM forms WHERE form = ?',
        [key],
      ))
        row['lemma']! as String,
    ];
    final candidates = <String>{
      key,
      ...irregular,
      if (!key.contains(' ')) ...regularBaseForms(key),
    }.toList();
    final rows = await db.runSelect(
      'SELECT s.word, s.synset, s.written, y.pos, y.definition, y.example '
      'FROM senses s JOIN synsets y ON y.id = s.synset '
      'WHERE s.word IN (${_marks(candidates.length)}) '
      'ORDER BY s.word, s.rank',
      candidates,
    );
    if (rows.isEmpty) return const [];

    final synsets = {for (final row in rows) row['synset']! as int};
    final members = <int, List<String>>{};
    for (final row in await db.runSelect(
      'SELECT synset, word, written FROM senses '
      'WHERE synset IN (${_marks(synsets.length)}) ORDER BY rank',
      synsets.toList(),
    )) {
      members
          .putIfAbsent(row['synset']! as int, () => [])
          .add((row['written'] as String?) ?? row['word']! as String);
    }

    final byWord = <String, List<Map<String, Object?>>>{};
    for (final row in rows) {
      byWord.putIfAbsent(row['word']! as String, () => []).add(row);
    }
    return [
      for (final word in candidates)
        if (byWord[word] case final senses?) _entry(word, senses, members),
    ];
  }

  DictionaryEntry _entry(
    String word,
    List<Map<String, Object?>> senses,
    Map<int, List<String>> members,
  ) {
    final headword = (senses.first['written'] as String?) ?? word;
    return DictionaryEntry(
      headword: headword,
      meanings: [
        for (final sense in senses)
          WordMeaning(
            wordClass: switch (sense['pos']) {
              'v' => WordClass.verb,
              'a' => WordClass.adjective,
              'r' => WordClass.adverb,
              _ => WordClass.noun,
            },
            definition: sense['definition']! as String,
            example: sense['example'] as String?,
            synonyms: [
              for (final other
                  in members[sense['synset']! as int] ?? const <String>[])
                if (other.toLowerCase() != word) other,
            ],
          ),
      ],
    );
  }

  static String _marks(int count) => List.filled(count, '?').join(', ');

  Future<QueryExecutor> _database() {
    if (_closed) throw StateError('dictionary is closed');
    final opening = _opening ??= _open();
    // A failed open is tried again on the next look-up.
    opening.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_opening, opening)) _opening = null;
      },
    );
    return opening;
  }

  Future<QueryExecutor> _open() async {
    final watch = Stopwatch()..start();
    final File file;
    try {
      final folder = Directory(p.join((await _directory()).path, 'dictionary'));
      file = File(p.join(folder.path, fileName));
      if (!await file.exists()) await _unpack(folder, file);
    } on Object catch (error) {
      _logger.warning('dictionary.prepare_failed', error: error);
      throw DictionaryUnavailable(
        error is FileSystemException ? 'storage' : 'prepare',
      );
    }
    final executor = NativeDatabase.createInBackground(
      file,
      enableMigrations: false,
      setup: (db) => db.execute('PRAGMA query_only = ON'),
    );
    try {
      await executor.ensureOpen(const _ReadOnly());
    } on Object catch (error) {
      _logger.warning('dictionary.open_failed', error: error);
      unawaited(executor.close());
      throw const DictionaryUnavailable('open');
    }
    _logger.info(
      'dictionary.opened',
      fields: {'ms': watch.elapsedMilliseconds},
    );
    return executor;
  }

  Future<void> _unpack(Directory folder, File file) async {
    await folder.create(recursive: true);
    // Older versions and unfinished unpacking.
    await for (final old in folder.list()) {
      if (old is File) await old.delete();
    }
    final packed = await _loadAsset();
    final bytes = packed.buffer.asUint8List(
      packed.offsetInBytes,
      packed.lengthInBytes,
    );
    final part = '${file.path}.part';
    await Isolate.run(() {
      File(part).writeAsBytesSync(gzip.decode(bytes), flush: true);
    });
    await File(part).rename(file.path);
  }

  Future<void> close() async {
    _closed = true;
    final opening = _opening;
    _opening = null;
    if (opening == null) return;
    try {
      await (await opening).close();
    } on Object {
      // It never opened.
    }
  }
}

/// Opens the file as it is: no schema version is read or written.
class _ReadOnly implements QueryExecutorUser {
  const _ReadOnly();

  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) =>
      Future.value();
}

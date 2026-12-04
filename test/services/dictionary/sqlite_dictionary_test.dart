import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/logging/app_logger.dart';
import 'package:thaal/domain/entities/dictionary_entry.dart';
import 'package:thaal/domain/services/dictionary.dart';
import 'package:thaal/services/dictionary/sqlite_dictionary.dart';

/// A small dictionary in the layout tool/build_dictionary.py writes.
Future<Uint8List> _packedDictionary(Directory scratch) async {
  final file = File('${scratch.path}/source.sqlite');
  final db = NativeDatabase(file, enableMigrations: false);
  await db.ensureOpen(const _Plain());
  for (final statement in const [
    'CREATE TABLE synsets (id INTEGER PRIMARY KEY, pos TEXT NOT NULL, '
        'definition TEXT NOT NULL, example TEXT)',
    'CREATE TABLE senses (word TEXT NOT NULL, rank INTEGER NOT NULL, '
        'synset INTEGER NOT NULL, written TEXT, '
        'PRIMARY KEY (word, rank, synset)) WITHOUT ROWID',
    'CREATE TABLE forms (form TEXT NOT NULL, lemma TEXT NOT NULL, '
        'PRIMARY KEY (form, lemma)) WITHOUT ROWID',
    "INSERT INTO synsets VALUES (1, 'a', 'lasting a very short time', "
        "'the ephemeral joys of childhood')",
    "INSERT INTO synsets VALUES (2, 'n', 'anything short-lived', NULL)",
    "INSERT INTO synsets VALUES (3, 'v', 'move fast on foot', NULL)",
    "INSERT INTO synsets VALUES (4, 'n', 'a written work', NULL)",
    "INSERT INTO synsets VALUES (5, 'n', 'the capital of England', NULL)",
    "INSERT INTO senses VALUES ('ephemeral', 0, 1, NULL)",
    "INSERT INTO senses VALUES ('ephemeral', 1, 2, NULL)",
    "INSERT INTO senses VALUES ('transient', 0, 1, NULL)",
    "INSERT INTO senses VALUES ('short-lived', 1, 1, NULL)",
    "INSERT INTO senses VALUES ('run', 0, 3, NULL)",
    "INSERT INTO senses VALUES ('book', 0, 4, NULL)",
    "INSERT INTO senses VALUES ('london', 0, 5, 'London')",
    "INSERT INTO forms VALUES ('ran', 'run')",
  ]) {
    await db.runCustom(statement);
  }
  await db.close();
  return Uint8List.fromList(gzip.encode(await file.readAsBytes()));
}

void main() {
  late Directory scratch;
  late Directory support;
  late Uint8List packed;
  late int loads;
  late SqliteDictionary dictionary;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('dictionary');
    support = Directory('${scratch.path}/support');
    packed = await _packedDictionary(scratch);
    loads = 0;
    dictionary = SqliteDictionary(
      directory: () async => support,
      loadAsset: () async {
        loads++;
        return ByteData.sublistView(packed);
      },
      logger: AppLogger(sink: (_) {}),
    );
  });
  tearDown(() async {
    await dictionary.close();
    await scratch.delete(recursive: true);
  });

  test('finds a word with its meanings, examples and synonyms', () async {
    final entries = await dictionary.lookUp('ephemeral');
    final entry = entries.single;
    expect(entry.headword, 'ephemeral');
    expect(entry.meanings.map((m) => m.wordClass), [
      WordClass.adjective,
      WordClass.noun,
    ]);
    final first = entry.meanings.first;
    expect(first.definition, 'lasting a very short time');
    expect(first.example, 'the ephemeral joys of childhood');
    expect(first.synonyms, unorderedEquals(['transient', 'short-lived']));
    expect(entry.meanings.last.synonyms, isEmpty);
  });

  test('irregular and regular forms find their base word', () async {
    expect((await dictionary.lookUp('ran')).single.headword, 'run');
    expect((await dictionary.lookUp('books')).single.headword, 'book');
  });

  test('keeps a headword as it is printed', () async {
    expect((await dictionary.lookUp('london')).single.headword, 'London');
  });

  test('an unknown word has no entries', () async {
    expect(await dictionary.lookUp('zzyzx'), isEmpty);
  });

  test('is unpacked once, then reused, old versions removed', () async {
    final folder = Directory('${support.path}/dictionary');
    await folder.create(recursive: true);
    await File('${folder.path}/oewn-2024.sqlite').writeAsString('old');
    await File('${folder.path}/oewn-2025.sqlite.part').writeAsString('half');

    await dictionary.lookUp('run');
    await dictionary.lookUp('book');
    expect(loads, 1);
    expect(folder.listSync().map((f) => f.uri.pathSegments.last), [
      SqliteDictionary.fileName,
    ]);

    // A new session finds the unpacked file and does not unpack again.
    await dictionary.close();
    dictionary = SqliteDictionary(
      directory: () async => support,
      loadAsset: () async {
        loads++;
        return ByteData.sublistView(packed);
      },
      logger: AppLogger(sink: (_) {}),
    );
    expect(await dictionary.lookUp('run'), hasLength(1));
    expect(loads, 1);
  });

  test('a damaged asset is reported, and tried again next time', () async {
    var damaged = true;
    await dictionary.close();
    dictionary = SqliteDictionary(
      directory: () async => support,
      loadAsset: () async => damaged
          ? ByteData.sublistView(Uint8List.fromList([1, 2, 3]))
          : ByteData.sublistView(packed),
      logger: AppLogger(sink: (_) {}),
    );
    await expectLater(
      dictionary.lookUp('run'),
      throwsA(isA<DictionaryUnavailable>()),
    );
    expect(
      File('${support.path}/dictionary/${SqliteDictionary.fileName}')
          .existsSync(),
      isFalse,
    );
    damaged = false;
    expect(await dictionary.lookUp('run'), hasLength(1));
  });

  test('the bundled dictionary finds words and their forms', () async {
    await dictionary.close();
    final asset = await File(SqliteDictionary.assetPath).readAsBytes();
    dictionary = SqliteDictionary(
      directory: () async => support,
      loadAsset: () async => ByteData.sublistView(asset),
      logger: AppLogger(sink: (_) {}),
    );
    final ephemeral = (await dictionary.lookUp('ephemeral')).first;
    expect(ephemeral.meanings.first.definition, contains('short time'));
    expect(ephemeral.meanings.first.synonyms, contains('transient'));
    expect(
      (await dictionary.lookUp('mice')).map((e) => e.headword),
      contains('mouse'),
    );
    expect(
      (await dictionary.lookUp('walked')).map((e) => e.headword),
      contains('walk'),
    );
    expect(await dictionary.lookUp('give up'), isNotEmpty);
  });

  test('looked-up words are never logged', () async {
    final lines = <String>[];
    await dictionary.close();
    dictionary = SqliteDictionary(
      directory: () async => support,
      loadAsset: () async => ByteData.sublistView(packed),
      logger: AppLogger(sink: (record) => lines.add(record.toString())),
    );
    await dictionary.lookUp('ephemeral');
    await dictionary.lookUp('zzyzx');
    expect(lines.join('\n'), isNot(contains('ephemeral')));
    expect(lines.join('\n'), isNot(contains('zzyzx')));
  });
}

class _Plain implements QueryExecutorUser {
  const _Plain();

  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) =>
      Future.value();
}

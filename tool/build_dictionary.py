"""Builds the app's bundled English dictionary from Open English WordNet.

Usage, from the repository root, with the release file downloaded from
https://github.com/globalwordnet/english-wordnet/releases (the plain
edition, not "plus"):

    python3 -I tool/build_dictionary.py english-wordnet-2025.xml.gz

Writes assets/dictionary/oewn-2025.sqlite.gz, a read-only SQLite file
(READER_ENGINE_SPECIFICATION.md §11.6):

    synsets (id, pos, definition, example)   one meaning each
    senses  (word, rank, synset, written)    lower-case word -> meanings;
                                             written is the form as
                                             printed when it differs
    forms   (form, lemma)                    irregular forms (ate -> eat)

Only the Python standard library is used. The input is untrusted data:
it is parsed, never executed, and external entities are not resolved.
"""

import gzip
import os
import sqlite3
import sys
import tempfile
import xml.etree.ElementTree as ET

OUTPUT = os.path.join('assets', 'dictionary', 'oewn-2025.sqlite.gz')
# Satellite adjectives ('s') are adjectives to the reader.
POS = {'n': 'n', 'v': 'v', 'a': 'a', 's': 'a', 'r': 'r'}


def read(source):
    synsets, senses, forms = {}, [], set()
    with gzip.open(source, 'rb') as f:
        for _, el in ET.iterparse(f, events=('end',)):
            if el.tag == 'LexicalEntry':
                written = el.find('Lemma').get('writtenForm')
                word = written.lower()
                for rank, sense in enumerate(el.findall('Sense')):
                    senses.append((word, rank, sense.get('synset'),
                                   None if written == word else written))
                for form in el.findall('Form'):
                    forms.add((form.get('writtenForm').lower(), word))
                el.clear()
            elif el.tag == 'Synset':
                definition = el.find('Definition')
                example = el.find('Example')
                synsets[el.get('id')] = (
                    POS[el.get('partOfSpeech')],
                    definition.text if definition is not None else '',
                    example.text if example is not None else None,
                )
                el.clear()
    return synsets, senses, forms


def write(synsets, senses, forms, path):
    ids = {key: n for n, key in enumerate(sorted(synsets), 1)}
    db = sqlite3.connect(path, isolation_level=None)
    db.executescript('''
        PRAGMA user_version = 1;
        CREATE TABLE synsets (id INTEGER PRIMARY KEY, pos TEXT NOT NULL,
          definition TEXT NOT NULL, example TEXT);
        CREATE TABLE senses (word TEXT NOT NULL, rank INTEGER NOT NULL,
          synset INTEGER NOT NULL, written TEXT,
          PRIMARY KEY (word, rank, synset)) WITHOUT ROWID;
        CREATE TABLE forms (form TEXT NOT NULL, lemma TEXT NOT NULL,
          PRIMARY KEY (form, lemma)) WITHOUT ROWID;
        BEGIN;
    ''')
    db.executemany('INSERT INTO synsets VALUES (?, ?, ?, ?)',
                   [(ids[key], *value) for key, value in synsets.items()])
    db.executemany('INSERT OR IGNORE INTO senses VALUES (?, ?, ?, ?)',
                   [(word, rank, ids[synset], written)
                    for word, rank, synset, written in senses
                    if synset in ids])
    db.executemany('INSERT INTO forms VALUES (?, ?)', sorted(forms))
    db.execute('CREATE INDEX senses_synset ON senses (synset)')
    db.execute('COMMIT')
    db.execute('VACUUM')
    db.close()


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    synsets, senses, forms = read(sys.argv[1])
    with tempfile.TemporaryDirectory() as scratch:
        database = os.path.join(scratch, 'dictionary.sqlite')
        write(synsets, senses, forms, database)
        os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
        # mtime=0 keeps the output identical for identical input.
        with open(database, 'rb') as raw, open(OUTPUT, 'wb') as out:
            with gzip.GzipFile(fileobj=out, mode='wb', compresslevel=9,
                               mtime=0, filename='') as packed:
                packed.write(raw.read())
    print(f'{len(synsets)} meanings, {len(senses)} senses, '
          f'{len(forms)} forms -> {OUTPUT} '
          f'({os.path.getsize(OUTPUT)} bytes)')


if __name__ == '__main__':
    main()

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Reado works offline and sends nothing anywhere (CLAUDE.md §7). These
/// checks fail when app code or a new dependency could reach the network,
/// so that change is made on purpose and with the user's approval.
void main() {
  final sources = [
    for (final entity in Directory('lib').listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart')) entity,
  ];

  test('the app code is found', () {
    expect(sources.length, greaterThan(50));
  });

  test('no app code opens a network connection', () {
    // Ways Dart code reaches the network, by import or by call.
    final network = RegExp(
      r'''import\s+['"]package:(http|dio|url_launcher|web_socket_channel|'''
      r'''firebase_[a-z_]+|sentry[a-z_]*|connectivity_plus)[/'"]'''
      r'|\bHttpClient\s*\('
      r'|\bHttpServer\s*\.'
      r'|\b(Raw)?(Secure)?Socket\s*\.\s*(connect|startConnect)'
      r'|\bRawDatagramSocket\b'
      r'|\bWebSocket\s*\.\s*connect'
      r'|\bInternetAddress\s*\.\s*lookup'
      r'|\blaunchUrl\s*\(',
    );
    final found = [
      for (final file in sources)
        for (final (index, line) in file.readAsLinesSync().indexed)
          if (network.hasMatch(line)) '${file.path}:${index + 1}: $line',
    ];
    expect(found, isEmpty);
  });

  test('the app depends only on the reviewed packages', () {
    // None of these reach the network. Adding a package means reviewing
    // what it does, then adding it here.
    const reviewed = {
      'archive',
      'crypto',
      'drift',
      'file_picker',
      'flutter',
      'flutter_readium',
      'flutter_riverpod',
      'go_router',
      'package_info_plus',
      'path',
      'path_provider',
      'shared_preferences',
    };
    expect(_dependencies(File('pubspec.yaml').readAsLinesSync()), reviewed);
  });
}

/// The names under the top-level `dependencies:` key of a pubspec.
Set<String> _dependencies(List<String> lines) {
  final names = <String>{};
  var inside = false;
  for (final line in lines) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    if (!line.startsWith(' ')) {
      inside = line.startsWith('dependencies:');
      continue;
    }
    final entry = RegExp(r'^  ([a-z0-9_]+):').firstMatch(line);
    if (inside && entry != null) names.add(entry.group(1)!);
  }
  return names;
}

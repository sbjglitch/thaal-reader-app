import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../domain/entities/dictionary_entry.dart';

/// The dictionary's entries for a key from `dictionaryKey`.
final lookUpProvider = FutureProvider.autoDispose
    .family<List<DictionaryEntry>, String>(
      (ref, key) => ref.watch(dictionaryProvider).lookUp(key),
    );

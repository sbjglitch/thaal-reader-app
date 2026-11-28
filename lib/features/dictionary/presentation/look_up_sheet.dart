import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../app/theme/app_text_tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../domain/entities/dictionary_entry.dart';
import '../../../domain/entities/reading_data.dart';
import '../../../domain/services/dictionary.dart';
import '../../vocabulary/application/vocabulary.dart';
import '../application/look_up.dart';

/// Shows the dictionary's meanings of [selection] over the page, like
/// Look Up on a Mac (UI/UX §7.3). Each word shown can be saved to the
/// vocabulary, with [source] when given.
Future<void> showLookUp(
  BuildContext context,
  String selection, {
  VocabularySource? source,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => LookUpSheet(selection: selection, source: source),
);

class LookUpSheet extends ConsumerWidget {
  const LookUpSheet({super.key, required this.selection, this.source});

  final String selection;
  final VocabularySource? source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = dictionaryKey(selection);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        if (key == null) {
          return const AppEmptyState(
            icon: Icons.short_text,
            title: 'Select a word',
            message: 'Select a single word or a short phrase to look it up.',
          );
        }
        return switch (ref.watch(lookUpProvider(key))) {
          AsyncData(value: final entries) when entries.isEmpty => AppEmptyState(
            icon: Icons.search_off,
            title: 'No definition found',
            message:
                'The dictionary has no entry for “$key”. It covers '
                'English words only.',
          ),
          AsyncData(value: final entries) => _Entries(
            entries: entries,
            source: source,
            controller: scrollController,
          ),
          AsyncError() => AppErrorState(
            title: 'The dictionary could not be opened',
            message:
                'Check that the phone has some free storage, then try '
                'again.',
            onRetry: () => ref.invalidate(lookUpProvider(key)),
          ),
          _ => const AppLoadingIndicator(semanticsLabel: 'Looking up'),
        };
      },
    );
  }
}

class _Entries extends StatelessWidget {
  const _Entries({
    required this.entries,
    required this.source,
    required this.controller,
  });

  final List<DictionaryEntry> entries;
  final VocabularySource? source;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    return ListView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenEdge,
        0,
        AppSpacing.screenEdge,
        AppSpacing.space16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final entry in entries) ...[
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    entry.headword,
                    style: AppTextTokens.serifStyle(
                      28,
                      height: 34 / 28,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              _SaveWordButton(entry: entry, source: source),
            ],
          ),
          WordMeanings(meanings: entry.meanings),
          const SizedBox(height: AppSpacing.space24),
        ],
        Text('From Open English WordNet', style: text.bodySmall),
      ],
    );
  }
}

/// Saves [entry] to the vocabulary, or removes it when it is saved.
class _SaveWordButton extends ConsumerStatefulWidget {
  const _SaveWordButton({required this.entry, required this.source});

  final DictionaryEntry entry;
  final VocabularySource? source;

  @override
  ConsumerState<_SaveWordButton> createState() => _SaveWordButtonState();
}

class _SaveWordButtonState extends ConsumerState<_SaveWordButton> {
  bool _busy = false;

  /// The last change failed. Shown on the button itself: a snackbar would
  /// be hidden behind the sheet.
  bool _failed = false;

  Future<void> _run(Future<void> Function(VocabularyActions) change) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    var failed = false;
    try {
      await change(ref.read(vocabularyActionsProvider));
    } on Object catch (error) {
      // Never the word itself: it is private reading content.
      ref
          .read(appLoggerProvider)
          .warning('vocabulary.change_failed', error: error);
      failed = true;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(
      savedWordProvider(vocabularyKey(widget.entry.headword)),
    );
    final colors = context.colorTokens;
    if (saved case AsyncData(value: final word) when _failed) {
      return IconButton(
        tooltip: 'The vocabulary could not be changed. Try again',
        icon: const Icon(Icons.error_outline),
        color: colors.danger,
        onPressed: () => _run(
          (actions) => word == null
              ? actions.add(widget.entry, source: widget.source)
              : actions.delete(word),
        ),
      );
    }
    return switch (saved) {
      AsyncData(value: final word?) => IconButton(
        tooltip: 'Remove from vocabulary',
        isSelected: true,
        icon: const Icon(Icons.bookmark_added),
        color: colors.accent,
        onPressed: _busy ? null : () => _run((actions) => actions.delete(word)),
      ),
      AsyncData() => IconButton(
        tooltip: 'Save to vocabulary',
        icon: const Icon(Icons.bookmark_add_outlined),
        onPressed: _busy
            ? null
            : () => _run(
                (actions) => actions.add(widget.entry, source: widget.source),
              ),
      ),
      // Unknown yet, or unreadable: nothing to offer.
      _ => const SizedBox.square(dimension: 48),
    };
  }
}

/// A word's meanings grouped by word class, in the order the classes first
/// appear (most common meaning first), each numbered.
class WordMeanings extends StatelessWidget {
  const WordMeanings({super.key, required this.meanings});

  final List<WordMeaning> meanings;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    final groups = <WordClass, List<WordMeaning>>{};
    for (final meaning in meanings) {
      groups.putIfAbsent(meaning.wordClass, () => []).add(meaning);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: wordClass, value: group)
            in groups.entries) ...[
          const SizedBox(height: AppSpacing.space12),
          Text(
            _label(wordClass),
            style: text.labelLarge?.copyWith(
              color: colors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
          for (final (index, meaning) in group.indexed)
            _Meaning(number: index + 1, meaning: meaning),
        ],
      ],
    );
  }

  static String _label(WordClass wordClass) => switch (wordClass) {
    WordClass.noun => 'noun',
    WordClass.verb => 'verb',
    WordClass.adjective => 'adjective',
    WordClass.adverb => 'adverb',
  };
}

class _Meaning extends StatelessWidget {
  const _Meaning({required this.number, required this.meaning});

  final int number;
  final WordMeaning meaning;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: AppSpacing.space24,
            child: Text('$number', style: text.bodyLarge),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meaning.definition, style: text.bodyLarge),
                if (meaning.example case final example?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space4),
                    child: Text(
                      '“$example”',
                      style: text.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                if (meaning.synonyms.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space4),
                    child: Text(
                      'Also: ${meaning.synonyms.join(', ')}',
                      style: text.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

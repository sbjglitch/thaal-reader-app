import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../app/theme/app_text_tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../domain/entities/reading_data.dart';
import '../../bookmarks/presentation/bookmark_widgets.dart';
import '../../dictionary/presentation/look_up_sheet.dart';
import '../application/vocabulary.dart';

/// Every saved word, newest first: the Vocabulary section of the Saved tab
/// (UI/UX §7.7). Tapping one shows its meanings and where it was found.
class VocabularyList extends ConsumerWidget {
  const VocabularyList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(allVocabularyProvider);
    return words.when(
      loading: () => const AppLoadingIndicator(),
      error: (_, _) => AppErrorState(
        title: 'Words could not be loaded',
        message: 'Your vocabulary has not been changed.',
        onRetry: () => ref.invalidate(allVocabularyProvider),
      ),
      data: (list) => list.isEmpty
          ? const AppEmptyState(
              icon: Icons.spellcheck,
              title: 'No words yet',
              message:
                  'While reading, select a word, choose Look up, then save '
                  'it to keep it here with its meaning.',
            )
          : ReadableWidth(
              builder: (_, sides) => ListView.separated(
                padding:
                    sides + const EdgeInsets.only(bottom: AppSpacing.space24),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(
                  indent: AppSpacing.screenEdge,
                  endIndent: AppSpacing.screenEdge,
                ),
                itemBuilder: (context, index) => VocabularyTile(
                  key: ValueKey(list[index].word.id),
                  entry: list[index],
                  onTap: () => showVocabularyWord(context, ref, list[index]),
                ),
              ),
            ),
    );
  }
}

/// "Middlemarch · Chapter 3 · 42% · 28 Nov": where a word was found. A
/// removed book keeps its title, marked as removed.
String vocabularySourceText(BuildContext context, VocabularyEntry entry) {
  final book = entry.book;
  final title = entry.word.bookTitle;
  final place = book == null
      ? ''
      : readingPlaceText(book.format, entry.location);
  return [
    if (book != null) book.title else if (title != null) '$title (removed)',
    if (place.isNotEmpty) place,
    MaterialLocalizations.of(context)
        .formatShortDate(entry.word.createdAt.toLocal()),
  ].join(' · ');
}

/// One word: the word in the reading serif, its first meaning, then where
/// it was found.
class VocabularyTile extends StatelessWidget {
  const VocabularyTile({super.key, required this.entry, required this.onTap});

  final VocabularyEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    final meaning = entry.word.meanings.firstOrNull;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenEdge,
          vertical: AppSpacing.space12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.word.word,
              style: AppTextTokens.serifStyle(
                20,
                height: 26 / 20,
                color: colors.textPrimary,
              ),
            ),
            if (meaning != null) ...[
              const SizedBox(height: AppSpacing.space4),
              Text(
                meaning.definition,
                style: text.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: AppSpacing.space4),
            Text(
              vocabularySourceText(context, entry),
              style: text.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

enum _WordAction { open, details, delete }

/// Shows [entry]: the sentence it was found in, all its meanings, and
/// Open in book (when its place can be shown) and Delete.
Future<void> showVocabularyWord(
  BuildContext context,
  WidgetRef ref,
  VocabularyEntry entry,
) async {
  final book = entry.book;
  final action = await showModalBottomSheet<_WordAction>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final colors = context.colorTokens;
      final sentence = entry.word.sentence;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, scrollController) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenEdge,
                ),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      entry.word.word,
                      style: AppTextTokens.serifStyle(
                        28,
                        height: 34 / 28,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (sentence != null) ...[
                    const SizedBox(height: AppSpacing.space12),
                    SelectableText(
                      '“$sentence”',
                      style: AppTextTokens.serifStyle(
                        17,
                        weight: FontWeight.w400,
                        height: 1.45,
                        color: colors.textPrimary,
                      ).copyWith(fontStyle: FontStyle.italic),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.space8),
                  Text(
                    vocabularySourceText(context, entry),
                    style: text.bodySmall,
                  ),
                  WordMeanings(meanings: entry.word.meanings),
                  const SizedBox(height: AppSpacing.space16),
                ],
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.space8,
                  vertical: AppSpacing.space4,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    if (entry.canOpen)
                      TextButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pop(_WordAction.open),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('Open in book'),
                      )
                    else if (book != null)
                      TextButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pop(_WordAction.details),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('Book details'),
                      ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: colors.danger,
                      ),
                      onPressed: () =>
                          Navigator.of(context).pop(_WordAction.delete),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _WordAction.open:
      await openReader(context, book!.id, wordId: entry.word.id);
    case _WordAction.details:
      // The book's file is missing; its details explain why.
      await context.push(AppRoutes.bookDetailsLocation(book!.id));
    case _WordAction.delete:
      await deleteWordWithUndo(context, ref, entry.word);
  }
}

/// Deletes [word] and offers undo.
Future<void> deleteWordWithUndo(
  BuildContext context,
  WidgetRef ref,
  VocabularyWord word,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final actions = ref.read(vocabularyActionsProvider);
  try {
    await actions.delete(word);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(content: Text('The word could not be deleted.')),
    );
    return;
  }
  messenger.showSnackBar(
    SnackBar(
      content: const Text('Word deleted.'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          try {
            await actions.restore(word);
          } on Object {
            messenger.showSnackBar(
              const SnackBar(content: Text('The word could not be restored.')),
            );
          }
        },
      ),
    ),
  );
}

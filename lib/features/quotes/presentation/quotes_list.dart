import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../application/quotes.dart';

/// Every saved quote, newest first: the Quotes section of the Saved tab
/// (UI/UX §7.7). Tapping one shows it whole, with its actions.
class QuotesList extends ConsumerWidget {
  const QuotesList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotes = ref.watch(allQuotesProvider);
    return quotes.when(
      loading: () => const AppLoadingIndicator(),
      error: (_, _) => AppErrorState(
        title: 'Quotes could not be loaded',
        message: 'Your quotes have not been changed.',
        onRetry: () => ref.invalidate(allQuotesProvider),
      ),
      data: (list) => list.isEmpty
          ? const AppEmptyState(
              icon: Icons.format_quote_outlined,
              title: 'No quotes yet',
              message:
                  'While reading, select a passage and choose Save quote to '
                  'keep it here.',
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
                itemBuilder: (context, index) => QuoteTile(
                  key: ValueKey(list[index].quote.id),
                  entry: list[index],
                  onTap: () => showQuote(context, ref, list[index]),
                ),
              ),
            ),
    );
  }
}

/// "Middlemarch · Chapter 3 · 42% · 28 Nov": where a quote came from.
String quoteSourceText(BuildContext context, QuoteEntry entry) {
  final place = readingPlaceText(entry.book.format, entry.location);
  return [
    entry.book.title,
    if (place.isNotEmpty) place,
    MaterialLocalizations.of(context)
        .formatShortDate(entry.quote.createdAt.toLocal()),
  ].join(' · ');
}

TextStyle _quoteStyle(BuildContext context, double size) =>
    AppTextTokens.serifStyle(
      size,
      weight: FontWeight.w400,
      height: 1.45,
      color: context.colorTokens.textPrimary,
    );

/// One quote: its first lines in the reading serif, then its source.
class QuoteTile extends StatelessWidget {
  const QuoteTile({super.key, required this.entry, required this.onTap});

  final QuoteEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
              entry.quote.text,
              style: _quoteStyle(context, 17),
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.space8),
            Text(
              quoteSourceText(context, entry),
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

enum _QuoteAction { open, copy, delete }

/// Shows [entry] whole, with Open in book, Copy and Delete.
Future<void> showQuote(
  BuildContext context,
  WidgetRef ref,
  QuoteEntry entry,
) async {
  final action = await showModalBottomSheet<_QuoteAction>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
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
                SelectableText(
                  entry.quote.text,
                  style: _quoteStyle(context, 19),
                ),
                const SizedBox(height: AppSpacing.space12),
                Text(
                  quoteSourceText(context, entry),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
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
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pop(_QuoteAction.open),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(
                      entry.fileAvailable ? 'Open in book' : 'Book details',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pop(_QuoteAction.copy),
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Copy'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: context.colorTokens.danger,
                    ),
                    onPressed: () =>
                        Navigator.of(context).pop(_QuoteAction.delete),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _QuoteAction.open:
      // A quote in a book whose file is missing cannot be shown in it; its
      // details explain why.
      if (entry.fileAvailable) {
        await openReader(context, entry.book.id, quoteId: entry.quote.id);
      } else {
        await context.push(AppRoutes.bookDetailsLocation(entry.book.id));
      }
    case _QuoteAction.copy:
      await Clipboard.setData(ClipboardData(text: entry.quote.text));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Quote copied.')));
      }
    case _QuoteAction.delete:
      await deleteQuoteWithUndo(context, ref, entry.quote);
  }
}

/// Deletes [quote] and offers undo.
Future<void> deleteQuoteWithUndo(
  BuildContext context,
  WidgetRef ref,
  Quote quote,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final actions = ref.read(quoteActionsProvider);
  try {
    await actions.delete(quote);
  } on Object {
    messenger.showSnackBar(
      const SnackBar(content: Text('The quote could not be deleted.')),
    );
    return;
  }
  messenger.showSnackBar(
    SnackBar(
      content: const Text('Quote deleted.'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          try {
            await actions.restore(quote);
          } on Object {
            messenger.showSnackBar(
              const SnackBar(content: Text('The quote could not be restored.')),
            );
          }
        },
      ),
    ),
  );
}

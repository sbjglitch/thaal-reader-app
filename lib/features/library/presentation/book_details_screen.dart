import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_radius_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/errors/app_errors.dart';
import '../../../core/utils/byte_format.dart';
import '../../../core/utils/languages.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/enums.dart';
import '../application/book_editing.dart';
import '../application/library_items.dart';
import 'book_actions.dart';
import 'cover_actions.dart';
import 'widgets/book_cover.dart';

/// Document information and management for one book (PRD FR-LIB-07).
class BookDetailsScreen extends ConsumerWidget {
  const BookDetailsScreen({super.key, required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(libraryItemProvider(bookId));
    final found = item.value != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Details'),
        actions: [
          if (found)
            IconButton(
              tooltip: 'Edit details',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(AppRoutes.bookEditLocation(bookId)),
            ),
          const SizedBox(width: AppSpacing.space8),
        ],
      ),
      body: item.when(
        loading: () => const AppLoadingIndicator(),
        error: (_, _) => AppErrorState(
          title: 'This book could not be loaded',
          message: 'Your library has not been changed. Try again.',
          onRetry: () => ref.invalidate(libraryItemsProvider),
        ),
        data: (item) => item == null
            ? AppEmptyState(
                icon: Icons.search_off,
                title: 'Book not found',
                message: 'This book is no longer in your library.',
                action: TextButton(
                  onPressed: () => context.go(AppRoutes.library.path),
                  child: const Text('Go to library'),
                ),
              )
            : _Details(item: item),
      ),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.item});

  final LibraryItem item;

  static const double coverWidth = 140;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    final localizations = MaterialLocalizations.of(context);
    final book = item.book;
    final lastOpened = book.lastOpenedAt;

    final facts = <(String, String)>[
      ('Format', book.format.wireName.toUpperCase()),
      ('File size', formatBytes(book.fileSizeBytes)),
      ('Added', localizations.formatMediumDate(book.addedAt.toLocal())),
      if (lastOpened != null)
        ('Last opened', localizations.formatMediumDate(lastOpened.toLocal())),
      if (book.publisher case final publisher?) ('Publisher', publisher),
      if (book.publishedAt case final published?) ('Published', published),
      if (book.language case final language?)
        ('Language', languageLabel(language)),
    ];

    return ReadableWidth(
      builder: (_, sides) => ListView(
        padding:
            sides +
            const EdgeInsets.fromLTRB(
              AppSpacing.screenEdge,
              AppSpacing.space16,
              AppSpacing.screenEdge,
              AppSpacing.space32,
            ),
        children: [
          // The cover leads, as on a book's own page (UI/UX §7.1).
          Center(
            child: BookCover(
              book: book,
              file: item.coverFile,
              width: coverWidth,
              height: coverWidth * 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.space16),
          Text(
            book.title,
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          if (book.authors.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.space4),
            Text(
              book.authors.join(', '),
              style: text.bodyMedium?.copyWith(color: colors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: AppSpacing.space4),
          Center(
            child: TextButton.icon(
              onPressed: () => showChangeCover(context, ref, book),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Change cover'),
            ),
          ),
          const SizedBox(height: AppSpacing.space16),
          if (item.fileAvailable) ...[
            FilledButton.icon(
              onPressed: () => openReader(context, book.id),
              icon: const Icon(Icons.menu_book_outlined),
              label: Text(
                book.readingStatus == ReadingStatus.unread
                    ? 'Start reading'
                    : 'Continue reading',
              ),
            ),
            if (book.readingStatus == ReadingStatus.reading)
              if (item.progression case final progression?) ...[
                const SizedBox(height: AppSpacing.space8),
                Text(
                  '${(progression * 100).round()}% read',
                  style: text.labelMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
          ] else
            const _MissingFileNotice(),
          const SizedBox(height: AppSpacing.space24),
          Text('Reading status', style: text.titleSmall),
          const SizedBox(height: AppSpacing.space8),
          _StatusChoice(book: book),
          const SizedBox(height: AppSpacing.space24),
          for (final (label, value) in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.space8),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 112,
                      child: Text(
                        label,
                        style: text.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(child: Text(value, style: text.bodyMedium)),
                  ],
                ),
              ),
            ),
          if (book.description case final description?) ...[
            const SizedBox(height: AppSpacing.space16),
            Text('Description', style: text.titleSmall),
            const SizedBox(height: AppSpacing.space8),
            Text(description, style: text.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.space32),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.danger,
              side: BorderSide(color: colors.border),
            ),
            onPressed: () async {
              final removed = await confirmAndRemoveBook(context, ref, book);
              if (removed && context.mounted) {
                await Navigator.of(context).maybePop();
              }
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remove from library'),
          ),
        ],
      ),
    );
  }
}

/// Not started, Reading or Finished, set by hand (PRD FR-READ-04). Opening
/// a book and reaching its end still change the status on their own.
class _StatusChoice extends ConsumerStatefulWidget {
  const _StatusChoice({required this.book});

  final Book book;

  @override
  ConsumerState<_StatusChoice> createState() => _StatusChoiceState();
}

class _StatusChoiceState extends ConsumerState<_StatusChoice> {
  bool _saving = false;

  Future<void> _choose(ReadingStatus status) async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(bookEditorProvider)
          .setReadingStatus(widget.book.id, status);
    } on AppError {
      messenger.showSnackBar(
        const SnackBar(content: Text('The reading status could not be saved.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ReadingStatus>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: ReadingStatus.unread, label: Text('Not started')),
        ButtonSegment(value: ReadingStatus.reading, label: Text('Reading')),
        ButtonSegment(value: ReadingStatus.finished, label: Text('Finished')),
      ],
      selected: {widget.book.readingStatus},
      onSelectionChanged: _saving
          ? null
          : (selection) => _choose(selection.single),
    );
  }
}

class _MissingFileNotice extends StatelessWidget {
  const _MissingFileNotice();

  @override
  Widget build(BuildContext context) {
    final colors = context.colorTokens;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.space12),
      decoration: BoxDecoration(
        border: Border.all(color: colors.warning),
        borderRadius: AppRadius.mediumAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.warning_amber_rounded, color: colors.warning),
          ),
          const SizedBox(width: AppSpacing.space12),
          const Expanded(
            child: Text(
              'The file for this book is missing, so it cannot be opened. '
              'Import the same file again to restore it; its reading '
              'progress, bookmarks and highlights are kept.',
            ),
          ),
        ],
      ),
    );
  }
}

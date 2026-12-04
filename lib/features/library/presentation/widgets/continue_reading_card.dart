import 'package:flutter/material.dart';

import '../../../../app/theme/app_color_tokens.dart';
import '../../../../app/theme/app_radius_tokens.dart';
import '../../../../app/theme/app_spacing_tokens.dart';
import '../../application/library_items.dart';
import 'book_cover.dart';

/// The library's "Continue reading" card (UI/UX §7.1): the book being
/// read, with its cover, title, author and progress. The whole card is one
/// button that opens the book where the user left it.
class ContinueReadingCard extends StatelessWidget {
  const ContinueReadingCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onLongPress,
  });

  final LibraryItem item;
  final VoidCallback onTap;

  /// Opens the book's actions, as a long press on a library book does.
  final VoidCallback onLongPress;

  static const double coverWidth = 56;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    final book = item.book;
    final progression = item.progression;
    final status = progression == null
        ? 'Reading'
        : '${(progression * 100).round()}% read';
    final label = [
      'Continue reading',
      book.title,
      if (book.authors.isNotEmpty) book.authors.first,
      status,
    ].join(', ');

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        borderRadius: AppRadius.largeAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.space12),
            child: Row(
              children: [
                BookCover(
                  book: book,
                  file: item.coverFile,
                  width: coverWidth,
                  height: coverWidth * 1.5,
                ),
                const SizedBox(width: AppSpacing.space16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Continue reading',
                        style: text.labelMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space4),
                      Text(
                        book.title,
                        style: text.titleLarge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (book.authors.isNotEmpty)
                        Text(
                          book.authors.first,
                          style: text.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: AppSpacing.space8),
                      // The bar above its label, so both keep their size
                      // with large text on a narrow phone.
                      if (progression != null) ...[
                        LinearProgressIndicator(
                          value: progression.clamp(0.0, 1.0),
                          minHeight: 4,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(AppRadius.full),
                          ),
                          color: colors.accent,
                          backgroundColor: colors.border,
                        ),
                        const SizedBox(height: AppSpacing.space4),
                      ],
                      Text(
                        status,
                        style: text.labelMedium?.copyWith(
                          color: colors.textSecondary,
                          // Digits keep their width as the number changes.
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.space8),
                Icon(Icons.chevron_right, color: colors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

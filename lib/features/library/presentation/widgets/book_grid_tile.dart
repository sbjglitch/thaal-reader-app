import 'package:flutter/material.dart';

import '../../../../app/theme/app_color_tokens.dart';
import '../../../../domain/entities/enums.dart';
import '../../application/library_items.dart';
import 'book_cover.dart';

/// Grid cell (UI/UX §7.1): the cover, then a short status ("12% read") and
/// a menu button for book actions. The title is on the cover, or in the
/// publication's own cover image; it is announced with the cover.
class BookGridTile extends StatelessWidget {
  const BookGridTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onMore,
  });

  final LibraryItem item;
  final VoidCallback onTap;
  final VoidCallback onMore;

  /// Space between the cover and the status row.
  static const double gap = 6;

  /// Size of the "More actions" button: Android's smallest accessible
  /// touch target.
  static const double moreButtonSize = 48;

  /// Height of the status row at the current text size.
  static double statusHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context)
          .scale(16)
          .clamp(moreButtonSize, double.infinity);

  @override
  Widget build(BuildContext context) {
    final colors = context.colorTokens;
    final book = item.book;
    final (status, warn) = gridStatus(item);
    final details = [
      book.format.wireName.toUpperCase(),
      if (book.authors.isNotEmpty) book.authors.first,
    ].join(', ');

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: '${book.title}, $details, $status',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onTap,
                onLongPress: onMore,
                child: BookCover(
                  book: book,
                  file: item.coverFile,
                  width: width,
                  height: width * 1.5,
                ),
              ),
            ),
            const SizedBox(height: gap),
            Row(
              children: [
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w400,
                        color: warn ? colors.warning : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                SizedBox.square(
                  dimension: moreButtonSize,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    // In line with the cover's right edge, as the touch
                    // area is wider than the icon.
                    alignment: Alignment.centerRight,
                    iconSize: 20,
                    color: colors.textSecondary,
                    tooltip: 'More actions for ${book.title}',
                    icon: const Icon(Icons.more_horiz),
                    onPressed: onMore,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The grid's status text and whether it is a warning: a missing file wins
/// over the reading status.
(String, bool) gridStatus(LibraryItem item) {
  if (!item.fileAvailable) return ('File missing', true);
  return switch (item.book.readingStatus) {
    ReadingStatus.unread => ('Not started', false),
    ReadingStatus.reading => switch (item.progression) {
      final progression? => ('${(progression * 100).round()}% read', false),
      null => ('Reading', false),
    },
    ReadingStatus.finished => ('Finished', false),
  };
}

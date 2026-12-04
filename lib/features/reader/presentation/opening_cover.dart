import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_loading_indicator.dart';
import '../../library/application/library_items.dart';
import '../../library/presentation/widgets/book_cover.dart';

/// What the reader shows while a book opens (UI/UX §7.3): the book's cover,
/// centred, in place of a spinner. Falls back to the spinner until the
/// library has the book.
class OpeningCover extends ConsumerWidget {
  const OpeningCover({super.key, required this.bookId});

  final String bookId;

  static const double width = 140;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(libraryItemProvider(bookId)).value;
    if (item == null) {
      return const AppLoadingIndicator(semanticsLabel: 'Opening');
    }
    return Center(
      child: Semantics(
        label: 'Opening ${item.book.title}',
        child: BookCover(
          book: item.book,
          file: item.coverFile,
          width: width,
          height: width * 1.5,
        ),
      ),
    );
  }
}

/// Covers the page with [OpeningCover] until [ready], then fades to the
/// page; with reduced motion, the page appears at once.
class OpeningCoverOverlay extends StatelessWidget {
  const OpeningCoverOverlay({
    super.key,
    required this.bookId,
    required this.ready,
    required this.background,
  });

  final String bookId;
  final bool ready;
  final Color background;

  static const Duration fade = Duration(milliseconds: 250);

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : fade;
    return IgnorePointer(
      ignoring: ready,
      child: AnimatedSwitcher(
        duration: duration,
        child: ready
            ? const SizedBox.expand(key: ValueKey('opened'))
            : ColoredBox(
                key: const ValueKey('opening'),
                color: background,
                child: SizedBox.expand(child: OpeningCover(bookId: bookId)),
              ),
      ),
    );
  }
}

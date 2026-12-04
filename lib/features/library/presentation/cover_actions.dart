import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/errors/app_errors.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/enums.dart';
import '../../../services/library/book_cover_service.dart';
import '../application/library_items.dart';

/// "Change cover" for a book (UI/UX §8, BookCover): an image from the
/// phone, a page of a PDF, or back to the book's own cover.
Future<void> showChangeCover(
  BuildContext context,
  WidgetRef ref,
  Book book,
) async {
  final service = ref.read(bookCoverServiceProvider);
  final fileAvailable =
      ref.read(libraryItemProvider(book.id)).value?.fileAvailable ?? false;
  final isPdf = book.format == PublicationFormat.pdf;
  final choice = await showModalBottomSheet<_CoverChoice>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                'Change cover',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Choose an image'),
              onTap: () => Navigator.of(context).pop(_CoverChoice.image),
            ),
            if (isPdf && fileAvailable && service.canUsePdfPages)
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Use a page from the PDF'),
                onTap: () => Navigator.of(context).pop(_CoverChoice.page),
              ),
            if (BookCoverService.hasCustomCover(book))
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Remove custom cover'),
                subtitle: Text(
                  isPdf
                      ? 'Go back to the title cover'
                      : 'Go back to the book’s own cover',
                ),
                onTap: () => Navigator.of(context).pop(_CoverChoice.reset),
              ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case _CoverChoice.image:
      await _useImage(context, ref, book);
    case _CoverChoice.page:
      await _usePdfPage(context, ref, book);
    case _CoverChoice.reset:
      await _withProgress(
        context,
        'Restoring cover…',
        () => service.resetCover(book.id),
        done: 'Custom cover removed.',
      );
    case null:
      break;
  }
}

enum _CoverChoice { image, page, reset }

Future<void> _useImage(BuildContext context, WidgetRef ref, Book book) async {
  final picker = ref.read(documentPickerProvider);
  final service = ref.read(bookCoverServiceProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final picked = await picker.pickImage();
    if (picked == null || !context.mounted) return;
    final path = picked.path;
    if (path == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('That image could not be opened.')),
      );
      return;
    }
    await _withProgress(
      context,
      'Updating cover…',
      () => service.useImage(book.id, path),
      done: 'Cover updated.',
    );
  } on Object catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(coverErrorMessage(error))));
  } finally {
    await picker.releaseTemporaryFiles().catchError((Object _) {});
  }
}

Future<void> _usePdfPage(BuildContext context, WidgetRef ref, Book book) async {
  final service = ref.read(bookCoverServiceProvider);
  final messenger = ScaffoldMessenger.of(context);
  final PdfPagePreviews previews;
  try {
    previews = await service.openPdfPages(book.id);
  } on Object catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(coverErrorMessage(error))));
    return;
  }
  try {
    if (!context.mounted) return;
    final page = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PdfPagePicker(previews: previews),
    );
    if (page == null || !context.mounted) return;
    await _withProgress(
      context,
      'Updating cover…',
      () => service.usePdfPage(previews, page),
      done: 'Cover updated.',
    );
  } finally {
    await previews.close();
  }
}

/// Runs [work] behind a small progress dialog, then reports [done] or the
/// error.
Future<void> _withProgress(
  BuildContext context,
  String label,
  Future<void> Function() work, {
  required String done,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        // Read out when it appears, as the backup progress is.
        content: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(width: AppSpacing.space16),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    ),
  ).ignore();
  try {
    await work();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } on Object catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(coverErrorMessage(error))));
  } finally {
    navigator.pop();
  }
}

/// User wording for a failed cover change. Nothing was changed in every
/// case: the workflow keeps the old cover on failure.
String coverErrorMessage(Object error) => switch (error) {
  CoverError(kind: CoverErrorKind.unreadableImage) =>
    'That file could not be read as an image. The cover was not changed.',
  CoverError(kind: CoverErrorKind.imageTooLarge) =>
    'That image is larger than 32 MB. Choose a smaller one.',
  CoverError(kind: CoverErrorKind.protectedPdf) =>
    'This PDF is password-protected, so its pages cannot be used as a cover.',
  CoverError(kind: CoverErrorKind.pageUnavailable) =>
    'That page could not be drawn. The cover was not changed.',
  StorageError(kind: StorageErrorKind.missingFile) =>
    'The book’s file is missing, so its own cover cannot be restored.',
  StorageError(kind: StorageErrorKind.insufficientSpace) =>
    'There is not enough free storage. The cover was not changed.',
  _ => 'The cover could not be changed. Nothing was changed.',
};

/// Shows one PDF page at a time to choose as the cover; returns the
/// 0-based page index, or null when dismissed.
class PdfPagePicker extends StatefulWidget {
  const PdfPagePicker({super.key, required this.previews});

  final PdfPagePreviews previews;

  @override
  State<PdfPagePicker> createState() => _PdfPagePickerState();
}

class _PdfPagePickerState extends State<PdfPagePicker> {
  int _index = 0;

  /// The slider's position while dragging; pages are drawn on release.
  double? _dragging;

  late Future<File> _page = widget.previews.page(0);

  int get _count => widget.previews.pageCount;

  void _show(int index) {
    final clamped = index.clamp(0, _count - 1);
    setState(() {
      _index = clamped;
      _dragging = null;
      _page = widget.previews.page(clamped);
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    final shown = (_dragging?.round() ?? _index) + 1;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenEdge,
            0,
            AppSpacing.screenEdge,
            AppSpacing.space16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Choose a page', style: text.titleMedium),
              const SizedBox(height: AppSpacing.space12),
              Expanded(
                child: FutureBuilder<File>(
                  future: _page,
                  // FutureBuilder keeps the last page's data or error while
                  // the next one is drawn; show a spinner instead.
                  builder: (context, snapshot) => switch (snapshot) {
                    AsyncSnapshot(connectionState: ConnectionState.waiting) =>
                      const AppLoadingIndicator(semanticsLabel: 'Drawing page'),
                    AsyncSnapshot(hasError: true) => Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('This page could not be shown.'),
                          TextButton(
                            onPressed: () => _show(_index),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                    AsyncSnapshot(:final data?) => Center(
                      child: Image.file(
                        data,
                        fit: BoxFit.contain,
                        semanticLabel: 'Page $shown',
                        // A spinner until the drawn page is decoded, then
                        // the page with a thin edge against the sheet.
                        frameBuilder: (context, child, frame, _) =>
                            frame == null
                            ? const CircularProgressIndicator(
                                semanticsLabel: 'Drawing page',
                              )
                            : DecoratedBox(
                                position: DecorationPosition.foreground,
                                decoration: BoxDecoration(
                                  border: Border.all(color: colors.border),
                                ),
                                child: child,
                              ),
                      ),
                    ),
                    _ => const AppLoadingIndicator(
                      semanticsLabel: 'Drawing page',
                    ),
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.space12),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous page',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: _index > 0 ? () => _show(_index - 1) : null,
                  ),
                  Expanded(
                    child: Text(
                      'Page $shown of $_count',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next page',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _index < _count - 1
                        ? () => _show(_index + 1)
                        : null,
                  ),
                ],
              ),
              if (_count > 2)
                Slider(
                  value: _dragging ?? _index.toDouble(),
                  max: (_count - 1).toDouble(),
                  divisions: _count - 1,
                  semanticFormatterCallback: (value) =>
                      'Page ${value.round() + 1} of $_count',
                  onChanged: (value) => setState(() => _dragging = value),
                  onChangeEnd: (value) => _show(value.round()),
                ),
              const SizedBox(height: AppSpacing.space8),
              FilledButton(
                onPressed: _dragging == null
                    ? () => Navigator.of(context).pop(_index)
                    : null,
                child: Text('Use page ${_index + 1}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

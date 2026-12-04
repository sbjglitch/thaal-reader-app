import 'package:flutter/material.dart';

import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../services/reader/publication_reader.dart';

/// Shows the table of contents and returns the chosen entry
/// (READER_ENGINE_SPECIFICATION.md §7.2). Nesting is shown by indentation.
/// The entry titled [currentTitle] (the chapter being read) is marked and
/// scrolled into view.
Future<TocEntry?> showTocSheet(
  BuildContext context,
  List<TocEntry> toc, {
  String? currentTitle,
}) {
  return showModalBottomSheet<TocEntry>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _TocSheet(toc: toc, current: currentEntryIndex(toc, currentTitle)),
  );
}

/// The index of the first entry titled [title], ignoring surrounding
/// spaces, or null. The engine reports the current chapter only by title.
int? currentEntryIndex(List<TocEntry> toc, String? title) {
  final wanted = title?.trim();
  if (wanted == null || wanted.isEmpty) return null;
  final index = toc.indexWhere((entry) => entry.title.trim() == wanted);
  return index < 0 ? null : index;
}

class _TocSheet extends StatefulWidget {
  const _TocSheet({required this.toc, required this.current});

  final List<TocEntry> toc;
  final int? current;

  @override
  State<_TocSheet> createState() => _TocSheetState();
}

class _TocSheetState extends State<_TocSheet> {
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(target, alignment: 0.3);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorTokens;
    final text = Theme.of(context).textTheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, scrollController) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenEdge,
              0,
              AppSpacing.screenEdge,
              AppSpacing.space8,
            ),
            child: Text('Contents', style: text.titleMedium),
          ),
          Expanded(
            // Every entry is built, so the current one can be scrolled to.
            child: ListView(
              controller: scrollController,
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final (index, entry) in widget.toc.indexed)
                  if (index == widget.current)
                    Semantics(
                      selected: true,
                      child: ListTile(
                        key: _currentKey,
                        selected: true,
                        selectedColor: colors.textPrimary,
                        selectedTileColor: colors.surface,
                        contentPadding: _indent(entry),
                        title: Text(
                          entry.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: Text(
                          'Reading',
                          style: text.labelMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        onTap: () => Navigator.of(context).pop(entry),
                      ),
                    )
                  else
                    ListTile(
                      contentPadding: _indent(entry),
                      title: Text(entry.title),
                      onTap: () => Navigator.of(context).pop(entry),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static EdgeInsets _indent(TocEntry entry) => EdgeInsets.only(
    left: AppSpacing.screenEdge + entry.depth * AppSpacing.space20,
    right: AppSpacing.screenEdge,
  );
}

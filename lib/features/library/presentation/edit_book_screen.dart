import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/utils/languages.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../domain/entities/book.dart';
import '../application/book_editing.dart';
import '../application/library_items.dart';

/// Edits a book's title, authors and language (UI/UX §7.1). Changes are
/// saved together with Save; leaving with unsaved changes asks first.
class EditBookScreen extends ConsumerWidget {
  const EditBookScreen({super.key, required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(libraryItemProvider(bookId));
    return switch (item) {
      AsyncData(value: final item?) => _EditBookForm(book: item.book),
      AsyncData() => _Plain(
        child: AppEmptyState(
          icon: Icons.search_off,
          title: 'Book not found',
          message: 'This book is no longer in your library.',
          action: TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Go back'),
          ),
        ),
      ),
      AsyncError() => _Plain(
        child: AppErrorState(
          title: 'This book could not be loaded',
          message: 'Nothing has been changed. Try again.',
          onRetry: () => ref.invalidate(libraryItemsProvider),
        ),
      ),
      _ => const _Plain(child: AppLoadingIndicator()),
    };
  }
}

class _Plain extends StatelessWidget {
  const _Plain({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit book')),
    body: child,
  );
}

class _EditBookForm extends ConsumerStatefulWidget {
  const _EditBookForm({required this.book});

  /// The book as it was when editing started.
  final Book book;

  @override
  ConsumerState<_EditBookForm> createState() => _EditBookFormState();
}

class _EditBookFormState extends ConsumerState<_EditBookForm> {
  late final TextEditingController _title;
  late final List<TextEditingController> _authors;
  late String? _language;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final book = widget.book;
    _title = TextEditingController(text: book.title)..addListener(_changed);
    _authors = [
      for (final author in book.authors.isEmpty ? [''] : book.authors)
        TextEditingController(text: author)..addListener(_changed),
    ];
    _language = book.language;
  }

  @override
  void dispose() {
    _title.dispose();
    for (final controller in _authors) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {});

  List<String> get _authorNames => [
    for (final controller in _authors)
      if (controller.text.trim().isNotEmpty) controller.text.trim(),
  ];

  bool get _titleValid => _title.text.trim().isNotEmpty;

  bool get _dirty {
    final book = widget.book;
    final authors = _authorNames;
    return _title.text.trim() != book.title ||
        _language != book.language ||
        authors.length != book.authors.length ||
        [
          for (var i = 0; i < authors.length; i++)
            if (authors[i] != book.authors[i]) i,
        ].isNotEmpty;
  }

  void _addAuthor() => setState(
    () => _authors.add(TextEditingController()..addListener(_changed)),
  );

  void _removeAuthor(int index) {
    final removed = _authors.removeAt(index);
    if (_authors.isEmpty) {
      _authors.add(TextEditingController()..addListener(_changed));
    }
    setState(() {});
    // After this frame, once its field is gone.
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  Future<void> _chooseLanguage() async {
    final choice = await showLanguagePicker(context, selected: _language);
    if (choice != null && mounted) setState(() => _language = choice.tag);
  }

  Future<void> _save() async {
    if (!_titleValid || _saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(bookEditorProvider)
          .save(
            widget.book.id,
            title: _title.text,
            authors: _authorNames,
            language: _language,
          );
    } on Object {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Your changes could not be saved. Try again.'),
        ),
      );
      return;
    }
    messenger.showSnackBar(const SnackBar(content: Text('Book updated.')));
    // Still "saving", so the pop is not stopped to ask about changes.
    navigator.pop();
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your changes to this book will not be saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colorTokens;
    final language = _language;
    final canSave = _titleValid && _dirty && !_saving;

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard() && mounted) {
          // Leave without asking again.
          setState(() => _saving = true);
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('Edit book'),
          actions: [
            TextButton(
              onPressed: canSave ? _save : null,
              child: const Text('Save'),
            ),
            const SizedBox(width: AppSpacing.space8),
          ],
        ),
        body: ReadableWidth(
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
              TextField(
                controller: _title,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLines: null,
                decoration: InputDecoration(
                  labelText: 'Title',
                  errorText: _titleValid ? null : 'Enter a title',
                ),
              ),
              const SizedBox(height: AppSpacing.space24),
              Text('Authors', style: text.titleSmall),
              const SizedBox(height: AppSpacing.space8),
              for (final (index, controller) in _authors.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.space8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          enabled: !_saving,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: 'Author name',
                            labelText: _authors.length == 1
                                ? null
                                : 'Author ${index + 1}',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove author ${index + 1}',
                        icon: const Icon(Icons.remove_circle_outline),
                        color: colors.textSecondary,
                        onPressed:
                            _saving ||
                                (_authors.length == 1 &&
                                    controller.text.isEmpty)
                            ? null
                            : () => _removeAuthor(index),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  // Lines the icon up with the fields above.
                  style: TextButton.styleFrom(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.space12,
                    ),
                  ),
                  onPressed: _saving ? null : _addAuthor,
                  icon: const Icon(Icons.add),
                  label: const Text('Add author'),
                ),
              ),
              const SizedBox(height: AppSpacing.space16),
              Text('Language', style: text.titleSmall),
              const SizedBox(height: AppSpacing.space4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: !_saving,
                title: Text(
                  language == null ? 'Not set' : languageLabel(language),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _chooseLanguage,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The user's choice in the language picker: [tag] is null for "Not set".
typedef LanguageChoice = ({String? tag});

/// A searchable list of [languages] with a "Not set" option. Returns null
/// when dismissed. [selected] is the book's current tag, which may be more
/// specific (`en-US`) or unlisted; choosing its language again keeps it.
Future<LanguageChoice?> showLanguagePicker(
  BuildContext context, {
  required String? selected,
}) => showModalBottomSheet<LanguageChoice>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _LanguagePicker(selected: selected),
);

class _LanguagePicker extends StatefulWidget {
  const _LanguagePicker({required this.selected});

  final String? selected;

  @override
  State<_LanguagePicker> createState() => _LanguagePickerState();
}

class _LanguagePickerState extends State<_LanguagePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final selected = widget.selected;
    final current = selected == null ? null : languageForTag(selected);
    final shown = [
      for (final language in languages)
        if (language.matches(_query)) language,
    ];
    final showUnset = _query.trim().isEmpty;

    Widget tile({
      required String title,
      String? subtitle,
      required bool isSelected,
      required LanguageChoice choice,
    }) => ListTile(
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      selected: isSelected,
      trailing: isSelected ? const Icon(Icons.check) : null,
      onTap: () => Navigator.of(context).pop(choice),
    );

    Widget languageTile(Language language) => tile(
      title: language.name,
      subtitle: language.nativeName == language.name
          ? null
          : language.nativeName,
      isSelected: identical(language, current),
      // Keep a more specific tag such as en-US.
      choice: (tag: identical(language, current) ? selected : language.code),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.9,
      builder: (context, scrollController) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenEdge,
              0,
              AppSpacing.screenEdge,
              AppSpacing.space8,
            ),
            child: Text('Language', style: text.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenEdge,
            ),
            child: TextField(
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Search languages',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: shown.isEmpty && !showUnset
                ? const AppEmptyState(
                    icon: Icons.search_off,
                    title: 'No matching languages',
                    message: 'Try a different search.',
                  )
                : ListView(
                    controller: scrollController,
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      if (showUnset)
                        tile(
                          title: 'Not set',
                          isSelected: selected == null,
                          choice: (tag: null),
                        ),
                      // A tag that is not in the list stays choosable.
                      if (showUnset && selected != null && current == null)
                        tile(
                          title: selected,
                          subtitle: 'From the book',
                          isSelected: true,
                          choice: (tag: selected),
                        ),
                      // The current language first, so it is easy to see.
                      if (showUnset && current != null) languageTile(current),
                      for (final language in shown)
                        if (!showUnset || !identical(language, current))
                          languageTile(language),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

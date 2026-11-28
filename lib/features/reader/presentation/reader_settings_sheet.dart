import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/reader_preferences.dart';
import '../application/reader_controller.dart';
import '../application/reader_preferences_controller.dart';

/// Reading settings for the open book's format (UI/UX §7.6). Only options
/// the engine supports for that format are shown; changes apply at once and
/// apply to every book. The sheet opens at half height over an undimmed
/// page, so the effect of a change can be seen while choosing; it can be
/// dragged up for the rest.
Future<void> showReaderSettingsSheet(
  BuildContext context, {
  required ReaderRequest request,
  required PublicationFormat format,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    barrierColor: Colors.transparent,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      builder: (_, scrollController) => ReaderSettingsSheet(
        request: request,
        format: format,
        scrollController: scrollController,
      ),
    ),
  );
}

class ReaderSettingsSheet extends ConsumerStatefulWidget {
  const ReaderSettingsSheet({
    super.key,
    required this.request,
    required this.format,
    this.scrollController,
  });

  final ReaderRequest request;
  final PublicationFormat format;
  final ScrollController? scrollController;

  @override
  ConsumerState<ReaderSettingsSheet> createState() =>
      _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends ConsumerState<ReaderSettingsSheet> {
  /// Slider positions while dragging; applied when the drag ends so the book
  /// is not reflowed on every step.
  double? _draggingScale;
  double? _draggingMargins;
  double? _draggingVertical;

  Future<void> _update(ReaderPreferences preferences) async {
    final applied = await ref
        .read(readerControllerProvider(widget.request).notifier)
        .updatePreferences(preferences);
    if (!applied && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That setting could not be applied.')),
      );
    }
  }

  Future<void> _setPdfDarkStyle(PdfDarkStyle style) async {
    final saved = await ref
        .read(readerControllerProvider(widget.request).notifier)
        .setPdfDarkStyle(style);
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That setting could not be saved.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(readerPreferencesProvider);
    final text = Theme.of(context).textTheme;
    final isEpub = widget.format == PublicationFormat.epub;
    final pageFit = ref.read(publicationReaderProvider).supportsPdfPageFit;
    // Cropping shows pages the app draws itself, which needs the platform's
    // page drawing.
    final canCrop = ref.read(pdfPageRendererProvider).isSupported;
    final reader = ref.watch(readerControllerProvider(widget.request));
    final pdfDarkStyle = reader is ReaderOpen ? reader.book.pdfDarkStyle : null;

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.space16,
        bottom: AppSpacing.space8,
      ),
      child: Text(label, style: text.titleSmall),
    );

    Widget choice<T>(
      List<(T, String)> options,
      T selected,
      ValueChanged<T> onSelected,
    ) {
      return SizedBox(
        width: double.infinity,
        child: SegmentedButton<T>(
          showSelectedIcon: false,
          segments: [
            for (final (value, label) in options)
              ButtonSegment(value: value, label: Text(label)),
          ],
          selected: {selected},
          onSelectionChanged: (values) => onSelected(values.single),
        ),
      );
    }

    /// A slider for a setting, shown as [display] (a percentage by default)
    /// and announced as [announce].
    Widget percentSlider({
      required String name,
      required double min,
      required double max,
      required int divisions,
      required double value,
      required ValueChanged<double?> onDragging,
      required ReaderPreferences Function(double value) changed,
      String Function(double value)? display,
      String Function(double value)? announce,
    }) {
      final show = display ?? (value) => '${(value * 100).round()}%';
      final say = announce ?? (value) => '${(value * 100).round()} percent';
      final percent = show(value);
      return Row(
        children: [
          Expanded(
            child: Slider(
              min: min,
              max: max,
              divisions: divisions,
              value: value,
              label: percent,
              semanticFormatterCallback: (value) => '$name ${say(value)}',
              onChanged: (value) => setState(() => onDragging(value)),
              onChangeEnd: (value) async {
                await _update(changed(value));
                if (mounted) setState(() => onDragging(null));
              },
            ),
          ),
          SizedBox(
            width: 48,
            child: ExcludeSemantics(
              child: Text(
                percent,
                textAlign: TextAlign.end,
                style: text.labelLarge,
              ),
            ),
          ),
        ],
      );
    }

    // How pages move when turned; shared by both formats, and only for
    // pages (a scrolling layout has no turns).
    List<Widget> pageTurn() => [
      heading('Page turn animation'),
      choice<PageTurnStyle>(
        const [
          (PageTurnStyle.slide, 'Slide'),
          (PageTurnStyle.cover, 'Cover'),
          (PageTurnStyle.curl, 'Curl'),
          (PageTurnStyle.none, 'None'),
        ],
        preferences.pageTurn,
        (style) => _update(preferences.copyWith(pageTurn: style)),
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenEdge,
          0,
          AppSpacing.screenEdge,
          AppSpacing.space24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reading settings', style: text.titleMedium),
            if (ref.read(readerBrightnessProvider.notifier).isSupported) ...[
              heading('Brightness'),
              const _BrightnessControl(),
            ],
            if (isEpub) ...[
              heading('Theme'),
              _ThemeChoice(
                preferences: preferences,
                onSelected: (theme) =>
                    _update(preferences.copyWith(theme: theme)),
              ),
              heading('Font'),
              choice<FontFace>(
                const [
                  (FontFace.original, 'Original'),
                  (FontFace.serif, 'Serif'),
                  (FontFace.sansSerif, 'Sans-serif'),
                ],
                preferences.fontFace,
                (face) => _update(preferences.copyWith(fontFace: face)),
              ),
              heading('Text size'),
              percentSlider(
                name: 'Text size',
                min: ReaderPreferences.minFontScale,
                max: ReaderPreferences.maxFontScale,
                divisions: 12,
                value: _draggingScale ?? preferences.fontScale,
                onDragging: (value) => _draggingScale = value,
                changed: (value) => preferences.copyWith(fontScale: value),
              ),
              heading('Side margins'),
              percentSlider(
                name: 'Side margins',
                min: ReaderPreferences.minPageMargins,
                max: ReaderPreferences.maxPageMargins,
                divisions: 6,
                value: _draggingMargins ?? preferences.pageMargins,
                onDragging: (value) => _draggingMargins = value,
                changed: (value) => preferences.copyWith(pageMargins: value),
              ),
              heading('Top and bottom margins'),
              percentSlider(
                name: 'Top and bottom margins',
                min: ReaderPreferences.minVerticalMargins,
                max: ReaderPreferences.maxVerticalMargins,
                divisions: 8,
                value: _draggingVertical ?? preferences.verticalMargins,
                onDragging: (value) => _draggingVertical = value,
                changed: (value) =>
                    preferences.copyWith(verticalMargins: value),
                // Space in logical pixels; "None" reads better than 0.
                display: (value) => value == 0 ? 'None' : '${value.round()}',
                announce: (value) =>
                    value == 0 ? 'none' : '${value.round()} points',
              ),
              heading('Text alignment'),
              choice<TextAlignment>(
                const [
                  (TextAlignment.original, 'Original'),
                  (TextAlignment.start, 'Left'),
                  (TextAlignment.justify, 'Justified'),
                ],
                preferences.textAlignment,
                (alignment) =>
                    _update(preferences.copyWith(textAlignment: alignment)),
              ),
              heading('Page turning'),
              choice<PageLayout>(
                const [
                  (PageLayout.paginated, 'Pages'),
                  (PageLayout.scroll, 'Scroll'),
                ],
                preferences.epubLayout,
                (layout) => _update(preferences.copyWith(epubLayout: layout)),
              ),
              if (preferences.epubLayout == PageLayout.paginated) ...pageTurn(),
            ] else ...[
              heading('Theme'),
              choice<PdfTheme>(
                const [(PdfTheme.light, 'Light'), (PdfTheme.dark, 'Dark')],
                preferences.pdfTheme,
                (theme) => _update(preferences.copyWith(pdfTheme: theme)),
              ),
              if (preferences.pdfTheme == PdfTheme.dark &&
                  pdfDarkStyle != null) ...[
                heading('Pictures in this book'),
                choice<PdfDarkStyle>(
                  const [
                    (PdfDarkStyle.invertAll, 'Invert all'),
                    (PdfDarkStyle.keepColors, 'Keep colours'),
                  ],
                  pdfDarkStyle,
                  _setPdfDarkStyle,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.space8),
                  child: Text(switch (pdfDarkStyle) {
                    PdfDarkStyle.invertAll =>
                      'Every colour is inverted, pictures included.',
                    PdfDarkStyle.keepColors =>
                      'Pictures keep their colours, but their light and '
                          'dark parts swap.',
                  }, style: text.bodySmall),
                ),
              ],
              heading('Page turning'),
              choice<PageLayout>(
                const [
                  (PageLayout.paginated, 'Pages'),
                  (PageLayout.scroll, 'Scroll'),
                ],
                preferences.pdfLayout,
                (layout) => _update(preferences.copyWith(pdfLayout: layout)),
              ),
              if (preferences.pdfLayout == PageLayout.paginated) ...[
                ...pageTurn(),
                if (canCrop)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Crop margins'),
                    subtitle: const Text(
                      'Trims the blank border around the text, so it fills '
                      'the screen.',
                    ),
                    value: preferences.pdfCropMargins,
                    onChanged: (crop) =>
                        _update(preferences.copyWith(pdfCropMargins: crop)),
                  ),
              ],
              // A cropped page is always shown whole.
              if (pageFit &&
                  !(canCrop &&
                      preferences.pdfLayout == PageLayout.paginated &&
                      preferences.pdfCropMargins)) ...[
                heading('Page fit'),
                choice<PdfPageFit>(
                  const [
                    (PdfPageFit.width, 'Fit width'),
                    (PdfPageFit.page, 'Whole page'),
                  ],
                  preferences.pdfFit,
                  (fit) => _update(preferences.copyWith(pdfFit: fit)),
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.space24),
            TextButton.icon(
              onPressed: () => _update(_reset(preferences)),
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset to defaults'),
            ),
          ],
        ),
      ),
    );
  }

  /// Resets only the settings shown for this format.
  ReaderPreferences _reset(ReaderPreferences current) {
    const defaults = ReaderPreferences();
    return widget.format == PublicationFormat.epub
        ? current.copyWith(
            theme: defaults.theme,
            fontScale: defaults.fontScale,
            epubLayout: defaults.epubLayout,
            pageMargins: defaults.pageMargins,
            verticalMargins: defaults.verticalMargins,
            textAlignment: defaults.textAlignment,
            fontFace: defaults.fontFace,
            pageTurn: defaults.pageTurn,
          )
        : current.copyWith(
            pdfTheme: defaults.pdfTheme,
            pdfLayout: defaults.pdfLayout,
            pdfFit: defaults.pdfFit,
            pdfCropMargins: defaults.pdfCropMargins,
            pageTurn: defaults.pageTurn,
          );
  }
}

/// Window brightness for reading: a slider that changes the screen while
/// it is dragged, and a switch to let the system decide again. Dragging the
/// slider turns "Match system brightness" off.
class _BrightnessControl extends ConsumerStatefulWidget {
  const _BrightnessControl();

  @override
  ConsumerState<_BrightnessControl> createState() => _BrightnessControlState();
}

class _BrightnessControlState extends ConsumerState<_BrightnessControl> {
  double? _dragging;

  ReaderBrightnessController get _controller =>
      ref.read(readerBrightnessProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final brightness = ref.watch(readerBrightnessProvider);
    final level = _dragging ?? brightness.level;
    final followsSystem = brightness.followsSystem && _dragging == null;
    String percent(double value) => '${(value * 100).round()}%';
    final colors = context.colorTokens;
    // While the system decides, the slider is shown muted: its position is
    // the level last chosen, not the screen's current brightness.
    final slider = SliderTheme.of(context).copyWith(
      activeTrackColor: followsSystem ? colors.textTertiary : null,
      thumbColor: followsSystem ? colors.textTertiary : null,
    );
    return Column(
      children: [
        Row(
          children: [
            const ExcludeSemantics(child: Icon(Icons.brightness_low)),
            Expanded(
              child: SliderTheme(
                data: slider,
                child: Slider(
                  min: ReaderBrightness.minLevel,
                  max: ReaderBrightness.maxLevel,
                  value: level,
                  label: percent(level),
                  semanticFormatterCallback: (value) => followsSystem
                      ? 'Brightness, matching the system'
                      : 'Brightness ${percent(value)}',
                  onChanged: (value) {
                    setState(() => _dragging = value);
                    _controller.preview(value);
                  },
                  onChangeEnd: (value) async {
                    await _controller.save(
                      ReaderBrightness(followsSystem: false, level: value),
                    );
                    if (mounted) setState(() => _dragging = null);
                  },
                ),
              ),
            ),
            const ExcludeSemantics(child: Icon(Icons.brightness_high)),
            SizedBox(
              width: 56,
              child: ExcludeSemantics(
                child: Text(
                  followsSystem ? 'Auto' : percent(level),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Match system brightness'),
          value: followsSystem,
          onChanged: (follows) => _controller.save(
            ReaderBrightness(followsSystem: follows, level: brightness.level),
          ),
        ),
      ],
    );
  }
}

/// Reading themes as chips, each with a swatch of its page and text colours
/// so the choice can be seen before it is made. The label names each theme,
/// so colour is never the only cue.
class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({required this.preferences, required this.onSelected});

  final ReaderPreferences preferences;
  final ValueChanged<ReadingTheme> onSelected;

  static const _labels = {
    ReadingTheme.system: 'System',
    ReadingTheme.light: 'Light',
    ReadingTheme.dark: 'Dark',
    ReadingTheme.sepia: 'Sepia',
    ReadingTheme.twilight: 'Twilight',
  };

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final border = context.colorTokens.border;
    return Wrap(
      spacing: AppSpacing.space8,
      runSpacing: AppSpacing.space8,
      children: [
        for (final theme in ReadingTheme.values)
          Builder(
            builder: (context) {
              final colors = resolveAppearance(
                preferences.copyWith(theme: theme),
                brightness,
              );
              return ChoiceChip(
                showCheckmark: false,
                selected: preferences.theme == theme,
                onSelected: (_) => onSelected(theme),
                avatar: ExcludeSemantics(
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.background,
                      shape: BoxShape.circle,
                      border: Border.all(color: border),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'A',
                      style: TextStyle(
                        color: colors.foreground,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                label: Text(_labels[theme]!),
              );
            },
          ),
      ],
    );
  }
}

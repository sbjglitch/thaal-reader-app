import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_color_tokens.dart';
import '../../../app/theme/app_spacing_tokens.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../../../domain/entities/app_preferences.dart';
import '../../backup/presentation/backup_section.dart';
import '../application/app_theme_controller.dart';

/// Settings tab (UI/UX §7.10). Only settings that work are shown.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appThemeProvider);
    final backupSupported = ref.watch(backupSaverProvider).isSupported;
    return Scaffold(
      appBar: tabAppBar(context, title: 'Settings'),
      body: ReadableWidth(
        builder: (_, sides) => ListView(
          padding: sides,
          children: [
            const _SectionHeader('Appearance'),
            RadioGroup<AppThemePreference>(
              groupValue: theme,
              onChanged: (value) {
                if (value != null) _select(context, ref, value);
              },
              child: Column(
                children: [
                  for (final option in AppThemePreference.values)
                    RadioListTile<AppThemePreference>(
                      value: option,
                      title: Text(_label(option)),
                      subtitle: option == AppThemePreference.system
                          ? const Text('Match the device setting')
                          : null,
                    ),
                ],
              ),
            ),
            if (backupSupported) ...[
              const _SectionHeader('Data'),
              const BackupSection(),
            ],
            const _SectionHeader('About'),
            const _AboutSection(),
          ],
        ),
      ),
    );
  }

  static String _label(AppThemePreference theme) => switch (theme) {
    AppThemePreference.system => 'System',
    AppThemePreference.light => 'Light',
    AppThemePreference.dark => 'Dark',
  };

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    AppThemePreference theme,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await ref.read(appThemeProvider.notifier).select(theme);
    if (!saved) {
      messenger.showSnackBar(
        const SnackBar(content: Text('The theme could not be changed.')),
      );
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenEdge,
        AppSpacing.space16,
        AppSpacing.screenEdge,
        AppSpacing.space4,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: context.colorTokens.textSecondary),
        ),
      ),
    );
  }
}

/// Version, the offline promise, and the licences of bundled packages.
class _AboutSection extends ConsumerWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Shown blank until known; the version is not worth an error state.
    final version = ref.watch(appVersionProvider).value;
    return Column(
      children: [
        ListTile(title: const Text('Version'), subtitle: Text(version ?? '')),
        const ListTile(
          title: Text('Privacy'),
          subtitle: Text(
            'Reado works offline and has no accounts. Your books and '
            'reading data stay on this device unless you save a backup.',
          ),
        ),
        // Credit the dictionary's licence asks for (CC BY 4.0).
        const ListTile(
          title: Text('Dictionary'),
          subtitle: Text(
            'Open English WordNet 2025 by the Open English WordNet team, '
            'based on Princeton WordNet. Licensed under CC BY 4.0.',
          ),
        ),
        ListTile(
          title: const Text('Open-source licences'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'Reado',
            applicationVersion: version,
            useRootNavigator: true,
          ),
        ),
      ],
    );
  }
}

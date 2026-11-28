import 'package:flutter/material.dart';

import '../../app/theme/app_spacing_tokens.dart';

/// App bar for the four tab screens: a large serif title, with [actions] on
/// the right (UI/UX §7.1) and an optional [bottom], such as a tab bar.
/// Screens opened from a tab use a plain [AppBar].
AppBar tabAppBar(
  BuildContext context, {
  required String title,
  List<Widget> actions = const [],
  PreferredSizeWidget? bottom,
}) {
  return AppBar(
    toolbarHeight: 72,
    titleSpacing: AppSpacing.screenEdge,
    title: Text(title),
    titleTextStyle: Theme.of(context).textTheme.displaySmall,
    actions: [
      ...actions,
      const SizedBox(width: AppSpacing.space8),
    ],
    bottom: bottom,
  );
}

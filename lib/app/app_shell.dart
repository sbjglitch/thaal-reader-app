import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/app_icons.dart';

/// Bottom-navigation shell for the four primary destinations (UI/UX §6.1).
/// Each branch keeps its own navigator, so switching tabs preserves state.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    NavigationDestination(
      icon: AppIcon(AppIconGlyph.library),
      label: 'Library',
    ),
    NavigationDestination(
      icon: AppIcon(AppIconGlyph.collections),
      label: 'Collections',
    ),
    NavigationDestination(
      icon: AppIcon(AppIconGlyph.bookmarks),
      label: 'Bookmarks',
    ),
    NavigationDestination(
      icon: AppIcon(AppIconGlyph.settings),
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          destinations: _destinations,
          // Re-selecting the current tab returns it to its root screen.
          onDestinationSelected: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
        ),
      ),
    );
  }
}

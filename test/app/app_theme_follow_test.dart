import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thaal/app/app.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/data/preferences/app_preferences_store.dart';
import 'package:thaal/features/library/application/library_items.dart';

/// The app's brightness while the device switches between light and dark.
Future<List<Brightness>> _brightnessesWith(
  WidgetTester tester, {
  String? savedTheme,
}) async {
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  if (savedTheme != null) {
    await preferences.setString(AppPreferencesStore.themeKey, savedTheme);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        libraryItemsProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const ThaalApp(),
    ),
  );
  await tester.pumpAndSettle();
  Brightness current() =>
      Theme.of(tester.element(find.byType(NavigationBar))).brightness;

  final seen = [current()];
  for (final device in [Brightness.dark, Brightness.light]) {
    tester.platformDispatcher.platformBrightnessTestValue = device;
    await tester.pumpAndSettle();
    seen.add(current());
  }
  return seen;
}

void main() {
  testWidgets('the System theme follows the device while open', (tester) async {
    expect(await _brightnessesWith(tester), [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]);
  });

  testWidgets('a chosen theme stays when the device changes', (tester) async {
    expect(
      await _brightnessesWith(tester, savedTheme: 'light'),
      everyElement(Brightness.light),
    );
    expect(
      await _brightnessesWith(tester, savedTheme: 'dark'),
      everyElement(Brightness.dark),
    );
  });
}

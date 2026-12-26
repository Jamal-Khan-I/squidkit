import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidkit/app/theme/liquid_tokens.dart';
import 'package:squidkit/app/theme/theme_notifier.dart';
import 'package:squidkit/core/database/app_database.dart';

void main() {
  group('AppDatabase preferences', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('creates default singleton preference row on first read', () async {
      final prefs = await db.getOrCreatePreferences();

      expect(prefs.id, 1);
      expect(prefs.themeMode, 'system');
      expect(prefs.accent, 'vermilion');
      expect(prefs.hasCompletedWelcome, isFalse);
    });

    test('persists theme mode, accent, and welcome flag updates', () async {
      await db.updateThemeMode('dark');
      await db.updateAccent('cobalt');
      await db.setWelcomeCompleted(true);

      final prefs = await db.getOrCreatePreferences();

      expect(prefs.themeMode, 'dark');
      expect(prefs.accent, 'cobalt');
      expect(prefs.hasCompletedWelcome, isTrue);
    });
  });

  group('ThemeNotifier', () {
    test('loads defaults and updates persisted Drift preferences', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );

      final initial = await container.read(themeNotifierProvider.future);
      expect(initial.themeMode, ThemeMode.system);
      expect(initial.accent, LiquidAccent.vermilion);
      expect(initial.hasCompletedWelcome, isFalse);

      final notifier = container.read(themeNotifierProvider.notifier);
      await notifier.setThemeMode(ThemeMode.light);
      await notifier.setAccent(LiquidAccent.monochrome);
      await notifier.setWelcomeCompleted(true);

      final updated = container.read(themeNotifierProvider).requireValue;
      expect(updated.themeMode, ThemeMode.light);
      expect(updated.accent, LiquidAccent.monochrome);
      expect(updated.hasCompletedWelcome, isTrue);

      final row = await db.getOrCreatePreferences();
      expect(row.themeMode, 'light');
      expect(row.accent, 'monochrome');
      expect(row.hasCompletedWelcome, isTrue);
    });
  });
}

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
      expect(prefs.hasCompletedOnboarding, isFalse);
    });

    test('persists theme mode, accent, and onboarding flags', () async {
      await db.updateThemeMode('dark');
      await db.updateAccent('cobalt');
      await db.setOnboardingCompleted(true);

      final prefs = await db.getOrCreatePreferences();

      expect(prefs.themeMode, 'dark');
      expect(prefs.accent, 'cobalt');
      expect(prefs.hasCompletedWelcome, isTrue);
      expect(prefs.hasCompletedOnboarding, isTrue);
    });
  });

  group('AppDatabase migrations', () {
    test('migrates v1 app_preferences to v2 preserving user data', () async {
      final migratedDb = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
              CREATE TABLE app_preferences (
                id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                theme_mode TEXT NOT NULL DEFAULT 'system',
                accent TEXT NOT NULL DEFAULT 'vermilion',
                has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
              );
            ''');
            rawDb.execute('''
              INSERT INTO app_preferences (id, theme_mode, accent, has_completed_welcome)
              VALUES (1, 'dark', 'cobalt', 1);
            ''');
            rawDb.execute('PRAGMA user_version = 1;');
          },
        ),
      );
      addTearDown(migratedDb.close);

      final prefs = await migratedDb.getOrCreatePreferences();
      expect(prefs.themeMode, 'dark');
      expect(prefs.accent, 'cobalt');
      expect(prefs.hasCompletedWelcome, isTrue);
      expect(prefs.hasCompletedOnboarding, isTrue);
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
      expect(initial.hasCompletedOnboarding, isFalse);

      final notifier = container.read(themeNotifierProvider.notifier);
      await notifier.setThemeMode(ThemeMode.light);
      await notifier.setAccent(LiquidAccent.monochrome);
      await notifier.setOnboardingCompleted(true);

      final updated = container.read(themeNotifierProvider).requireValue;
      expect(updated.themeMode, ThemeMode.light);
      expect(updated.accent, LiquidAccent.monochrome);
      expect(updated.hasCompletedWelcome, isTrue);
      expect(updated.hasCompletedOnboarding, isTrue);

      final row = await db.getOrCreatePreferences();
      expect(row.themeMode, 'light');
      expect(row.accent, 'monochrome');
      expect(row.hasCompletedWelcome, isTrue);
      expect(row.hasCompletedOnboarding, isTrue);
    });
  });
}

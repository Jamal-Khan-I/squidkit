import 'package:drift/drift.dart' show Value;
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

    test('migrates v2 schema to v3 creating ai_provider_keys table', () async {
      final migratedDb = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
              CREATE TABLE app_preferences (
                id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                theme_mode TEXT NOT NULL DEFAULT 'system',
                accent TEXT NOT NULL DEFAULT 'vermilion',
                has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                has_completed_onboarding INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_onboarding IN (0, 1)),
                updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
              );
            ''');
            rawDb.execute('''
              INSERT INTO app_preferences (id, theme_mode, accent, has_completed_welcome, has_completed_onboarding)
              VALUES (1, 'light', 'vermilion', 1, 1);
            ''');
            rawDb.execute('PRAGMA user_version = 2;');
          },
        ),
      );
      addTearDown(migratedDb.close);

      final prefs = await migratedDb.getOrCreatePreferences();
      expect(prefs.themeMode, 'light');
      expect(prefs.hasCompletedOnboarding, isTrue);

      final keys = await migratedDb.getAiProviderKeys();
      expect(keys, isEmpty);
    });

    test(
      'migrates v3 ai_provider_keys schema to v4 preserving existing keys',
      () async {
        final migratedDb = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
                CREATE TABLE app_preferences (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  theme_mode TEXT NOT NULL DEFAULT 'system',
                  accent TEXT NOT NULL DEFAULT 'vermilion',
                  has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                  has_completed_onboarding INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_onboarding IN (0, 1)),
                  updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
              rawDb.execute('''
                INSERT INTO app_preferences (id, theme_mode, accent, has_completed_welcome, has_completed_onboarding)
                VALUES (1, 'dark', 'vermilion', 1, 1);
              ''');
              rawDb.execute('''
                CREATE TABLE ai_provider_keys (
                  id TEXT NOT NULL PRIMARY KEY,
                  provider TEXT NOT NULL,
                  label TEXT NOT NULL,
                  model_id TEXT NOT NULL,
                  masked_suffix TEXT NOT NULL,
                  priority_order INTEGER NOT NULL DEFAULT 0,
                  is_enabled INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
                  cooldown_until INTEGER NULL,
                  consecutive_failures INTEGER NOT NULL DEFAULT 0,
                  total_requests INTEGER NOT NULL DEFAULT 0,
                  last_error_code TEXT NULL,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
              rawDb.execute('''
                INSERT INTO ai_provider_keys (id, provider, label, model_id, masked_suffix, priority_order)
                VALUES ('k1', 'gemini', 'My Gemini', 'gemini-3.8-flash', '9A2F', 0);
              ''');
              rawDb.execute('PRAGMA user_version = 3;');
            },
          ),
        );
        addTearDown(migratedDb.close);

        final keys = await migratedDb.getAiProviderKeys();
        expect(keys.length, 1);
        final k = keys.single;
        expect(k.id, 'k1');
        expect(k.label, 'My Gemini');
        expect(k.maskedSuffix, '9A2F');
        expect(k.discoveredModelsJson, '[]');
        expect(k.detectedTier, 'unknown');
        expect(k.routingPreference, 'autoBest');
        expect(k.autoSelectModel, isTrue);
        expect(k.supportsAudioTranscription, isFalse);
        expect(k.cooldownReason, 'none');
      },
    );

    test(
      'migrates v4 schema to v5 creating drafts and draft_versions',
      () async {
        final migratedDb = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
              CREATE TABLE app_preferences (
                id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                theme_mode TEXT NOT NULL DEFAULT 'system',
                accent TEXT NOT NULL DEFAULT 'vermilion',
                has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                has_completed_onboarding INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_onboarding IN (0, 1)),
                updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
              );
            ''');
              rawDb.execute('''
              INSERT INTO app_preferences (id, theme_mode, accent, has_completed_welcome, has_completed_onboarding)
              VALUES (1, 'light', 'cobalt', 1, 1);
            ''');
              rawDb.execute('''
              CREATE TABLE ai_provider_keys (
                id TEXT NOT NULL PRIMARY KEY,
                provider TEXT NOT NULL,
                label TEXT NOT NULL,
                model_id TEXT NOT NULL,
                masked_suffix TEXT NOT NULL,
                priority_order INTEGER NOT NULL DEFAULT 0,
                is_enabled INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
                cooldown_until INTEGER NULL,
                consecutive_failures INTEGER NOT NULL DEFAULT 0,
                total_requests INTEGER NOT NULL DEFAULT 0,
                last_error_code TEXT NULL,
                created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
                discovered_models_json TEXT NOT NULL DEFAULT '[]',
                detected_tier TEXT NOT NULL DEFAULT 'unknown',
                routing_preference TEXT NOT NULL DEFAULT 'autoBest',
                auto_select_model INTEGER NOT NULL DEFAULT 1 CHECK (auto_select_model IN (0, 1)),
                preferred_model_override TEXT NULL,
                custom_base_url TEXT NULL,
                supports_audio_transcription INTEGER NOT NULL DEFAULT 0 CHECK (supports_audio_transcription IN (0, 1)),
                cooldown_reason TEXT NOT NULL DEFAULT 'none',
                last_synced_at INTEGER NULL
              );
            ''');
              rawDb.execute('PRAGMA user_version = 4;');
            },
          ),
        );
        addTearDown(migratedDb.close);

        final prefs = await migratedDb.getOrCreatePreferences();
        expect(prefs.themeMode, 'light');
        expect(prefs.accent, 'cobalt');
        expect(prefs.profileDisplayName, '');
        expect(prefs.profileHeadline, '');

        expect(await migratedDb.getDrafts(), isEmpty);

        await migratedDb.insertDraft(
          DraftsCompanion.insert(
            id: 'd1',
            title: const Value('First hook'),
            body: const Value('Testing migration.'),
            wordCount: const Value(2),
            charCount: const Value(18),
          ),
        );
        await migratedDb.insertDraftVersion(
          DraftVersionsCompanion.insert(
            id: 'v1',
            draftId: 'd1',
            title: const Value('First hook'),
            body: const Value('Testing migration.'),
            note: const Value('Initial'),
          ),
        );

        expect((await migratedDb.getDrafts()).length, 1);
        expect((await migratedDb.getDraftVersions('d1')).length, 1);

        // Deleting draft cascades to draft_versions.
        await migratedDb.deleteDraft('d1');
        expect(await migratedDb.getDrafts(), isEmpty);
        expect(await migratedDb.getDraftVersions('d1'), isEmpty);
      },
    );

    test(
      'migrates v4 schema to v5 creating drafts and draft_versions',
      () async {
        final migratedDb = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
              CREATE TABLE app_preferences (
                id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                theme_mode TEXT NOT NULL DEFAULT 'system',
                accent TEXT NOT NULL DEFAULT 'vermilion',
                has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                has_completed_onboarding INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_onboarding IN (0, 1)),
                updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
              );
            ''');
              rawDb.execute('''
              INSERT INTO app_preferences (id, theme_mode, accent, has_completed_welcome, has_completed_onboarding)
              VALUES (1, 'light', 'cobalt', 1, 1);
            ''');
              rawDb.execute('''
              CREATE TABLE ai_provider_keys (
                id TEXT NOT NULL PRIMARY KEY,
                provider TEXT NOT NULL,
                label TEXT NOT NULL,
                model_id TEXT NOT NULL,
                masked_suffix TEXT NOT NULL,
                priority_order INTEGER NOT NULL DEFAULT 0,
                is_enabled INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
                cooldown_until INTEGER NULL,
                consecutive_failures INTEGER NOT NULL DEFAULT 0,
                total_requests INTEGER NOT NULL DEFAULT 0,
                last_error_code TEXT NULL,
                created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
                discovered_models_json TEXT NOT NULL DEFAULT '[]',
                detected_tier TEXT NOT NULL DEFAULT 'unknown',
                routing_preference TEXT NOT NULL DEFAULT 'autoBest',
                auto_select_model INTEGER NOT NULL DEFAULT 1 CHECK (auto_select_model IN (0, 1)),
                preferred_model_override TEXT NULL,
                custom_base_url TEXT NULL,
                supports_audio_transcription INTEGER NOT NULL DEFAULT 0 CHECK (supports_audio_transcription IN (0, 1)),
                cooldown_reason TEXT NOT NULL DEFAULT 'none',
                last_synced_at INTEGER NULL
              );
            ''');
              rawDb.execute('PRAGMA user_version = 4;');
            },
          ),
        );
        addTearDown(migratedDb.close);

        final prefs = await migratedDb.getOrCreatePreferences();
        expect(prefs.themeMode, 'light');
        expect(prefs.accent, 'cobalt');
        expect(prefs.profileDisplayName, '');
        expect(prefs.profileHeadline, '');

        expect(await migratedDb.getDrafts(), isEmpty);

        await migratedDb.insertDraft(
          DraftsCompanion.insert(
            id: 'd1',
            title: const Value('First hook'),
            body: const Value('Testing migration.'),
            wordCount: const Value(2),
            charCount: const Value(18),
          ),
        );
        await migratedDb.insertDraftVersion(
          DraftVersionsCompanion.insert(
            id: 'v1',
            draftId: 'd1',
            title: const Value('First hook'),
            body: const Value('Testing migration.'),
            note: const Value('Initial'),
          ),
        );

        expect((await migratedDb.getDrafts()).length, 1);
        expect((await migratedDb.getDraftVersions('d1')).length, 1);

        // Deleting draft cascades to draft_versions.
        await migratedDb.deleteDraft('d1');
        expect(await migratedDb.getDrafts(), isEmpty);
        expect(await migratedDb.getDraftVersions('d1'), isEmpty);
      },
    );

    test('migrates v5 drafts schema to v6 adding mediaType, mediaPathsJson, pdfTitle', () async {
      final migratedDb = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
                CREATE TABLE app_preferences (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  theme_mode TEXT NOT NULL DEFAULT 'system',
                  accent TEXT NOT NULL DEFAULT 'vermilion',
                  has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                  has_completed_onboarding INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_onboarding IN (0, 1)),
                  profile_display_name TEXT NOT NULL DEFAULT '',
                  profile_headline TEXT NOT NULL DEFAULT '',
                  profile_avatar_path TEXT NULL,
                  updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
            rawDb.execute('''
                CREATE TABLE ai_provider_keys (
                  id TEXT NOT NULL PRIMARY KEY,
                  provider TEXT NOT NULL,
                  label TEXT NOT NULL,
                  model_id TEXT NOT NULL,
                  masked_suffix TEXT NOT NULL,
                  priority_order INTEGER NOT NULL DEFAULT 0,
                  is_enabled INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
                  cooldown_until INTEGER NULL,
                  consecutive_failures INTEGER NOT NULL DEFAULT 0,
                  total_requests INTEGER NOT NULL DEFAULT 0,
                  last_error_code TEXT NULL,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
                  discovered_models_json TEXT NOT NULL DEFAULT '[]',
                  detected_tier TEXT NOT NULL DEFAULT 'unknown',
                  routing_preference TEXT NOT NULL DEFAULT 'autoBest',
                  auto_select_model INTEGER NOT NULL DEFAULT 1 CHECK (auto_select_model IN (0, 1)),
                  preferred_model_override TEXT NULL,
                  custom_base_url TEXT NULL,
                  supports_audio_transcription INTEGER NOT NULL DEFAULT 0 CHECK (supports_audio_transcription IN (0, 1)),
                  cooldown_reason TEXT NOT NULL DEFAULT 'none',
                  last_synced_at INTEGER NULL
                );
              ''');
            rawDb.execute('''
                CREATE TABLE drafts (
                  id TEXT NOT NULL PRIMARY KEY,
                  title TEXT NOT NULL DEFAULT '',
                  body TEXT NOT NULL DEFAULT '',
                  status TEXT NOT NULL DEFAULT 'draft',
                  creator_mode TEXT NOT NULL DEFAULT 'builder',
                  tags_json TEXT NOT NULL DEFAULT '[]',
                  scheduled_at INTEGER NULL,
                  human_score REAL NULL,
                  word_count INTEGER NOT NULL DEFAULT 0,
                  char_count INTEGER NOT NULL DEFAULT 0,
                  is_pinned INTEGER NOT NULL DEFAULT 0 CHECK (is_pinned IN (0, 1)),
                  attachment_ratio TEXT NULL,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
                  updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
            rawDb.execute('''
                CREATE TABLE draft_versions (
                  id TEXT NOT NULL PRIMARY KEY,
                  draft_id TEXT NOT NULL REFERENCES drafts(id) ON DELETE CASCADE,
                  title TEXT NOT NULL DEFAULT '',
                  body TEXT NOT NULL DEFAULT '',
                  human_score REAL NULL,
                  word_count INTEGER NOT NULL DEFAULT 0,
                  char_count INTEGER NOT NULL DEFAULT 0,
                  note TEXT NOT NULL DEFAULT 'Auto-snapshot',
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
            rawDb.execute('''
                INSERT INTO drafts (id, title, body, word_count, char_count)
                VALUES ('d-old', 'Old hook', 'Preserved body text.', 3, 20);
              ''');
            rawDb.execute('PRAGMA user_version = 5;');
          },
        ),
      );
      addTearDown(migratedDb.close);

      final rows = await migratedDb.getDrafts();
      expect(rows.length, 1);
      expect(rows.single.id, 'd-old');
      expect(rows.single.mediaType, 'none');
      expect(rows.single.mediaPathsJson, '[]');
      expect(rows.single.pdfTitle, isNull);
    });

    test('migrates v5 drafts schema to v6 adding mediaType, mediaPathsJson, pdfTitle', () async {
      final migratedDb = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
                CREATE TABLE app_preferences (
                  id INTEGER NOT NULL PRIMARY KEY DEFAULT 1,
                  theme_mode TEXT NOT NULL DEFAULT 'system',
                  accent TEXT NOT NULL DEFAULT 'vermilion',
                  has_completed_welcome INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_welcome IN (0, 1)),
                  has_completed_onboarding INTEGER NOT NULL DEFAULT 0 CHECK (has_completed_onboarding IN (0, 1)),
                  profile_display_name TEXT NOT NULL DEFAULT '',
                  profile_headline TEXT NOT NULL DEFAULT '',
                  profile_avatar_path TEXT NULL,
                  updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
            rawDb.execute('''
                CREATE TABLE ai_provider_keys (
                  id TEXT NOT NULL PRIMARY KEY,
                  provider TEXT NOT NULL,
                  label TEXT NOT NULL,
                  model_id TEXT NOT NULL,
                  masked_suffix TEXT NOT NULL,
                  priority_order INTEGER NOT NULL DEFAULT 0,
                  is_enabled INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
                  cooldown_until INTEGER NULL,
                  consecutive_failures INTEGER NOT NULL DEFAULT 0,
                  total_requests INTEGER NOT NULL DEFAULT 0,
                  last_error_code TEXT NULL,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
                  discovered_models_json TEXT NOT NULL DEFAULT '[]',
                  detected_tier TEXT NOT NULL DEFAULT 'unknown',
                  routing_preference TEXT NOT NULL DEFAULT 'autoBest',
                  auto_select_model INTEGER NOT NULL DEFAULT 1 CHECK (auto_select_model IN (0, 1)),
                  preferred_model_override TEXT NULL,
                  custom_base_url TEXT NULL,
                  supports_audio_transcription INTEGER NOT NULL DEFAULT 0 CHECK (supports_audio_transcription IN (0, 1)),
                  cooldown_reason TEXT NOT NULL DEFAULT 'none',
                  last_synced_at INTEGER NULL
                );
              ''');
            rawDb.execute('''
                CREATE TABLE drafts (
                  id TEXT NOT NULL PRIMARY KEY,
                  title TEXT NOT NULL DEFAULT '',
                  body TEXT NOT NULL DEFAULT '',
                  status TEXT NOT NULL DEFAULT 'draft',
                  creator_mode TEXT NOT NULL DEFAULT 'builder',
                  tags_json TEXT NOT NULL DEFAULT '[]',
                  scheduled_at INTEGER NULL,
                  human_score REAL NULL,
                  word_count INTEGER NOT NULL DEFAULT 0,
                  char_count INTEGER NOT NULL DEFAULT 0,
                  is_pinned INTEGER NOT NULL DEFAULT 0 CHECK (is_pinned IN (0, 1)),
                  attachment_ratio TEXT NULL,
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP)),
                  updated_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
            rawDb.execute('''
                CREATE TABLE draft_versions (
                  id TEXT NOT NULL PRIMARY KEY,
                  draft_id TEXT NOT NULL REFERENCES drafts(id) ON DELETE CASCADE,
                  title TEXT NOT NULL DEFAULT '',
                  body TEXT NOT NULL DEFAULT '',
                  human_score REAL NULL,
                  word_count INTEGER NOT NULL DEFAULT 0,
                  char_count INTEGER NOT NULL DEFAULT 0,
                  note TEXT NOT NULL DEFAULT 'Auto-snapshot',
                  created_at INTEGER NOT NULL DEFAULT (strftime('%s', CURRENT_TIMESTAMP))
                );
              ''');
            rawDb.execute('''
                INSERT INTO drafts (id, title, body, word_count, char_count)
                VALUES ('d-old', 'Old hook', 'Preserved body text.', 3, 20);
              ''');
            rawDb.execute('PRAGMA user_version = 5;');
          },
        ),
      );
      addTearDown(migratedDb.close);

      final rows = await migratedDb.getDrafts();
      expect(rows.length, 1);
      expect(rows.single.id, 'd-old');
      expect(rows.single.mediaType, 'none');
      expect(rows.single.mediaPathsJson, '[]');
      expect(rows.single.pdfTitle, isNull);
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

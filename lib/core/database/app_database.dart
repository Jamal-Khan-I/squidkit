import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'app_database.g.dart';

/// Singleton user appearance & onboarding preferences persisted in SQLite.
/// Secrets and API keys must never be stored in this table.
class AppPreferences extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  TextColumn get accent => text().withDefault(const Constant('vermilion'))();
  BoolColumn get hasCompletedWelcome =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get hasCompletedOnboarding =>
      boolean().withDefault(const Constant(false))();
  TextColumn get profileDisplayName => text().withDefault(const Constant(''))();
  TextColumn get profileHeadline => text().withDefault(const Constant(''))();
  TextColumn get profileAvatarPath => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Non-sensitive metadata for configured AI provider keys.
/// Raw API keys are stored strictly in FlutterSecureStorage, never here.
@DataClassName('AiProviderKeyRow')
class AiProviderKeys extends Table {
  TextColumn get id => text()();
  TextColumn get provider => text()();
  TextColumn get label => text()();
  TextColumn get modelId => text()();
  TextColumn get maskedSuffix => text()();
  IntColumn get priorityOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  DateTimeColumn get cooldownUntil => dateTime().nullable()();
  IntColumn get consecutiveFailures =>
      integer().withDefault(const Constant(0))();
  IntColumn get totalRequests => integer().withDefault(const Constant(0))();
  TextColumn get lastErrorCode => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get discoveredModelsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get detectedTier =>
      text().withDefault(const Constant('unknown'))();
  TextColumn get routingPreference =>
      text().withDefault(const Constant('autoBest'))();
  BoolColumn get autoSelectModel =>
      boolean().withDefault(const Constant(true))();
  TextColumn get preferredModelOverride => text().nullable()();
  TextColumn get customBaseUrl => text().nullable()();
  BoolColumn get supportsAudioTranscription =>
      boolean().withDefault(const Constant(false))();
  TextColumn get cooldownReason => text().withDefault(const Constant('none'))();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local-first LinkedIn post drafts stored in SQLite.
@DataClassName('DraftRow')
class Drafts extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get creatorMode => text().withDefault(const Constant('builder'))();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  DateTimeColumn get scheduledAt => dateTime().nullable()();
  RealColumn get humanScore => real().nullable()();
  IntColumn get wordCount => integer().withDefault(const Constant(0))();
  IntColumn get charCount => integer().withDefault(const Constant(0))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  TextColumn get attachmentRatio => text().nullable()();
  TextColumn get mediaType => text().withDefault(const Constant('none'))();
  TextColumn get mediaPathsJson => text().withDefault(const Constant('[]'))();
  TextColumn get pdfTitle => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Lightweight automatic snapshot history for restoring previous draft states.
@DataClassName('DraftVersionRow')
class DraftVersions extends Table {
  TextColumn get id => text()();
  TextColumn get draftId =>
      text().references(Drafts, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  RealColumn get humanScore => real().nullable()();
  IntColumn get wordCount => integer().withDefault(const Constant(0))();
  IntColumn get charCount => integer().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant('Auto-snapshot'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [AppPreferences, AiProviderKeys, Drafts, DraftVersions])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onCreate: (migrator) async {
      await migrator.createAll();
      await into(appPreferences)
          .insertOnConflictUpdate(const AppPreferencesCompanion(id: Value(1)));
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(
          appPreferences,
          appPreferences.hasCompletedOnboarding,
        );
        await customStatement(
          'UPDATE app_preferences '
          'SET has_completed_onboarding = has_completed_welcome',
        );
      }
      if (from < 3) {
        await migrator.createTable(aiProviderKeys);
      } else if (from < 4) {
        await migrator.addColumn(
          aiProviderKeys,
          aiProviderKeys.discoveredModelsJson,
        );
        await migrator.addColumn(aiProviderKeys, aiProviderKeys.detectedTier);
        await migrator.addColumn(
          aiProviderKeys,
          aiProviderKeys.routingPreference,
        );
        await migrator.addColumn(
          aiProviderKeys,
          aiProviderKeys.autoSelectModel,
        );
        await migrator.addColumn(
          aiProviderKeys,
          aiProviderKeys.preferredModelOverride,
        );
        await migrator.addColumn(aiProviderKeys, aiProviderKeys.customBaseUrl);
        await migrator.addColumn(
          aiProviderKeys,
          aiProviderKeys.supportsAudioTranscription,
        );
        await migrator.addColumn(aiProviderKeys, aiProviderKeys.cooldownReason);
        await migrator.addColumn(aiProviderKeys, aiProviderKeys.lastSyncedAt);
      }
      if (from < 5) {
        await migrator.addColumn(
          appPreferences,
          appPreferences.profileDisplayName,
        );
        await migrator.addColumn(
          appPreferences,
          appPreferences.profileHeadline,
        );
        await migrator.addColumn(
          appPreferences,
          appPreferences.profileAvatarPath,
        );
        await migrator.createTable(drafts);
        await migrator.createTable(draftVersions);
      } else if (from < 6) {
        await migrator.addColumn(drafts, drafts.mediaType);
        await migrator.addColumn(drafts, drafts.mediaPathsJson);
        await migrator.addColumn(drafts, drafts.pdfTitle);
      }
    },
  );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'squidkit_db');
  }

  Future<AppPreference> getOrCreatePreferences() async {
    final existing = await (select(
      appPreferences,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (existing != null) return existing;

    await into(appPreferences)
        .insertOnConflictUpdate(const AppPreferencesCompanion(id: Value(1)));
    return (select(appPreferences)..where((t) => t.id.equals(1))).getSingle();
  }

  Stream<AppPreference> watchPreferences() {
    return (select(
      appPreferences,
    )..where((t) => t.id.equals(1))).watchSingleOrNull().asyncMap((row) async {
      if (row != null) return row;
      return getOrCreatePreferences();
    });
  }

  Future<void> updateThemeMode(String mode) async {
    await getOrCreatePreferences();
    await (update(appPreferences)..where((t) => t.id.equals(1))).write(
      AppPreferencesCompanion(
        themeMode: Value(mode),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateAccent(String accentKey) async {
    await getOrCreatePreferences();
    await (update(appPreferences)..where((t) => t.id.equals(1))).write(
      AppPreferencesCompanion(
        accent: Value(accentKey),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setWelcomeCompleted(bool completed) =>
      setOnboardingCompleted(completed);

  Future<void> setOnboardingCompleted(bool completed) async {
    await getOrCreatePreferences();
    await (update(appPreferences)..where((t) => t.id.equals(1))).write(
      AppPreferencesCompanion(
        hasCompletedWelcome: Value(completed),
        hasCompletedOnboarding: Value(completed),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Stream<List<AiProviderKeyRow>> watchAiProviderKeys() {
    return (select(aiProviderKeys)..orderBy([
          (t) => OrderingTerm.asc(t.priorityOrder),
          (t) => OrderingTerm.asc(t.createdAt),
        ]))
        .watch();
  }

  Future<List<AiProviderKeyRow>> getAiProviderKeys() {
    return (select(aiProviderKeys)..orderBy([
          (t) => OrderingTerm.asc(t.priorityOrder),
          (t) => OrderingTerm.asc(t.createdAt),
        ]))
        .get();
  }

  Future<AiProviderKeyRow?> getAiProviderKeyById(String id) {
    return (select(
      aiProviderKeys,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> getNextAiKeyPriorityOrder() async {
    final rows = await getAiProviderKeys();
    if (rows.isEmpty) return 0;
    var maxOrder = rows.first.priorityOrder;
    for (final row in rows.skip(1)) {
      if (row.priorityOrder > maxOrder) maxOrder = row.priorityOrder;
    }
    return maxOrder + 1;
  }

  Future<void> insertAiProviderKey(AiProviderKeysCompanion entry) {
    return into(aiProviderKeys).insert(entry);
  }

  Future<void> updateAiProviderKeyMetadata({
    required String id,
    String? provider,
    String? label,
    String? modelId,
    String? maskedSuffix,
    bool? isEnabled,
    String? discoveredModelsJson,
    String? detectedTier,
    String? routingPreference,
    bool? autoSelectModel,
    String? preferredModelOverride,
    bool clearPreferredModelOverride = false,
    String? customBaseUrl,
    bool clearCustomBaseUrl = false,
    bool? supportsAudioTranscription,
    DateTime? lastSyncedAt,
    bool clearHealthState = false,
  }) {
    return (update(aiProviderKeys)..where((t) => t.id.equals(id))).write(
      AiProviderKeysCompanion(
        provider: provider != null ? Value(provider) : const Value.absent(),
        label: label != null ? Value(label) : const Value.absent(),
        modelId: modelId != null ? Value(modelId) : const Value.absent(),
        maskedSuffix: maskedSuffix != null
            ? Value(maskedSuffix)
            : const Value.absent(),
        isEnabled: isEnabled != null ? Value(isEnabled) : const Value.absent(),
        discoveredModelsJson: discoveredModelsJson != null
            ? Value(discoveredModelsJson)
            : const Value.absent(),
        detectedTier: detectedTier != null
            ? Value(detectedTier)
            : const Value.absent(),
        routingPreference: routingPreference != null
            ? Value(routingPreference)
            : const Value.absent(),
        autoSelectModel: autoSelectModel != null
            ? Value(autoSelectModel)
            : const Value.absent(),
        preferredModelOverride: clearPreferredModelOverride
            ? const Value(null)
            : (preferredModelOverride != null
                  ? Value(preferredModelOverride)
                  : const Value.absent()),
        customBaseUrl: clearCustomBaseUrl
            ? const Value(null)
            : (customBaseUrl != null
                  ? Value(customBaseUrl)
                  : const Value.absent()),
        supportsAudioTranscription: supportsAudioTranscription != null
            ? Value(supportsAudioTranscription)
            : const Value.absent(),
        lastSyncedAt: lastSyncedAt != null
            ? Value(lastSyncedAt)
            : const Value.absent(),
        cooldownUntil: clearHealthState
            ? const Value(null)
            : const Value.absent(),
        cooldownReason: clearHealthState
            ? const Value('none')
            : const Value.absent(),
        consecutiveFailures: clearHealthState
            ? const Value(0)
            : const Value.absent(),
        lastErrorCode: clearHealthState
            ? const Value(null)
            : const Value.absent(),
      ),
    );
  }

  Future<void> deleteAiProviderKey(String id) {
    return (delete(aiProviderKeys)..where((t) => t.id.equals(id))).go();
  }

  Future<void> reorderAiProviderKeys(List<String> orderedIds) {
    return transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (update(aiProviderKeys)..where((t) => t.id.equals(orderedIds[i])))
            .write(AiProviderKeysCompanion(priorityOrder: Value(i)));
      }
    });
  }

  Future<void> recordAiKeySuccess(String id) {
    return transaction(() async {
      final row = await getAiProviderKeyById(id);
      if (row == null) return;
      await (update(aiProviderKeys)..where((t) => t.id.equals(id))).write(
        AiProviderKeysCompanion(
          totalRequests: Value(row.totalRequests + 1),
          consecutiveFailures: const Value(0),
          cooldownUntil: const Value(null),
          cooldownReason: const Value('none'),
          lastErrorCode: const Value(null),
        ),
      );
    });
  }

  Future<void> recordAiKeyFailure({
    required String id,
    required String errorCode,
    String cooldownReason = 'rateLimit',
    DateTime? cooldownUntil,
    bool incrementRequests = false,
  }) {
    return transaction(() async {
      final row = await getAiProviderKeyById(id);
      if (row == null) return;
      await (update(aiProviderKeys)..where((t) => t.id.equals(id))).write(
        AiProviderKeysCompanion(
          consecutiveFailures: Value(row.consecutiveFailures + 1),
          totalRequests: incrementRequests
              ? Value(row.totalRequests + 1)
              : const Value.absent(),
          cooldownUntil: Value(cooldownUntil),
          cooldownReason: Value(cooldownReason),
          lastErrorCode: Value(errorCode),
        ),
      );
    });
  }

  Future<void> clearAiKeyHealth(String id) {
    return (update(aiProviderKeys)..where((t) => t.id.equals(id))).write(
      const AiProviderKeysCompanion(
        cooldownUntil: Value(null),
        cooldownReason: Value('none'),
        consecutiveFailures: Value(0),
        lastErrorCode: Value(null),
      ),
    );
  }

  Future<void> updatePreviewProfile({
    String? displayName,
    String? headline,
    String? avatarPath,
    bool clearAvatarPath = false,
  }) async {
    await getOrCreatePreferences();
    await (update(appPreferences)..where((t) => t.id.equals(1))).write(
      AppPreferencesCompanion(
        profileDisplayName: displayName != null
            ? Value(displayName)
            : const Value.absent(),
        profileHeadline: headline != null
            ? Value(headline)
            : const Value.absent(),
        profileAvatarPath: clearAvatarPath
            ? const Value(null)
            : (avatarPath != null ? Value(avatarPath) : const Value.absent()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Stream<List<DraftRow>> watchDrafts() {
    return (select(drafts)..orderBy([
          (t) => OrderingTerm.desc(t.isPinned),
          (t) => OrderingTerm.desc(t.updatedAt),
        ]))
        .watch();
  }

  Future<List<DraftRow>> getDrafts() {
    return (select(drafts)..orderBy([
          (t) => OrderingTerm.desc(t.isPinned),
          (t) => OrderingTerm.desc(t.updatedAt),
        ]))
        .get();
  }

  Stream<DraftRow?> watchDraftById(String id) {
    return (select(drafts)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<DraftRow?> getDraftById(String id) {
    return (select(drafts)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertDraft(DraftsCompanion entry) {
    return into(drafts).insert(entry);
  }

  Future<void> upsertDraft(DraftsCompanion entry) {
    return into(drafts).insertOnConflictUpdate(entry);
  }

  Future<void> updateDraftFields({
    required String id,
    String? title,
    String? body,
    String? status,
    String? creatorMode,
    String? tagsJson,
    DateTime? scheduledAt,
    bool clearScheduledAt = false,
    double? humanScore,
    bool clearHumanScore = false,
    int? wordCount,
    int? charCount,
    bool? isPinned,
    String? attachmentRatio,
    bool clearAttachmentRatio = false,
    String? mediaType,
    String? mediaPathsJson,
    String? pdfTitle,
    bool clearPdfTitle = false,
    DateTime? updatedAt,
  }) {
    return (update(drafts)..where((t) => t.id.equals(id))).write(
      DraftsCompanion(
        title: title != null ? Value(title) : const Value.absent(),
        body: body != null ? Value(body) : const Value.absent(),
        status: status != null ? Value(status) : const Value.absent(),
        creatorMode: creatorMode != null
            ? Value(creatorMode)
            : const Value.absent(),
        tagsJson: tagsJson != null ? Value(tagsJson) : const Value.absent(),
        scheduledAt: clearScheduledAt
            ? const Value(null)
            : (scheduledAt != null ? Value(scheduledAt) : const Value.absent()),
        humanScore: clearHumanScore
            ? const Value(null)
            : (humanScore != null ? Value(humanScore) : const Value.absent()),
        wordCount: wordCount != null ? Value(wordCount) : const Value.absent(),
        charCount: charCount != null ? Value(charCount) : const Value.absent(),
        isPinned: isPinned != null ? Value(isPinned) : const Value.absent(),
        attachmentRatio: clearAttachmentRatio
            ? const Value(null)
            : (attachmentRatio != null
                  ? Value(attachmentRatio)
                  : const Value.absent()),
        mediaType: mediaType != null ? Value(mediaType) : const Value.absent(),
        mediaPathsJson: mediaPathsJson != null
            ? Value(mediaPathsJson)
            : const Value.absent(),
        pdfTitle: clearPdfTitle
            ? const Value(null)
            : (pdfTitle != null ? Value(pdfTitle) : const Value.absent()),
        updatedAt: Value(updatedAt ?? DateTime.now()),
      ),
    );
  }

  Future<void> deleteDraft(String id) {
    return transaction(() async {
      await (delete(draftVersions)..where((t) => t.draftId.equals(id))).go();
      await (delete(drafts)..where((t) => t.id.equals(id))).go();
    });
  }

  Stream<List<DraftVersionRow>> watchDraftVersions(String draftId) {
    return (select(draftVersions)
          ..where((t) => t.draftId.equals(draftId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<List<DraftVersionRow>> getDraftVersions(String draftId) {
    return (select(draftVersions)
          ..where((t) => t.draftId.equals(draftId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Future<void> insertDraftVersion(
    DraftVersionsCompanion entry, {
    int maxPerDraft = 25,
  }) {
    return transaction(() async {
      await into(draftVersions).insert(entry);
      final draftId = entry.draftId.value;
      final existing = await getDraftVersions(draftId);
      if (existing.length > maxPerDraft) {
        final staleIds = existing
            .skip(maxPerDraft)
            .map((row) => row.id)
            .toList(growable: false);
        await (delete(draftVersions)..where((t) => t.id.isIn(staleIds))).go();
      }
    });
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

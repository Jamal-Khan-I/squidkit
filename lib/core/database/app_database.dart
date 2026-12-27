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

@DriftDatabase(tables: [AppPreferences, AiProviderKeys])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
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
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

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

@DriftDatabase(tables: [AppPreferences])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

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
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

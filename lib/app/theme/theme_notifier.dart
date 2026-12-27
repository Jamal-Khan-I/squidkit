import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import 'liquid_tokens.dart';

@immutable
class AppAppearance {
  const AppAppearance({
    this.themeMode = ThemeMode.system,
    this.accent = LiquidAccent.vermilion,
    this.hasCompletedWelcome = false,
    this.hasCompletedOnboarding = false,
  });

  final ThemeMode themeMode;
  final LiquidAccent accent;
  final bool hasCompletedWelcome;
  final bool hasCompletedOnboarding;

  AppAppearance copyWith({
    ThemeMode? themeMode,
    LiquidAccent? accent,
    bool? hasCompletedWelcome,
    bool? hasCompletedOnboarding,
  }) {
    return AppAppearance(
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      hasCompletedWelcome: hasCompletedWelcome ?? this.hasCompletedWelcome,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
    );
  }

  static ThemeMode themeModeFromString(String raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static String themeModeToString(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }
}

class ThemeNotifier extends AsyncNotifier<AppAppearance> {
  @override
  Future<AppAppearance> build() async {
    final db = ref.watch(appDatabaseProvider);
    final prefs = await db.getOrCreatePreferences();
    final completed = prefs.hasCompletedOnboarding || prefs.hasCompletedWelcome;
    return AppAppearance(
      themeMode: AppAppearance.themeModeFromString(prefs.themeMode),
      accent: LiquidAccent.fromStorageKey(prefs.accent),
      hasCompletedWelcome: completed,
      hasCompletedOnboarding: completed,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final previous = state.value ?? const AppAppearance();
    state = AsyncData(previous.copyWith(themeMode: mode));
    final db = ref.read(appDatabaseProvider);
    await db.updateThemeMode(AppAppearance.themeModeToString(mode));
    if (!ref.mounted) return;
  }

  Future<void> setAccent(LiquidAccent accent) async {
    final previous = state.value ?? const AppAppearance();
    state = AsyncData(previous.copyWith(accent: accent));
    final db = ref.read(appDatabaseProvider);
    await db.updateAccent(accent.storageKey);
    if (!ref.mounted) return;
  }

  Future<void> setWelcomeCompleted(bool completed) =>
      setOnboardingCompleted(completed);

  Future<void> setOnboardingCompleted(bool completed) async {
    final previous = state.value ?? const AppAppearance();
    state = AsyncData(
      previous.copyWith(
        hasCompletedWelcome: completed,
        hasCompletedOnboarding: completed,
      ),
    );
    final db = ref.read(appDatabaseProvider);
    await db.setOnboardingCompleted(completed);
    if (!ref.mounted) return;
  }
}

final themeNotifierProvider =
    AsyncNotifierProvider<ThemeNotifier, AppAppearance>(ThemeNotifier.new);

---
trigger: model_decision
description: Conventions for Riverpod 3 state management and unit/widget/database testing with Drift in-memory databases.
---

# Riverpod 3 & Testing Rules

1. **Riverpod 3 API standards**
   - Use `Notifier<T>` / `NotifierProvider` and `AsyncNotifier<T>` / `AsyncNotifierProvider`.
   - Use the unified `Ref` type (do not reference deprecated typed `*Ref` aliases such as `ThemeNotifierRef` or `FutureProviderRef`).
   - Do not use legacy `StateProvider`, `StateNotifierProvider`, or `ChangeNotifierProvider`.
   - Guard all post-`await` mutations and provider reads with `if (!ref.mounted) return;`.

2. **Disable auto-retry in tests**
   - Riverpod 3 retries failing providers automatically by default.
   - In widget tests, wrap the widget tree in:
     ```dart
     ProviderScope(
       retry: (_, _) => null,
       overrides: [...],
       child: ...,
     )
     ```
   - In unit tests, create containers with `ProviderContainer.test(...)` (and pass `retry: (_, _) => null` when asserting failure paths).

3. **Test Drift repositories with `NativeDatabase.memory()`**
   - Every repository/database test must construct an isolated in-memory Drift database via `AppDatabase(NativeDatabase.memory())`.
   - Always close the database in `addTearDown(db.close)` so tests never leak handles or share state.

4. **Zero demo data in tests vs. production**
   - Test fixtures live strictly inside `test/` files — never inside `lib/`.
   - Always include at least one test verifying empty-state rendering when the Drift database has zero rows.

5. **Mocking**
   - Use `mocktail` for external platform/network interfaces (e.g., `Dio`, `flutter_secure_storage`, `file_picker`).

---
name: drift-codegen
description: Procedure for adding or modifying Drift SQLite tables, incrementing schemaVersion with safe migrations, running build_runner, and writing in-memory DB tests.
---

# Drift Codegen Skill

Follow these steps whenever modifying `lib/core/database/` or any Drift table/DAO:

1. **Define or edit tables**
   - Keep table classes strongly typed with explicit defaults, nullability, and primary keys.
   - Store secrets/API keys in `flutter_secure_storage`, **never** in Drift tables.

2. **Bump `schemaVersion` & add migration logic**
   - Increment `schemaVersion` whenever schema shape changes after initial release.
   - Update `MigrationStrategy.onUpgrade` with explicit step migrations (`m.createTable`, `m.addColumn`, etc.) — never drop user data silently.

3. **Run code generation**
   ```powershell
   dart run build_runner build --delete-conflicting-outputs
   ```
   - Confirm generated `.g.dart` files compile with zero errors or warnings.

4. **Write / update in-memory tests**
   - Construct `AppDatabase(NativeDatabase.memory())` inside `test/`.
   - Register `addTearDown(db.close)`.
   - Verify default/empty reads, writes, updates, and stream emissions.

5. **Run verification**
   - Execute `dart analyze` and `flutter test` before completing the task.

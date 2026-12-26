---
trigger: model_decision
description: Performance guardrails for Flutter UI rendering, blur/BackdropFilter placement, background isolates, and async Riverpod state handling.
---

# Flutter Performance Rules

1. **No `BackdropFilter` in scrollables**
   - Strictly ban `BackdropFilter` (or frosted widgets wrapping `BackdropFilter`) inside `ListView`, `GridView`, `PageView`, or `CustomScrollView` item builders/children.
   - Reserve `BackdropFilter` exclusively for **fixed floating chrome** (such as `LiquidGlassDock` and fixed top pills/headers).
   - Inside scrollables, use borderless tonal surface fills (`TonalCard`) instead of real-time blurs.

2. **Offload heavy compute to `Isolate.run()`**
   - All PDF generation/parsing, Excel/CSV import/export, image decoding/resizing/filtering, and OCR operations **must** execute inside `Isolate.run()` so the UI thread stays locked at 60/120 fps.
   - Pass only sendable primitives/bytes/DTOs across isolate boundaries (never `BuildContext` or Riverpod `Ref`).

3. **Guard every async gap with `ref.mounted`**
   - In every `Notifier`, `AsyncNotifier`, or callback that awaits an async call, check `if (!ref.mounted) return;` before reading `ref`, writing `state`, or notifying listeners.
   - In `State` subclasses, check `if (!mounted) return;` before using `context` or calling `setState`.

4. **Prefer `AsyncValue.when` over `FutureBuilder`**
   - Use Riverpod providers (`AsyncNotifierProvider` / `StreamProvider` / `FutureProvider`) and render with `.when(data:, loading:, error:)` instead of `FutureBuilder` for database or repository state.
   - Avoid kicking off DB queries inside `build()`.

5. **Keep rebuild scopes tight**
   - Prefer `const` constructors everywhere possible.
   - Use `ref.watch(provider.select(...))` when a widget only depends on one field of a larger state object.
   - Always apply `FontFeature.tabularFigures()` to animated or updating counters so text width never jitters.

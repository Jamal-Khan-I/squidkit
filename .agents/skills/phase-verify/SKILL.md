---
name: phase-verify
description: Self-healing verification loop for Squidkit — formats code, runs dart analyze and flutter test, and enforces zero emojis in lib/ and zero BackdropFilter inside scrollable item builders.
---

# Phase Verify Skill

Run this loop after every feature or phase change, fixing every issue found and re-running until 100% green:

1. **Format**
   ```powershell
   dart format .
   ```

2. **Static analysis**
   ```powershell
   dart analyze
   ```
   - Must finish with **0 errors, 0 warnings, 0 infos** (or fix all reported issues).

3. **Test suite**
   ```powershell
   flutter test
   ```
   - All unit, Drift in-memory DB, and widget tests must pass.

4. **Zero-emoji audit in `lib/`**
   - Scan every `.dart` file in `lib/` for emoji/pictograph Unicode ranges (`[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]` using PowerShell/Python regex).
   - Remove any match and replace with `lucide_icons_flutter`.

5. **BackdropFilter placement audit in `lib/`**
   - Inspect all occurrences of `BackdropFilter` in `lib/`.
   - Confirm every `BackdropFilter` sits solely in fixed floating chrome (`lib/core/widgets/liquid_glass_dock.dart`, `lib/core/widgets/frosted_pill.dart`, or fixed overlays) and **never** inside `ListView`, `GridView`, `PageView`, or `CustomScrollView` builders/children.

6. **Report**
   - Summarize pass/fail status for format, analyze, tests, zero-emoji check, and `BackdropFilter` audit.

# Squidkit — Project Invariants (`AGENTS.md`)

These invariants are always active for every task, feature, refactor, and review in this repository.

## 1. Visual Identity: "Liquid Expressive"

Squidkit uses **borderless tonal surfaces**, **zero `1px` wireframe card cages**, and **frosted Liquid Glass floating chrome** with full 1:1 Light/Dark parity.

### Color Palettes

| Role | Dark Mode ("Deep Ink") | Light Mode ("Archival Paper") |
| :--- | :--- | :--- |
| Canvas | `#0C0D10` | `#F7F5F0` |
| Elevated surface | `#15171C` | `#FFFFFF` |
| Secondary surface | `#1C1F26` | `#EFECE6` |
| Primary text | `#F4F4F0` | `#111116` |
| Secondary text | `#8E929E` | `#636672` |

### Runtime Accents

- **Signal Vermilion** (default): `#FF4D2E`
- **Bioluminescent Cobalt**: `#2E5BFF`
- **Pure Monochrome**: `#F4F4F0` (dark) / `#111116` (light)

### Typography

- Load fonts via `google_fonts`.
- **`Plus Jakarta Sans`**: primary UI font across the app.
  - Display tracking: `-0.03em` (expressed in logical pixels relative to font size, e.g. `fontSize * -0.03`).
  - Apply `const [FontFeature.tabularFigures()]` on **every** counter, timer, percentage, and metric.
- **`Instrument Serif`**: reserved **exclusively** for Welcome and Wrapped display headers.
- Headings use **sentence case**.

## 2. Strict Zero-Emoji Rule

- **Never** use emojis anywhere in UI chrome, tabs, buttons, badges, tooltips, snackbars, or empty states.
- Use **`lucide_icons_flutter`** (`1.5px` stroke via `LucideIcons.*` and `IconTheme` / stroke conventions) exclusively.

## 3. Strict Zero Demo Data Rule

- **Never** hardcode sample drafts, fake metrics, fake streaks, fake charts, or dummy contacts inside widgets or default viewmodel states.
- Every screen must read from live **Riverpod** providers backed by **Drift SQLite** and render an intentional Day-1 empty state (`EmptyStateView`) when no records exist.

## 4. Strict Zero-API LinkedIn Rule

- **Never** scrape LinkedIn, inject/steal browser cookies, automate hidden webviews against LinkedIn, or call unofficial/private LinkedIn APIs.
- All LinkedIn workflows remain local-first drafting, planning, user-imported exports, and explicit OS share/copy actions.

## 5. Architecture & State Management

- **Feature-first MVVM** under `lib/features/<feature>/{data,domain,viewmodel,view}`.
- Shared shell and theme live under `lib/app/`:
  - `lib/app/app.dart`
  - `lib/app/router.dart`
  - `lib/app/theme/liquid_tokens.dart`
  - `lib/app/theme/app_theme.dart`
  - `lib/app/theme/theme_notifier.dart`
- Shared infrastructure and reusable Liquid primitives live under `lib/core/`:
  - `lib/core/database/app_database.dart`
  - `lib/core/widgets/` (`liquid_glass_dock.dart`, `ambient_aura_background.dart`, `frosted_pill.dart`, `tonal_card.dart`, `empty_state_view.dart`)
  - `lib/core/utils/haptics.dart`
- **Riverpod 3**: use `Notifier` / `AsyncNotifier` and unified `Ref` (no legacy `StateProvider` / `StateNotifierProvider` / `ChangeNotifierProvider`). Always guard post-await state updates with `if (!ref.mounted) return;`.
- **Navigation**: `go_router` with `StatefulShellRoute.indexedStack` for the 4 primary tabs (`Studio`, `Visuals`, `Plan`, `Pulse`) plus the detached accent `+` action orb.
- **Persistence**: **Drift SQLite** for structured local data and **`flutter_secure_storage`** for secrets/API keys. Never store secrets in plain SQLite tables or SharedPreferences.

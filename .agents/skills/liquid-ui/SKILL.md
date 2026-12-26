---
name: liquid-ui
description: Acceptance checklist for building or editing Squidkit screens and widgets using Liquid Expressive tokens, borderless tonal surfaces, and frosted glass chrome.
---

# Liquid UI Skill Checklist

Before finishing any screen or widget under `lib/`, verify every item below:

- [ ] **Tokens only**: Read colors, radii, spacing, and typography via `context.liquid` (`LiquidTokens` `ThemeExtension`) — never hardcode hex values inside feature views.
- [ ] **Ambient backdrop**: Wrap top-level screens in `AmbientAuraBackground` (subtle non-scrolling tonal aura that respects Light/Dark mode and active runtime accent).
- [ ] **Borderless tonal surfaces**: Use `TonalCard` for grouped content — zero `1px` wireframe card cages (`Border.all` card outlines are forbidden).
- [ ] **Floating glass only**: Use `FrostedPill` / `LiquidGlassDock` strictly for fixed floating chrome outside scrollables. Verify zero `BackdropFilter` inside `ListView`, `GridView`, `PageView`, or `CustomScrollView` items.
- [ ] **Sentence-case headings**: All titles, section headers, buttons, and tab labels use sentence case.
- [ ] **Typography discipline**:
  - `Plus Jakarta Sans` everywhere with `-0.03em` tracking on display headings.
  - `FontFeature.tabularFigures()` on every counter, timer, percentage, or metric.
  - `Instrument Serif` used **only** for Welcome and Wrapped display headers.
- [ ] **Zero emojis**: Replace any symbol/indicator with `lucide_icons_flutter` (`1.5px` stroke).
- [ ] **Zero demo data**: Bind every value to live Riverpod + Drift providers. When empty, render `EmptyStateView` with a clear primary action.
- [ ] **1:1 Light/Dark parity**: Verify appearance and WCAG readability in both **Deep Ink** (dark) and **Archival Paper** (light) modes across all three accents (**Signal Vermilion**, **Bioluminescent Cobalt**, **Pure Monochrome**).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../app/theme/theme_notifier.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/tonal_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final appearanceAsync = ref.watch(themeNotifierProvider);

    return AmbientAuraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd,
                  tokens.spaceSm,
                  tokens.spaceMd,
                  tokens.spaceSm,
                ),
                child: Row(
                  children: [
                    FrostedPill(
                      padding: const EdgeInsets.all(10),
                      onTap: () => context.pop(),
                      child: Icon(
                        LucideIcons.arrowLeft,
                        size: 18,
                        color: tokens.textPrimary,
                      ),
                    ),
                    SizedBox(width: tokens.spaceMd),
                    Expanded(
                      child: Text(
                        'Settings',
                        style: tokens.displayHeading(fontSize: 28),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: appearanceAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(color: tokens.accent),
                  ),
                  error: (err, _) => Padding(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    child: TonalCard(
                      child: Text(
                        'Could not load saved preferences.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  data: (appearance) => ListView(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    children: [
                      Text(
                        'Appearance',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      TonalCard(
                        padding: EdgeInsets.all(tokens.spaceSm),
                        child: Row(
                          children: [
                            _ModeChip(
                              label: 'System',
                              icon: LucideIcons.monitor,
                              selected:
                                  appearance.themeMode == ThemeMode.system,
                              onTap: () => ref
                                  .read(themeNotifierProvider.notifier)
                                  .setThemeMode(ThemeMode.system),
                            ),
                            _ModeChip(
                              label: 'Light',
                              icon: LucideIcons.sun,
                              selected: appearance.themeMode == ThemeMode.light,
                              onTap: () => ref
                                  .read(themeNotifierProvider.notifier)
                                  .setThemeMode(ThemeMode.light),
                            ),
                            _ModeChip(
                              label: 'Dark',
                              icon: LucideIcons.moon,
                              selected: appearance.themeMode == ThemeMode.dark,
                              onTap: () => ref
                                  .read(themeNotifierProvider.notifier)
                                  .setThemeMode(ThemeMode.dark),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Text(
                        'Accent',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      TonalCard(
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spaceSm,
                          vertical: tokens.spaceXs,
                        ),
                        child: Column(
                          children: [
                            for (final accent in LiquidAccent.values)
                              _AccentTile(
                                accent: accent,
                                selected: appearance.accent == accent,
                                onTap: () => ref
                                    .read(themeNotifierProvider.notifier)
                                    .setAccent(accent),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? tokens.secondary : Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusSmall + 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? tokens.accent : tokens.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? tokens.textPrimary : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccentTile extends StatelessWidget {
  const _AccentTile({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final LiquidAccent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final swatch = accent.resolveFor(tokens.brightness);

    return InkWell(
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spaceSm + 4,
          vertical: tokens.spaceSm + 6,
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
            ),
            SizedBox(width: tokens.spaceMd - 2),
            Expanded(
              child: Text(
                accent.label,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            if (selected)
              Icon(LucideIcons.check, size: 18, color: tokens.accent),
          ],
        ),
      ),
    );
  }
}

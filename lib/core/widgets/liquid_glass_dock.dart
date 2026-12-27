import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/liquid_tokens.dart';
import '../utils/haptics.dart';
import 'frosted_pill.dart';

class LiquidDockDestination {
  const LiquidDockDestination({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// Symmetrical floating frosted Liquid Glass pill dock with a straight top edge
/// (no notch or gap) and a centered, slightly elevated circular `+` action orb.
///
/// Positioned strictly as fixed floating chrome outside scrollables.
class LiquidGlassDock extends StatelessWidget {
  const LiquidGlassDock({
    required this.currentIndex,
    required this.onSelected,
    required this.onCreateTap,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onCreateTap;

  static const double dockHeight = 62;
  static const double dockRadius = 31;
  static const double createOrbSize = 52;
  static const double createOrbElevationOffset = -12;
  static const double centerGapWidth = 64;

  static const List<LiquidDockDestination> destinations = [
    LiquidDockDestination(label: 'Studio', icon: LucideIcons.penTool),
    LiquidDockDestination(label: 'Visuals', icon: LucideIcons.layers),
    LiquidDockDestination(label: 'Plan', icon: LucideIcons.calendar),
    LiquidDockDestination(label: 'Pulse', icon: LucideIcons.activity),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final isDark = tokens.brightness == Brightness.dark;
    final hairlineBorder = isDark
        ? const Color(0x1FFFFFFF)
        : const Color(0x14000000);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spaceMd,
        14, // reserve headroom so hit-testing reaches the elevated orb cleanly
        tokens.spaceMd,
        bottomPadding > 0 ? bottomPadding : 14,
      ),
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            // Straight-edged floating pill dock (zero concave notch or dip)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(dockRadius),
                border: Border.all(color: hairlineBorder, width: 1),
              ),
              child: FrostedPill(
                borderRadius: dockRadius,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                child: SizedBox(
                  height: dockHeight,
                  child: Row(
                    children: [
                      Expanded(
                        child: _DockItem(
                          destination: destinations[0],
                          selected: currentIndex == 0,
                          onTap: () {
                            AppHaptics.selection();
                            onSelected(0);
                          },
                        ),
                      ),
                      Expanded(
                        child: _DockItem(
                          destination: destinations[1],
                          selected: currentIndex == 1,
                          onTap: () {
                            AppHaptics.selection();
                            onSelected(1);
                          },
                        ),
                      ),
                      const SizedBox(width: centerGapWidth),
                      Expanded(
                        child: _DockItem(
                          destination: destinations[2],
                          selected: currentIndex == 2,
                          onTap: () {
                            AppHaptics.selection();
                            onSelected(2);
                          },
                        ),
                      ),
                      Expanded(
                        child: _DockItem(
                          destination: destinations[3],
                          selected: currentIndex == 3,
                          onTap: () {
                            AppHaptics.selection();
                            onSelected(3);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Centered elevated solid accent "+" orb
            Positioned(
              top: createOrbElevationOffset,
              child: _AccentCreateOrb(onTap: onCreateTap),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final LiquidDockDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final fgColor = selected ? tokens.accentActiveFg : tokens.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? tokens.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(tokens.radiusPill),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(destination.icon, size: 19, color: fgColor),
                const SizedBox(height: 2),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fgColor,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentCreateOrb extends StatelessWidget {
  const _AccentCreateOrb({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;
    final orbColor = tokens.accentVariant == LiquidAccent.vermilion
        ? const Color(0xFFFF4B3A)
        : tokens.accent;

    return Semantics(
      button: true,
      label: 'Create',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.16),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: orbColor,
          shape: const CircleBorder(),
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              AppHaptics.medium();
              onTap();
            },
            child: SizedBox(
              width: LiquidGlassDock.createOrbSize,
              height: LiquidGlassDock.createOrbSize,
              child: Icon(LucideIcons.plus, size: 24, color: tokens.onAccent),
            ),
          ),
        ),
      ),
    );
  }
}

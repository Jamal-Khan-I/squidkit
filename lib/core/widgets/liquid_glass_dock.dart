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

/// Floating frosted Liquid Glass dock with 4 primary destinations
/// (`Studio`, `Visuals`, `Plan`, `Pulse`) and a detached circular accent `+` orb.
///
/// Positioned as fixed floating chrome outside scrollables.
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

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spaceMd,
        0,
        tokens.spaceMd,
        bottomPadding > 0 ? bottomPadding : tokens.spaceMd,
      ),
      child: Row(
        children: [
          Expanded(
            child: FrostedPill(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: _DockItem(
                        destination: destinations[i],
                        selected: i == currentIndex,
                        onTap: () {
                          AppHaptics.selection();
                          onSelected(i);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: tokens.spaceSm + 4),
          _AccentCreateOrb(onTap: onCreateTap),
        ],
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
    final activeBg = tokens.accentSoft;
    final fgColor = selected ? tokens.accentActiveFg : tokens.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusPill),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(destination.icon, size: 20, color: fgColor),
              const SizedBox(height: 3),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fgColor,
                ),
              ),
            ],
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

    return Semantics(
      button: true,
      label: 'Create',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: isDark
              ? const [
                  BoxShadow(
                    color: Color(0x4D000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: tokens.accent.withValues(alpha: 0.34),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Material(
          color: tokens.accent,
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
              width: 58,
              height: 58,
              child: Icon(LucideIcons.plus, size: 24, color: tokens.onAccent),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../app/theme/liquid_tokens.dart';
import '../utils/haptics.dart';

enum TonalSurfaceLevel { elevated, secondary }

/// Borderless tonal container — zero 1px wireframe card cages.
/// Safe to use freely inside ListView, GridView, PageView, and CustomScrollView.
class TonalCard extends StatelessWidget {
  const TonalCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.borderRadius,
    this.level = TonalSurfaceLevel.elevated,
    this.onTap,
    this.enableHaptics = true,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double? borderRadius;
  final TonalSurfaceLevel level;
  final VoidCallback? onTap;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final radius = BorderRadius.circular(borderRadius ?? tokens.radiusMedium);
    final fillColor = level == TonalSurfaceLevel.elevated
        ? tokens.elevated
        : tokens.secondary;
    final hasBorder = tokens.cardBorder.a > 0;
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: hasBorder
          ? BorderSide(color: tokens.cardBorder, width: 1)
          : BorderSide.none,
    );

    Widget content = Material(
      color: fillColor,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              customBorder: shape,
              onTap: () {
                if (enableHaptics) {
                  AppHaptics.selection();
                }
                onTap?.call();
              },
              child: Padding(padding: padding, child: child),
            ),
    );

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }

    return content;
  }
}

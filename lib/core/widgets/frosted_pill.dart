import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/liquid_tokens.dart';
import '../utils/haptics.dart';

/// Frosted Liquid Glass pill strictly for FIXED floating chrome.
/// Never place this widget inside ListView, GridView, PageView, or
/// CustomScrollView item builders or scrollable children.
class FrostedPill extends StatelessWidget {
  const FrostedPill({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    this.onTap,
    this.borderRadius,
    this.tintOverride,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double? borderRadius;
  final Color? tintOverride;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius ?? tokens.radiusPill);
    final tint = tintOverride != null
        ? tintOverride!.withValues(alpha: tokens.glassOpacity)
        : tokens.dockGlassBg;
    final hasBorder = tokens.chromeBorder.a > 0;

    final inner = Padding(padding: padding, child: child);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: isDark
            ? const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: tokens.glassBlur,
            sigmaY: tokens.glassBlur,
          ),
          child: Container(
            decoration: BoxDecoration(color: tint, borderRadius: radius),
            foregroundDecoration: hasBorder
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: tokens.chromeBorder, width: 1),
                  )
                : null,
            child: onTap == null
                ? inner
                : Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: radius,
                      onTap: () {
                        AppHaptics.selection();
                        onTap?.call();
                      },
                      child: inner,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

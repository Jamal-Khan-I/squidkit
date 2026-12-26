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
    final radius = BorderRadius.circular(borderRadius ?? tokens.radiusPill);
    final tint = (tintOverride ?? tokens.glassTint).withValues(
      alpha: tokens.glassOpacity,
    );

    final inner = Padding(padding: padding, child: child);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: tokens.glassBlur,
          sigmaY: tokens.glassBlur,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tint,
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: tokens.brightness == Brightness.dark ? 0.28 : 0.08,
                ),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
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
    );
  }
}

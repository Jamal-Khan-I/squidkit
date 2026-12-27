import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/liquid_tokens.dart';

/// Displays a subtle Liquid Glass modal bottom sheet whose `BackdropFilter`
/// wraps ONLY the fixed outer sheet shell (never scrolling list items).
Future<T?> showLiquidGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxHeightFactor = 0.88,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    elevation: 0,
    builder: (sheetContext) => _LiquidGlassSheetShell(
      maxHeightFactor: maxHeightFactor,
      child: builder(sheetContext),
    ),
  );
}

class _LiquidGlassSheetShell extends StatelessWidget {
  const _LiquidGlassSheetShell({
    required this.maxHeightFactor,
    required this.child,
  });

  final double maxHeightFactor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final radius = BorderRadius.vertical(
      top: Radius.circular(tokens.radiusLarge),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.elevated.withValues(alpha: isDark ? 0.92 : 0.94),
                borderRadius: radius,
                border: isDark
                    ? Border(
                        top: BorderSide(color: tokens.chromeBorder, width: 1),
                      )
                    : null,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: tokens.textSecondary.withValues(alpha: 0.32),
                        borderRadius: BorderRadius.circular(tokens.radiusPill),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Flexible(child: child),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

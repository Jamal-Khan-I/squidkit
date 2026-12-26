import 'package:material_ui/material_ui.dart';

import '../../app/theme/liquid_tokens.dart';

/// Non-scrolling tonal ambient backdrop providing gentle Liquid Expressive depth.
/// Respects both Deep Ink (dark) and Archival Paper (light) palettes plus the
/// active runtime accent without any heavy blur passes.
class AmbientAuraBackground extends StatelessWidget {
  const AmbientAuraBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return ColoredBox(
      color: tokens.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.78, -0.82),
                  radius: 1.05,
                  colors: [
                    tokens.auraPrimary,
                    tokens.canvas.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.85, 0.72),
                  radius: 0.95,
                  colors: [
                    tokens.auraSecondary,
                    tokens.canvas.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

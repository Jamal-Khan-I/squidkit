import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Minimal monochrome geometric "G" glyph rendered via [CustomPainter].
class GoogleGlyphIcon extends StatelessWidget {
  const GoogleGlyphIcon({required this.color, this.size = 16, super.key});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GoogleGlyphPainter(color: color)),
      ),
    );
  }
}

class _GoogleGlyphPainter extends CustomPainter {
  const _GoogleGlyphPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = math.min(size.width, size.height);
    if (dim <= 0) return;

    final strokeWidth = (dim * 0.125).clamp(1.2, 3.0);
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (dim - strokeWidth) / 2 - dim * 0.04;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Single continuous path avoids double-blended seams with translucent ink.
    final path = Path()
      ..arcTo(rect, -0.22 * math.pi, -1.78 * math.pi, true)
      ..lineTo(center.dx + radius * 0.02, center.dy);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GoogleGlyphPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

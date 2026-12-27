import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Interactive crystal lens powered by `shaders/liquid_glass.frag` via
/// [ui.ImageFilter.shader] on Impeller (using [ImageFiltered] so `uSize` and
/// `uCenter`/`uRadius` match physical texture pixels directly with ZERO Y-flip
/// and ZERO upside-down refraction).
///
/// Falls back cleanly on Skia / older GPUs / widget test runners to a gentle
/// magnified scale transform + whisper-thin pearlescent rim and specular sheen.
///
/// Strictly for FIXED non-scrolling hero elements (never inside scrollables).
class RefractiveGlassLens extends StatefulWidget {
  const RefractiveGlassLens({
    required this.child,
    this.lensRadius,
    this.lensCenter,
    this.strength = 1.0,
    this.chroma = 1.0,
    this.highlight = 0.9,
    this.isDark = false,
    this.active = true,
    this.isCircular = true,
    this.clipper,
    this.drawRimOverlay = true,
    super.key,
  });

  final Widget child;

  /// Logical radius of the optical lens inside this widget's bounds.
  /// Defaults to half of `min(width, height)`.
  final double? lensRadius;

  /// Logical center of the lens inside this widget's bounds.
  /// Defaults to exact center `(width / 2, height / 2)`.
  final Offset? lensCenter;

  final double strength;
  final double chroma;
  final double highlight;
  final bool isDark;
  final bool active;
  final bool isCircular;
  final CustomClipper<Path>? clipper;
  final bool drawRimOverlay;

  @override
  State<RefractiveGlassLens> createState() => _RefractiveGlassLensState();
}

class _RefractiveGlassLensState extends State<RefractiveGlassLens> {
  static Future<ui.FragmentProgram>? _cachedProgramFuture;

  ui.FragmentShader? _shader;
  bool _disposed = false;
  bool _loadAttempted = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _loadShaderIfSupported();
    }
  }

  @override
  void didUpdateWidget(covariant RefractiveGlassLens oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && oldWidget.active) {
      _releaseShader();
    } else if (widget.active && !oldWidget.active && _shader == null) {
      _loadAttempted = false;
      _loadShaderIfSupported();
    }
  }

  Future<void> _loadShaderIfSupported() async {
    if (_loadAttempted || _disposed || !widget.active) return;
    _loadAttempted = true;

    if (!ui.ImageFilter.isShaderFilterSupported) {
      return;
    }

    try {
      final programFuture = _cachedProgramFuture ??=
          ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
      final program = await programFuture;
      if (_disposed || !mounted || !widget.active) return;
      final shader = program.fragmentShader();
      setState(() {
        _shader?.dispose();
        _shader = shader;
      });
    } on Object {
      _cachedProgramFuture = null;
    }
  }

  void _releaseShader() {
    final shader = _shader;
    _shader = null;
    shader?.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
    _releaseShader();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final useShader =
        widget.active &&
        ui.ImageFilter.isShaderFilterSupported &&
        _shader != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 120.0;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 120.0;
        final logicalCenter =
            widget.lensCenter ?? Offset(width / 2, height / 2);
        final logicalRadius =
            widget.lensRadius ?? (math.min(width, height) / 2);

        Widget filtered;
        if (useShader) {
          final shader = _shader!;
          // Indices 0, 1 are vec2 uSize (auto-populated by ImageFilter.shader).
          shader.setFloat(0, math.max(1.0, width * dpr));
          shader.setFloat(1, math.max(1.0, height * dpr));
          shader.setFloat(2, logicalCenter.dx * dpr);
          shader.setFloat(3, logicalCenter.dy * dpr);
          shader.setFloat(4, math.max(1.0, logicalRadius * dpr));
          shader.setFloat(5, widget.strength.clamp(0.0, 1.5));
          shader.setFloat(6, widget.chroma.clamp(0.0, 1.5));
          shader.setFloat(7, widget.isDark ? 1.0 : 0.0);
          shader.setFloat(8, widget.highlight.clamp(0.0, 1.5));

          filtered = ImageFiltered(
            imageFilter: ui.ImageFilter.shader(
              shader,
              filterQuality: ui.FilterQuality.low,
            ),
            child: widget.child,
          );
        } else {
          // Graceful non-Impeller magnification fallback.
          final scale = 1.0 + 0.12 * widget.strength.clamp(0.0, 1.0);
          filtered = Transform.scale(scale: scale, child: widget.child);
        }

        if (widget.drawRimOverlay) {
          filtered = Stack(
            fit: StackFit.expand,
            children: [
              filtered,
              IgnorePointer(
                child: CustomPaint(
                  painter: _CrystalRimPainter(
                    isDark: widget.isDark,
                    highlight: widget.highlight,
                    chroma: widget.chroma,
                    isCircular: widget.isCircular,
                    hasShader: useShader,
                  ),
                ),
              ),
            ],
          );
        }

        if (widget.clipper != null) {
          return ClipPath(clipper: widget.clipper, child: filtered);
        }
        if (widget.isCircular) {
          return ClipOval(child: filtered);
        }
        return filtered;
      },
    );
  }
}

class _CrystalRimPainter extends CustomPainter {
  const _CrystalRimPainter({
    required this.isDark,
    required this.highlight,
    required this.chroma,
    required this.isCircular,
    required this.hasShader,
  });

  final bool isDark;
  final double highlight;
  final double chroma;
  final bool isCircular;
  final bool hasShader;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !isCircular) return;
    final rect = Offset.zero & size;
    final inner = rect.deflate(0.8);

    // Whisper-thin pearlescent edge ring (stronger on Skia fallback where shader is off).
    final rimAlpha = hasShader
        ? (isDark ? 0.22 : 0.36) * highlight
        : (isDark ? 0.30 : 0.56) * highlight;

    if (!hasShader && chroma > 0.1) {
      final prismPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..shader = const SweepGradient(
          colors: [
            Color(0x44FF5C8A),
            Color(0x44F5B841),
            Color(0x4422C55E),
            Color(0x442E5BFF),
            Color(0x447C5CFF),
            Color(0x44FF5C8A),
          ],
        ).createShader(rect);
      canvas.drawOval(rect.deflate(1.6), prismPaint);
    }

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hasShader ? 0.85 : 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: rimAlpha),
          Colors.white.withValues(alpha: rimAlpha * 0.18),
          Colors.white.withValues(alpha: rimAlpha * 0.42),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(inner);
    canvas.drawOval(inner, rimPaint);

    // Curved delicate top-left specular crescent (no harsh cone artifact).
    final specPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hasShader ? 1.1 : 1.5
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: (isDark ? 0.36 : 0.72) * highlight),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawArc(
      rect.deflate(size.width * 0.045),
      -math.pi * 0.90,
      math.pi * 0.48,
      false,
      specPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CrystalRimPainter oldDelegate) {
    return isDark != oldDelegate.isDark ||
        highlight != oldDelegate.highlight ||
        chroma != oldDelegate.chroma ||
        isCircular != oldDelegate.isCircular ||
        hasShader != oldDelegate.hasShader;
  }
}

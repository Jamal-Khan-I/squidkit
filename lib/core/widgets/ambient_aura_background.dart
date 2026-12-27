import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/liquid_tokens.dart';

/// Banding-free atmospheric backdrop powered by `shaders/dithered_aura.frag`
/// using Interleaved Gradient Noise triangular dithering (+/- 0.75 / 255.0).
///
/// Falls back cleanly to a smooth multi-stop [LinearGradient] on Skia / test
/// runners when fragment shaders are unavailable.
class DitheredGradientSurface extends StatefulWidget {
  const DitheredGradientSurface.vertical({
    required this.stop0,
    required this.stop1,
    required this.stop2,
    required this.stop3,
    required this.stop4,
    this.active = true,
    this.child,
    super.key,
  }) : _isRadialMode = false,
       centerA = Offset.zero,
       centerB = Offset.zero,
       radiusA = 1.0,
       radiusB = 1.0;

  const DitheredGradientSurface.dualRadial({
    required Color baseColor,
    required Color primaryAura,
    required Color secondaryAura,
    this.centerA = const Offset(0.14, 0.10),
    this.centerB = const Offset(0.88, 0.84),
    this.radiusA = 1.05,
    this.radiusB = 0.96,
    this.active = true,
    this.child,
    super.key,
  }) : _isRadialMode = true,
       stop0 = primaryAura,
       stop1 = baseColor,
       stop2 = secondaryAura,
       stop3 = baseColor,
       stop4 = baseColor;

  final bool _isRadialMode;
  final Color stop0;
  final Color stop1;
  final Color stop2;
  final Color stop3;
  final Color stop4;
  final Offset centerA;
  final Offset centerB;
  final double radiusA;
  final double radiusB;
  final bool active;
  final Widget? child;

  @override
  State<DitheredGradientSurface> createState() =>
      _DitheredGradientSurfaceState();
}

class _DitheredGradientSurfaceState extends State<DitheredGradientSurface> {
  static Future<ui.FragmentProgram>? _cachedProgramFuture;

  ui.FragmentShader? _shader;
  bool _disposed = false;
  bool _loadAttempted = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _loadShader();
    }
  }

  @override
  void didUpdateWidget(covariant DitheredGradientSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && oldWidget.active) {
      _releaseShader();
    } else if (widget.active && !oldWidget.active && _shader == null) {
      _loadAttempted = false;
      _loadShader();
    }
  }

  Future<void> _loadShader() async {
    if (_loadAttempted || _disposed || !widget.active) return;
    _loadAttempted = true;

    try {
      final programFuture = _cachedProgramFuture ??=
          ui.FragmentProgram.fromAsset('shaders/dithered_aura.frag');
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
    final shader = widget.active ? _shader : null;

    return CustomPaint(
      painter: _DitheredAuraPainter(
        shader: shader,
        isRadialMode: widget._isRadialMode,
        stop0: widget.stop0,
        stop1: widget.stop1,
        stop2: widget.stop2,
        stop3: widget.stop3,
        stop4: widget.stop4,
        centerA: widget.centerA,
        centerB: widget.centerB,
        radiusA: widget.radiusA,
        radiusB: widget.radiusB,
      ),
      child: widget.child,
    );
  }
}

class _DitheredAuraPainter extends CustomPainter {
  const _DitheredAuraPainter({
    required this.shader,
    required this.isRadialMode,
    required this.stop0,
    required this.stop1,
    required this.stop2,
    required this.stop3,
    required this.stop4,
    required this.centerA,
    required this.centerB,
    required this.radiusA,
    required this.radiusB,
  });

  final ui.FragmentShader? shader;
  final bool isRadialMode;
  final Color stop0;
  final Color stop1;
  final Color stop2;
  final Color stop3;
  final Color stop4;
  final Offset centerA;
  final Offset centerB;
  final double radiusA;
  final double radiusB;

  void _setVec4(ui.FragmentShader s, int start, Color c) {
    s.setFloat(start, c.r);
    s.setFloat(start + 1, c.g);
    s.setFloat(start + 2, c.b);
    s.setFloat(start + 3, c.a);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final activeShader = shader;

    if (activeShader != null) {
      activeShader.setFloat(0, size.width);
      activeShader.setFloat(1, size.height);
      activeShader.setFloat(2, isRadialMode ? 1.0 : 0.0);
      _setVec4(activeShader, 3, stop0);
      _setVec4(activeShader, 7, stop1);
      _setVec4(activeShader, 11, stop2);
      _setVec4(activeShader, 15, stop3);
      _setVec4(activeShader, 19, stop4);
      activeShader.setFloat(23, centerA.dx);
      activeShader.setFloat(24, centerA.dy);
      activeShader.setFloat(25, centerB.dx);
      activeShader.setFloat(26, centerB.dy);
      activeShader.setFloat(27, radiusA);
      activeShader.setFloat(28, radiusB);
      canvas.drawRect(rect, Paint()..shader = activeShader);
      return;
    }

    // Fallback when FragmentShader has not loaded yet or in unsupported environments.
    if (!isRadialMode) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [stop0, stop1, stop2, stop3, stop4],
            stops: const [0.0, 0.28, 0.55, 0.80, 1.0],
          ).createShader(rect),
      );
    } else {
      canvas.drawRect(rect, Paint()..color = stop1);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(centerA.dx * 2 - 1, centerA.dy * 2 - 1),
            radius: radiusA,
            colors: [stop0, stop1.withValues(alpha: 0.0)],
          ).createShader(rect),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: Alignment(centerB.dx * 2 - 1, centerB.dy * 2 - 1),
            radius: radiusB,
            colors: [stop2, stop1.withValues(alpha: 0.0)],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DitheredAuraPainter oldDelegate) {
    return shader != oldDelegate.shader ||
        isRadialMode != oldDelegate.isRadialMode ||
        stop0 != oldDelegate.stop0 ||
        stop1 != oldDelegate.stop1 ||
        stop2 != oldDelegate.stop2 ||
        stop3 != oldDelegate.stop3 ||
        stop4 != oldDelegate.stop4 ||
        centerA != oldDelegate.centerA ||
        centerB != oldDelegate.centerB ||
        radiusA != oldDelegate.radiusA ||
        radiusB != oldDelegate.radiusB;
  }
}

/// Non-scrolling, banding-free tonal ambient backdrop providing gentle Liquid
/// Expressive depth across Deep Ink / warm obsidian (dark) and Archival Paper
/// (light) modes.
class AmbientAuraBackground extends StatelessWidget {
  const AmbientAuraBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;
    final overlayStyle = squidkitSystemOverlayStyle(tokens.brightness);

    if (isDark) {
      final intensity = tokens.accentVariant == LiquidAccent.monochrome
          ? 0.004
          : 0.007;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: _DarkAmbientAuraSurface(
          baseColor: tokens.canvas,
          accentColor: tokens.accent,
          intensity: intensity,
          child: child,
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: ColoredBox(
        color: tokens.canvas,
        child: DitheredGradientSurface.dualRadial(
          baseColor: tokens.canvas,
          primaryAura: tokens.auraPrimary,
          secondaryAura: tokens.auraSecondary,
          child: child,
        ),
      ),
    );
  }
}

/// Full-screen Dark Mode background painted with `shaders/ambient_aura_dark.frag`,
/// falling back cleanly to flat [baseColor] (`#0E0D0C`) while loading or in tests.
class _DarkAmbientAuraSurface extends StatefulWidget {
  const _DarkAmbientAuraSurface({
    required this.baseColor,
    required this.accentColor,
    required this.intensity,
    required this.child,
  });

  final Color baseColor;
  final Color accentColor;
  final double intensity;
  final Widget child;

  @override
  State<_DarkAmbientAuraSurface> createState() =>
      _DarkAmbientAuraSurfaceState();
}

class _DarkAmbientAuraSurfaceState extends State<_DarkAmbientAuraSurface> {
  static Future<ui.FragmentProgram>? _cachedProgramFuture;

  ui.FragmentShader? _shader;
  bool _disposed = false;
  bool _loadAttempted = false;

  @override
  void initState() {
    super.initState();
    _loadShader();
  }

  Future<void> _loadShader() async {
    if (_loadAttempted || _disposed) return;
    _loadAttempted = true;

    try {
      final programFuture = _cachedProgramFuture ??=
          ui.FragmentProgram.fromAsset('shaders/ambient_aura_dark.frag');
      final program = await programFuture;
      if (_disposed || !mounted) return;
      final shader = program.fragmentShader();
      setState(() {
        _shader?.dispose();
        _shader = shader;
      });
    } on Object {
      _cachedProgramFuture = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final shader = _shader;
    _shader = null;
    shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.baseColor,
      child: CustomPaint(
        painter: _DarkAmbientAuraPainter(
          shader: _shader,
          baseColor: widget.baseColor,
          accentColor: widget.accentColor,
          intensity: widget.intensity,
        ),
        child: widget.child,
      ),
    );
  }
}

class _DarkAmbientAuraPainter extends CustomPainter {
  const _DarkAmbientAuraPainter({
    required this.shader,
    required this.baseColor,
    required this.accentColor,
    required this.intensity,
  });

  final ui.FragmentShader? shader;
  final Color baseColor;
  final Color accentColor;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final activeShader = shader;
    final rect = Offset.zero & size;

    if (activeShader == null) {
      // Clean flat #0E0D0C fallback while shader loads or in widget tests.
      canvas.drawRect(rect, Paint()..color = baseColor);
      return;
    }

    activeShader.setFloat(0, size.width);
    activeShader.setFloat(1, size.height);
    activeShader.setFloat(2, baseColor.r);
    activeShader.setFloat(3, baseColor.g);
    activeShader.setFloat(4, baseColor.b);
    activeShader.setFloat(5, accentColor.r);
    activeShader.setFloat(6, accentColor.g);
    activeShader.setFloat(7, accentColor.b);
    activeShader.setFloat(8, intensity);

    canvas.drawRect(rect, Paint()..shader = activeShader);
  }

  @override
  bool shouldRepaint(covariant _DarkAmbientAuraPainter oldDelegate) {
    return shader != oldDelegate.shader ||
        baseColor != oldDelegate.baseColor ||
        accentColor != oldDelegate.accentColor ||
        intensity != oldDelegate.intensity;
  }
}

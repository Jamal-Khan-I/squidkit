import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/google_glyph_icon.dart';
import '../../../core/widgets/refractive_glass_lens.dart';
import 'welcome_orb_physics.dart';

/// Signature Light-Mode-only Welcome Screen for Squidkit.
///
/// Always renders on warm porcelain `#FAF8F5` with editorial `#18181B` ink,
/// regardless of device or app theme mode:
/// - Stage 1: Centered Instrument Serif headline + flush rising refractive
///   bottom glass dome (`SWIPE UP TO ENTER`).
/// - Transition: Smooth rising cobalt glow crescent + temporary rainbow crystal
///   lens magnifying `"Meet Squidkit."` before dissolving cleanly away.
/// - Stage 2: 18 flat 2D solid-colored feature bubbles clustered strictly above
///   the borderless hand-drawn `squidkit_sketch_logo.png` merged directly into
///   the `#FAF8F5` canvas (ZERO center circle/bubble/card/border/shadow).
class WabiLightWelcome extends StatefulWidget {
  const WabiLightWelcome({
    required this.isGoogleBusy,
    required this.isExiting,
    required this.shaderActive,
    required this.onGoogleTap,
    required this.onOfflineTap,
    required this.onReleaseControllers,
    super.key,
  });

  final bool isGoogleBusy;
  final bool isExiting;
  final bool shaderActive;
  final VoidCallback onGoogleTap;
  final VoidCallback onOfflineTap;
  final ValueChanged<VoidCallback> onReleaseControllers;

  @override
  State<WabiLightWelcome> createState() => _WabiLightWelcomeState();
}

class _WabiLightWelcomeState extends State<WabiLightWelcome>
    with TickerProviderStateMixin {
  static const Color _porcelain = Color(0xFFFAF8F5);
  static const Color _inkPrimary = Color(0xFF18181B);
  static const Color _mutedInk = Color(0xFF78756E);
  static const Color _cobaltCore = Color(0xFF1E50FF);
  static const Color _cobaltGlow = Color(0xFF3D7BFF);

  static const double _commitThreshold = 0.35;
  static const double _reverseThreshold = 0.65;
  static const double _flingVelocityThreshold = 300.0;
  static const double _dragSpan = 280.0;

  static const SpringDescription _spring = SpringDescription(
    mass: 1.0,
    stiffness: 240.0,
    damping: 24.0,
  );

  late final AnimationController _morphController;
  late final AnimationController _revealController;
  late final WabiFountainPhysicsController _bubbles;

  bool _isStage2 = false;
  bool _isDragging = false;
  bool _isDraggingBubble = false;
  bool _bubblesLaunched = false;
  bool _disposed = false;
  double _dragAccumulatedDy = 0.0;
  double _thumbOffsetX = 0.0;

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController.unbounded(vsync: this, value: 0.0);
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _bubbles = WabiFountainPhysicsController(vsync: this);
    widget.onReleaseControllers(_releaseTickers);
  }

  void _releaseTickers() {
    if (_disposed) return;
    _morphController.stop();
    _revealController.stop();
    _bubbles.disposeTicker();
  }

  @override
  void dispose() {
    _disposed = true;
    _morphController.dispose();
    _revealController.dispose();
    _bubbles.dispose();
    super.dispose();
  }

  void _commitToStage2({double velocity = 0.0}) {
    final wasStage2 = _isStage2;
    _isStage2 = true;
    _isDragging = false;
    _isDraggingBubble = false;

    if (!wasStage2) {
      AppHaptics.medium();
    }

    _morphController.animateWith(
      SpringSimulation(_spring, _morphController.value, 1.0, velocity),
    );
    _revealController.forward(from: wasStage2 ? _revealController.value : 0.0);

    if (!_bubblesLaunched) {
      _bubblesLaunched = true;
      _bubbles.startFountain();
    }
    setState(() {});
  }

  void _reverseToStage1({double velocity = 0.0}) {
    final wasStage2 = _isStage2;
    _isStage2 = false;
    _isDragging = false;
    _isDraggingBubble = false;
    _bubblesLaunched = false;
    _thumbOffsetX = 0.0;

    if (wasStage2) {
      AppHaptics.light();
    }

    _morphController.animateWith(
      SpringSimulation(_spring, _morphController.value, 0.0, velocity),
    );
    _revealController.reverse();
    _bubbles.retract();
    setState(() {});
  }

  void _handleTapDown(TapDownDetails details) {
    if (!_isStage2 || widget.isExiting) return;
    if (_bubbles.hitTestBubble(details.localPosition) != null) {
      AppHaptics.light();
      _bubbles.nudgeBubbleAt(details.localPosition);
    }
  }

  void _handlePanStart(DragStartDetails details) {
    if (widget.isExiting) return;
    _dragAccumulatedDy = 0.0;

    if (_isStage2) {
      final hitIdx = _bubbles.hitTestBubble(details.localPosition);
      if (hitIdx != null) {
        _isDraggingBubble = true;
        _isDragging = false;
        AppHaptics.selection();
        _bubbles.beginDrag(hitIdx, details.localPosition);
        return;
      }
      _isDraggingBubble = false;
      _isDragging = true;
      _morphController.stop();
      return;
    }

    _isDraggingBubble = false;
    _isDragging = true;
    _morphController.stop();
    setState(() {});
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (widget.isExiting) return;

    if (_isDraggingBubble) {
      _bubbles.updateDrag(details.delta);
      return;
    }

    _dragAccumulatedDy += details.delta.dy;
    _thumbOffsetX = (_thumbOffsetX + details.delta.dx * 0.42).clamp(
      -54.0,
      54.0,
    );
    final next = (_morphController.value - details.delta.dy / _dragSpan).clamp(
      0.0,
      1.04,
    );
    _morphController.value = next;
  }

  void _handlePanEnd(DragEndDetails details) {
    if (widget.isExiting) return;

    if (_isDraggingBubble) {
      _isDraggingBubble = false;
      _bubbles.endDrag(details.velocity);
      return;
    }

    final vy = details.velocity.pixelsPerSecond.dy;
    final val = _morphController.value;

    if (!_isStage2) {
      if (val >= _commitThreshold || vy <= -_flingVelocityThreshold) {
        _commitToStage2(velocity: (-vy / _dragSpan).clamp(-2.0, 6.0));
      } else {
        _reverseToStage1();
      }
    } else {
      final shouldReverse =
          val <= _reverseThreshold ||
          _dragAccumulatedDy >= _dragSpan * _commitThreshold ||
          vy >= _flingVelocityThreshold;
      if (shouldReverse) {
        _reverseToStage1(velocity: (-vy / _dragSpan).clamp(-6.0, 2.0));
      } else {
        _commitToStage2();
      }
    }
  }

  void _handlePanCancel() {
    if (_isDraggingBubble) {
      _isDraggingBubble = false;
      _bubbles.endDrag(Velocity.zero);
      return;
    }
    if (_isStage2) {
      _commitToStage2();
    } else {
      _reverseToStage1();
    }
  }

  Widget _buildMeetTitle(
    BuildContext context,
    LiquidTokens tokens,
    double width,
  ) {
    final fontSize = width < 380 ? 32.0 : 35.0;
    final baseStyle = tokens
        .editorialDisplay(fontSize: fontSize)
        .copyWith(
          color: _inkPrimary,
          height: 1.08,
          fontWeight: FontWeight.w400,
        );

    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Meet '),
          TextSpan(
            text: 'Squidkit.',
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: baseStyle,
    );
  }

  Widget _buildMeetSubtitle(BuildContext context) {
    return Text(
      'The offline-first\nLinkedIn creator studio.',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(fontSize: 15, height: 1.42, color: _mutedInk),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return ColoredBox(
      color: _porcelain,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final safe = MediaQuery.paddingOf(context);
          final compact = size.height < 800;

          final usableBottom = safe.bottom + (compact ? 18 : 26);
          final bottomBlockHeight = compact ? 150.0 : 158.0;
          final pillsTop = size.height - usableBottom - bottomBlockHeight;

          // Hand-drawn sketch logo size scales smoothly on compact 360x780 viewports.
          final logoSize = compact ? 156.0 : 192.0;
          final titleHeight = compact ? 40.0 : 44.0;
          final subtitleHeight = 46.0;
          final logoToTitleGap = compact ? 16.0 : 20.0;
          final titleToSubtitleGap = 8.0;
          final copyToPillsGap = compact ? 30.0 : 52.0;

          final subtitleTop = pillsTop - copyToPillsGap - subtitleHeight;
          final titleTop = subtitleTop - titleToSubtitleGap - titleHeight;
          final logoTop = titleTop - logoToTitleGap - logoSize;

          // Hard keep-out floor strictly ABOVE the hand-drawn Squidkit sketch logo.
          final floorAboveLogo = math.max(
            safe.top + 116.0,
            logoTop - (compact ? 14.0 : 20.0),
          );

          // Stage 1 flush wide bottom dome.
          final domeHeight = math.max(
            compact ? 168.0 : 196.0,
            (compact ? 148.0 : 172.0) + safe.bottom,
          );
          final domeCenterY = size.height - domeHeight / 2;

          _bubbles.updateBounds(
            arenaSize: size,
            spawnOrigin: Offset(size.width / 2, logoTop + logoSize * 0.25),
            topCeiling: safe.top + 10.0,
            floorAboveLogo: floorAboveLogo,
            sideInset: 14.0,
          );

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapDown: _handleTapDown,
            onPanStart: _handlePanStart,
            onPanUpdate: _handlePanUpdate,
            onPanEnd: _handlePanEnd,
            onPanCancel: _handlePanCancel,
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _morphController,
                _revealController,
              ]),
              builder: (context, _) {
                final t = _morphController.value.clamp(0.0, 1.0);
                final revealT = _revealController.value;

                // Stage 1 headline fades cleanly between progress 0.02 -> 0.22.
                final introTextOpacity =
                    (1.0 - ((t - 0.02) / 0.20).clamp(0.0, 1.0));

                // Electric cobalt crescent inside bottom dome fades by progress 0.25.
                final cobaltGlowOpacity = _isDragging
                    ? math
                          .sin(((t.clamp(0.0, 0.25)) / 0.25) * math.pi)
                          .clamp(0.0, 1.0)
                    : 0.0;

                // Temporary crystal lens runs across Stage 1 -> Stage 2 drag,
                // then fades completely away when Stage 2 settles (NO center orb).
                final double lensWidth;
                final double lensHeight;
                final Offset lensCenter;

                if (t <= 0.55) {
                  final u = Curves.easeInOutCubic.transform(
                    (t / 0.55).clamp(0.0, 1.0),
                  );
                  lensWidth = ui.lerpDouble(size.width * 1.08, 178.0, u)!;
                  lensHeight = ui.lerpDouble(domeHeight, 178.0, u)!;
                  lensCenter = Offset(
                    size.width / 2 + _thumbOffsetX * u,
                    ui.lerpDouble(domeCenterY, titleTop + 20.0, u)!,
                  );
                } else {
                  final u = Curves.easeOutCubic.transform(
                    ((t - 0.55) / 0.45).clamp(0.0, 1.0),
                  );
                  final d = ui.lerpDouble(
                    178.0,
                    _isDragging ? 136.0 : 108.0,
                    u,
                  )!;
                  lensWidth = d;
                  lensHeight = d;
                  lensCenter = Offset(
                    size.width / 2 + _thumbOffsetX * (_isDragging ? 1.0 : 0.0),
                    titleTop + ui.lerpDouble(20.0, 8.0, u)!,
                  );
                }

                final isDomeMode = t < 0.34;
                final isMaskLensActive =
                    !isDomeMode &&
                    ((_isDragging && t > 0.18) ||
                        (!_isStage2 && t > 0.18 && t < 0.96));

                // Temporary lens cleanly fades away as Stage 2 reveal takes over.
                final temporaryLensOpacity = _isStage2
                    ? (1.0 - (revealT / 0.36).clamp(0.0, 1.0))
                    : 1.0;

                // Staggered Stage 2 reveals.
                final logoReveal = Curves.easeOutCubic.transform(
                  (revealT / 0.58).clamp(0.0, 1.0),
                );
                final titleReveal = Curves.easeOutCubic.transform(
                  ((revealT - 0.10) / 0.50).clamp(0.0, 1.0),
                );
                final subtitleReveal = Curves.easeOutCubic.transform(
                  ((revealT - 0.28) / 0.50).clamp(0.0, 1.0),
                );
                final pillsReveal = Curves.easeOutCubic.transform(
                  ((revealT - 0.46) / 0.54).clamp(0.0, 1.0),
                );

                final lensLeft = lensCenter.dx - lensWidth / 2;
                final lensTop = lensCenter.dy - lensHeight / 2;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 1. Stage 1 centered editorial headline (NO top wordmark).
                    if (introTextOpacity > 0.01)
                      Positioned(
                        left: tokens.spaceLg,
                        right: tokens.spaceLg,
                        top: 0,
                        bottom: domeHeight * 0.65,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: introTextOpacity,
                            child: Center(
                              child: Text(
                                'A new era of\nLinkedIn craft.',
                                textAlign: TextAlign.center,
                                style: tokens
                                    .editorialDisplay(fontSize: 36)
                                    .copyWith(
                                      fontWeight: FontWeight.w400,
                                      height: 1.10,
                                      color: _inkPrimary,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // 2. 18 flat 2D solid-colored feature bubbles strictly above the sketch logo.
                    IgnorePointer(
                      child: CustomPaint(
                        painter: WabiFountainPainter(controller: _bubbles),
                        size: size,
                      ),
                    ),

                    // 3. Hand-drawn transparent Squidkit sketch logo merged directly onto #FAF8F5
                    // (NO circular container, NO border, NO drop shadow, NO background card).
                    if (_isStage2 && logoReveal > 0.01)
                      Positioned(
                        left: (size.width - logoSize) / 2,
                        top: logoTop,
                        width: logoSize,
                        height: logoSize,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: logoReveal,
                            child: Transform.scale(
                              scale: ui.lerpDouble(0.92, 1.0, logoReveal)!,
                              child: Image.asset(
                                'assets/images/squidkit_sketch_logo.png',
                                width: logoSize,
                                height: logoSize,
                                fit: BoxFit.contain,
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                        ),
                      ),

                    // 4. Stage 2 headline & subtitle below the sketch logo.
                    if (_isStage2 && titleReveal > 0.01)
                      Positioned(
                        top: titleTop,
                        left: tokens.spaceLg,
                        right: tokens.spaceLg,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: titleReveal,
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - titleReveal) * 14),
                              child: _buildMeetTitle(
                                context,
                                tokens,
                                size.width,
                              ),
                            ),
                          ),
                        ),
                      ),

                    if (_isStage2 && subtitleReveal > 0.01)
                      Positioned(
                        top: subtitleTop,
                        left: tokens.spaceLg,
                        right: tokens.spaceLg,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: subtitleReveal,
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - subtitleReveal) * 12),
                              child: _buildMeetSubtitle(context),
                            ),
                          ),
                        ),
                      ),

                    // 5. Stage 1 flush dome / temporary transition crystal lens (fades out in Stage 2).
                    if (isDomeMode ||
                        (isMaskLensActive && temporaryLensOpacity > 0.01))
                      Positioned(
                        left: lensLeft,
                        top: lensTop,
                        width: lensWidth,
                        height: lensHeight,
                        child: IgnorePointer(
                          ignoring: !isDomeMode,
                          child: Opacity(
                            opacity: isDomeMode ? 1.0 : temporaryLensOpacity,
                            child: Semantics(
                              button: isDomeMode,
                              label: 'Swipe up to enter',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: isDomeMode
                                    ? () => _commitToStage2()
                                    : null,
                                child: isDomeMode
                                    ? _buildStage1Dome(
                                        context: context,
                                        t: t,
                                        cobaltGlowOpacity: cobaltGlowOpacity,
                                        domeCueOpacity: (1.0 - t * 3.8).clamp(
                                          0.0,
                                          1.0,
                                        ),
                                        safeBottom: safe.bottom,
                                      )
                                    : _buildTemporaryCrystalLens(
                                        context: context,
                                        tokens: tokens,
                                        screenSize: size,
                                        lensLeft: lensLeft,
                                        lensTop: lensTop,
                                        lensWidth: lensWidth,
                                        lensHeight: lensHeight,
                                        titleTop: titleTop,
                                        subtitleTop: subtitleTop,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // 6. Staggered bottom action pills (Stage 2).
                    if (_isStage2 && pillsReveal > 0.01)
                      Positioned(
                        left: tokens.spaceLg,
                        right: tokens.spaceLg,
                        top: pillsTop,
                        child: IgnorePointer(
                          ignoring: widget.isExiting,
                          child: Opacity(
                            opacity: pillsReveal,
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - pillsReveal) * 18),
                              child: _WabiBottomPills(
                                isGoogleBusy: widget.isGoogleBusy,
                                onGoogleTap: widget.onGoogleTap,
                                onOfflineTap: widget.onOfflineTap,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildStage1Dome({
    required BuildContext context,
    required double t,
    required double cobaltGlowOpacity,
    required double domeCueOpacity,
    required double safeBottom,
  }) {
    return ClipPath(
      clipper: _WabiDomeClipper(progress: (t / 0.34).clamp(0.0, 1.0)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.92),
                  Colors.white.withValues(alpha: 0.78),
                  Colors.white.withValues(alpha: 0.96),
                ],
              ),
            ),
          ),
          if (cobaltGlowOpacity > 0.01)
            Opacity(
              opacity: cobaltGlowOpacity,
              child: const CustomPaint(
                painter: _CobaltCrescentPainter(
                  core: _cobaltCore,
                  glow: _cobaltGlow,
                ),
              ),
            ),
          const CustomPaint(painter: _DomeTopLipPainter()),
          if (domeCueOpacity > 0.01)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: safeBottom + 36),
                child: Opacity(
                  opacity: domeCueOpacity,
                  child: Text(
                    'SWIPE UP TO ENTER',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.8,
                      color: _mutedInk,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTemporaryCrystalLens({
    required BuildContext context,
    required LiquidTokens tokens,
    required Size screenSize,
    required double lensLeft,
    required double lensTop,
    required double lensWidth,
    required double lensHeight,
    required double titleTop,
    required double subtitleTop,
  }) {
    final revealCanvas = ColoredBox(
      color: _porcelain,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: -lensLeft,
            top: -lensTop,
            width: screenSize.width,
            height: screenSize.height,
            child: Stack(
              children: [
                Positioned(
                  top: titleTop,
                  left: tokens.spaceLg,
                  right: tokens.spaceLg,
                  child: _buildMeetTitle(context, tokens, screenSize.width),
                ),
                Positioned(
                  top: subtitleTop,
                  left: tokens.spaceLg,
                  right: tokens.spaceLg,
                  child: _buildMeetSubtitle(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            spreadRadius: -4,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: RefractiveGlassLens(
        active: widget.shaderActive,
        isCircular: true,
        isDark: false,
        strength: 1.0,
        chroma: 1.08,
        highlight: 0.95,
        lensCenter: Offset(lensWidth / 2, lensHeight / 2),
        lensRadius: math.min(lensWidth, lensHeight) / 2,
        child: revealCanvas,
      ),
    );
  }
}

class _WabiDomeClipper extends CustomClipper<Path> {
  const _WabiDomeClipper({required this.progress});
  final double progress;

  @override
  Path getClip(Size size) {
    final t = progress.clamp(0.0, 1.0);
    final topRy = ui.lerpDouble(size.height * 0.92, size.height * 0.55, t)!;
    final bottomR = ui.lerpDouble(0.0, size.height * 0.42, t)!;
    return Path()..addRRect(
      RRect.fromRectAndCorners(
        Offset.zero & size,
        topLeft: Radius.elliptical(size.width * 0.50, topRy),
        topRight: Radius.elliptical(size.width * 0.50, topRy),
        bottomLeft: Radius.circular(bottomR),
        bottomRight: Radius.circular(bottomR),
      ),
    );
  }

  @override
  bool shouldReclip(covariant _WabiDomeClipper oldClipper) =>
      (oldClipper.progress - progress).abs() > 0.001;
}

class _DomeTopLipPainter extends CustomPainter {
  const _DomeTopLipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final ry = size.height * 0.92;
    final path = Path()
      ..moveTo(0, ry)
      ..arcToPoint(
        Offset(size.width, ry),
        radius: Radius.elliptical(size.width / 2, ry),
        clockwise: true,
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.92);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CobaltCrescentPainter extends CustomPainter {
  const _CobaltCrescentPainter({required this.core, required this.glow});
  final Color core;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = Offset(size.width / 2, size.height * 1.15);
    final radius = size.width * 0.52;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 34.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20.0)
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          glow.withValues(alpha: 0.15),
          core.withValues(alpha: 0.95),
          glow.withValues(alpha: 0.95),
          core.withValues(alpha: 0.95),
          glow.withValues(alpha: 0.15),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _CobaltCrescentPainter oldDelegate) => false;
}

class _WabiBottomPills extends StatelessWidget {
  const _WabiBottomPills({
    required this.isGoogleBusy,
    required this.onGoogleTap,
    required this.onOfflineTap,
  });

  final bool isGoogleBusy;
  final VoidCallback onGoogleTap;
  final VoidCallback onOfflineTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isGoogleBusy ? null : onGoogleTap,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isGoogleBusy)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: Color(0xFF18181B),
                      ),
                    )
                  else
                    const GoogleGlyphIcon(size: 16, color: Color(0xFF18181B)),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Continue with Google',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF18181B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: Material(
            color: const Color(0xFF18181B),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: isGoogleBusy ? null : onOfflineTap,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    LucideIcons.arrowRight,
                    size: 17,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      'Enter Studio Offline',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Zero LinkedIn APIs · Private by default',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            color: const Color(0xFF78756E),
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

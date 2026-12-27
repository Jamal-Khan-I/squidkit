import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Descriptor for each flat 2D solid-colored feature bubble.
@immutable
class FlatBubbleSpec {
  const FlatBubbleSpec({
    required this.icon,
    required this.fillColor,
    required this.iconColor,
    required this.diameter,
  });

  final IconData icon;
  final Color fillColor;
  final Color iconColor;
  final double diameter;
}

class _PaletteEntry {
  const _PaletteEntry(this.fill, this.icon);
  final Color fill;
  final Color icon;
}

class _FlatBubble {
  _FlatBubble({
    required this.spec,
    required this.spawnDelaySec,
    required this.launchVx,
    required this.launchVy,
    required this.buoyancy,
    required this.phase,
  });

  final FlatBubbleSpec spec;
  final double spawnDelaySec;
  final double launchVx;
  final double launchVy;
  final double buoyancy;
  final double phase;

  bool spawned = false;
  bool clearedFloor = false;
  Offset position = Offset.zero;
  Offset velocity = Offset.zero;
  double scale = 0.15;
  double get radius => spec.diameter / 2;
}

/// Buoyant physics engine driving 18 crisp, flat 2D colored feature bubbles
/// strictly inside the upper safe area ABOVE the hand-drawn Squidkit logo.
///
/// Supports lively eruption, helium ceiling clustering, elastic bubble-bubble
/// collisions, and interactive tap/flick/drag manipulation.
class WabiFountainPhysicsController extends ChangeNotifier {
  WabiFountainPhysicsController({required TickerProvider vsync}) {
    _ticker = vsync.createTicker(_onTick);
    _initBubbles();
  }

  static const _PaletteEntry _vermilion = _PaletteEntry(
    Color(0xFFFF4D2E),
    Colors.white,
  );
  static const _PaletteEntry _cobalt = _PaletteEntry(
    Color(0xFF2E5BFF),
    Colors.white,
  );
  static const _PaletteEntry _marigold = _PaletteEntry(
    Color(0xFFF4B63D),
    Color(0xFF18181B),
  );
  static const _PaletteEntry _emerald = _PaletteEntry(
    Color(0xFF22B567),
    Colors.white,
  );
  static const _PaletteEntry _irisViolet = _PaletteEntry(
    Color(0xFF7C5CFF),
    Colors.white,
  );
  static const _PaletteEntry _coralRose = _PaletteEntry(
    Color(0xFFF25581),
    Colors.white,
  );
  static const _PaletteEntry _deepInk = _PaletteEntry(
    Color(0xFF1E2028),
    Colors.white,
  );
  static const _PaletteEntry _teal = _PaletteEntry(
    Color(0xFF14A69E),
    Colors.white,
  );

  static const List<_PaletteEntry> _palette = [
    _vermilion,
    _cobalt,
    _marigold,
    _emerald,
    _irisViolet,
    _coralRose,
    _deepInk,
    _teal,
  ];

  /// Exact 18 Squidkit creator features (strictly monochrome LucideIcons, zero emojis).
  static const List<IconData> featureIcons = [
    LucideIcons.penTool, // 1. Post Writing
    LucideIcons.sparkles, // 2. AI Rewrite & Multi-Key Assist
    LucideIcons.audioWaveform, // 3. Voice DNA
    LucideIcons.zap, // 4. Hook Lab
    LucideIcons.fileText, // 5. Drafts & Templates
    LucideIcons.bookmark, // 6. Swipe Vault
    LucideIcons.messageSquare, // 7. CTA & Comment Craft
    LucideIcons.layers, // 8. Carousel Builder
    LucideIcons.image, // 9. Slide & Visual Export
    LucideIcons.palette, // 10. Brand Kit
    LucideIcons.type, // 11. Typography Formatting
    LucideIcons.calendar, // 12. Content Planner
    LucideIcons.clock, // 13. Posting Cadence
    LucideIcons.send, // 14. Client / Mentor Approval Links
    LucideIcons.hash, // 15. Topic & Niche Tags
    LucideIcons.trendingUp, // 16. Growth Pulse
    LucideIcons.barChart3, // 17. Post Analytics
    LucideIcons.shieldCheck, // 18. Offline-First & Zero LinkedIn APIs
  ];

  static int get bubbleCount => featureIcons.length;

  late final Ticker _ticker;
  final List<_FlatBubble> _bubbles = [];

  Size _arenaSize = Size.zero;
  Offset _spawnOrigin = Offset.zero;
  double _topCeiling = 40.0;
  double _floorAboveLogo = 240.0;
  double _sideInset = 14.0;

  double _elapsedSec = 0.0;
  Duration? _lastTick;
  bool _active = false;
  bool _disposed = false;
  bool _tickerDisposed = false;
  double _visibility = 0.0;
  int? _draggedIndex;
  Offset _lastDragDelta = Offset.zero;

  double get visibility => _visibility;
  bool get isActive => _active;
  int get spawnedCount => _bubbles.where((b) => b.spawned).length;
  int? get draggedIndex => _draggedIndex;

  void _initBubbles() {
    _bubbles.clear();
    final rng = math.Random(24);
    var cursor = 0.14;

    for (var i = 0; i < featureIcons.length; i++) {
      final diameter = 34.0 + (i % 5) * 2.6 + rng.nextDouble() * 1.6; // 34-46px
      final tone = _palette[i % _palette.length];
      final side = i.isEven ? -1.0 : 1.0;
      final spread = 0.25 + (i % 5) * 0.22 + rng.nextDouble() * 0.20;
      final launchVx = side * (85.0 + 185.0 * spread);
      final launchVy = -(235.0 + rng.nextDouble() * 145.0);
      final buoyancy = 165.0 + rng.nextDouble() * 65.0;

      _bubbles.add(
        _FlatBubble(
          spec: FlatBubbleSpec(
            icon: featureIcons[i],
            fillColor: tone.fill,
            iconColor: tone.icon,
            diameter: diameter.clamp(34.0, 46.0),
          ),
          spawnDelaySec: cursor,
          launchVx: launchVx,
          launchVy: launchVy,
          buoyancy: buoyancy,
          phase: rng.nextDouble() * math.pi * 2,
        ),
      );
      cursor += 0.055 + rng.nextDouble() * 0.025;
    }
  }

  void updateBounds({
    required Size arenaSize,
    required Offset spawnOrigin,
    required double topCeiling,
    required double floorAboveLogo,
    double sideInset = 14.0,
  }) {
    _arenaSize = arenaSize;
    _spawnOrigin = spawnOrigin;
    _topCeiling = topCeiling;
    _floorAboveLogo = math.max(topCeiling + 110.0, floorAboveLogo);
    _sideInset = sideInset;

    for (final b in _bubbles) {
      if (!b.spawned) {
        b.position = spawnOrigin;
      } else if (b.clearedFloor) {
        b.position = _clampUpperZone(b.position, b.radius);
      }
    }
  }

  void startFountain() {
    if (_disposed || _tickerDisposed) return;
    _initBubbles();
    _elapsedSec = 0.0;
    _active = true;
    _visibility = 1.0;
    _draggedIndex = null;
    for (final b in _bubbles) {
      b.position = _spawnOrigin;
    }
    _wakeTicker();
    notifyListeners();
  }

  void retract() {
    if (_disposed) return;
    _active = false;
    _draggedIndex = null;
    _wakeTicker();
    notifyListeners();
  }

  int? hitTestBubble(Offset point, {double touchPadding = 8.0}) {
    if (!_active || _visibility < 0.35) return null;
    for (var i = _bubbles.length - 1; i >= 0; i--) {
      final b = _bubbles[i];
      if (!b.spawned) continue;
      if ((point - b.position).distance <= b.radius * b.scale + touchPadding) {
        return i;
      }
    }
    return null;
  }

  void beginDrag(int index, Offset point) {
    if (_disposed || index < 0 || index >= _bubbles.length) return;
    _draggedIndex = index;
    _lastDragDelta = Offset.zero;
    final b = _bubbles[index];
    b.clearedFloor = true;
    b.velocity = Offset.zero;
    b.position = _clampUpperZone(point, b.radius * b.scale);
    _wakeTicker();
    notifyListeners();
  }

  void updateDrag(Offset delta) {
    final idx = _draggedIndex;
    if (_disposed || idx == null) return;
    final b = _bubbles[idx];
    _lastDragDelta = delta;
    b.position = _clampUpperZone(b.position + delta, b.radius * b.scale);
    b.velocity = Offset.zero;
    notifyListeners();
  }

  void endDrag(Velocity velocity) {
    final idx = _draggedIndex;
    if (_disposed || idx == null) return;
    final b = _bubbles[idx];
    final v = velocity.pixelsPerSecond;
    b.velocity = v.distance > 12.0
        ? Offset(v.dx.clamp(-780.0, 780.0), v.dy.clamp(-780.0, 780.0))
        : _lastDragDelta * 26.0;
    _draggedIndex = null;
    _wakeTicker();
    notifyListeners();
  }

  void nudgeBubbleAt(Offset point) {
    final idx = hitTestBubble(point);
    if (idx == null) return;
    final b = _bubbles[idx];
    b.clearedFloor = true;
    b.velocity += Offset((point.dx - b.position.dx) * -8.0, 210.0);
    _wakeTicker();
    notifyListeners();
  }

  void _wakeTicker() {
    if (_disposed || _tickerDisposed) return;
    if (!_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void disposeTicker() {
    if (_tickerDisposed) return;
    _tickerDisposed = true;
    _ticker
      ..stop()
      ..dispose();
  }

  Offset _clampUpperZone(Offset p, double r) {
    final minX = _sideInset + r;
    final maxX = math.max(minX, _arenaSize.width - _sideInset - r);
    final minY = _topCeiling + r;
    final maxY = math.max(minY, _floorAboveLogo - r);
    return Offset(p.dx.clamp(minX, maxX), p.dy.clamp(minY, maxY));
  }

  void _onTick(Duration elapsed) {
    if (_disposed || _arenaSize.isEmpty) {
      _ticker.stop();
      return;
    }

    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;

    final rawDt = (elapsed - prev).inMicroseconds / 1000000.0;
    final dt = rawDt.clamp(0.001, 0.032);
    _elapsedSec += dt;

    if (!_active) {
      _visibility = math.max(0.0, _visibility - dt * 4.5);
      for (final b in _bubbles) {
        if (!b.spawned) continue;
        b.position +=
            (_spawnOrigin - b.position) * (1.0 - math.exp(-10.0 * dt));
        b.scale *= math.exp(-10.0 * dt);
      }
      notifyListeners();
      if (_visibility <= 0.01) {
        for (final b in _bubbles) {
          b.spawned = false;
          b.clearedFloor = false;
          b.scale = 0.15;
        }
        _ticker.stop();
      }
      return;
    }

    final minXBase = _sideInset;
    final maxXBase = _arenaSize.width - _sideInset;

    for (var i = 0; i < _bubbles.length; i++) {
      final b = _bubbles[i];
      if (!b.spawned) {
        if (_elapsedSec >= b.spawnDelaySec) {
          b.spawned = true;
          b.clearedFloor = false;
          b.position = _spawnOrigin;
          b.velocity = Offset(b.launchVx, b.launchVy);
          b.scale = 0.15;
        } else {
          continue;
        }
      }

      b.scale += (1.0 - b.scale) * (1.0 - math.exp(-10.0 * dt));
      if (_draggedIndex == i) continue;

      // Gentle helium buoyancy pulling into one cohesive playful top cluster.
      final bobX = math.sin(_elapsedSec * 1.25 + b.phase) * 10.0;
      final centerPull = (_arenaSize.width * 0.5 - b.position.dx) * 0.85;
      b.velocity += Offset((bobX + centerPull) * dt, -b.buoyancy * dt);
      b.velocity *= math.exp(-1.65 * dt);
      b.position += b.velocity * dt;

      final effR = b.radius * b.scale;

      if (!b.clearedFloor && b.position.dy + effR <= _floorAboveLogo) {
        b.clearedFloor = true;
      }

      if (b.position.dx - effR < minXBase) {
        b.position = Offset(minXBase + effR, b.position.dy);
        b.velocity = Offset(b.velocity.dx.abs() * 0.45, b.velocity.dy);
      } else if (b.position.dx + effR > maxXBase) {
        b.position = Offset(maxXBase - effR, b.position.dy);
        b.velocity = Offset(-b.velocity.dx.abs() * 0.45, b.velocity.dy);
      }

      if (b.position.dy - effR < _topCeiling) {
        b.position = Offset(b.position.dx, _topCeiling + effR);
        b.velocity = Offset(b.velocity.dx * 0.90, b.velocity.dy.abs() * 0.28);
      }

      // Hard keep-out floor strictly ABOVE the hand-drawn Squidkit logo.
      if (b.clearedFloor && b.position.dy + effR > _floorAboveLogo) {
        b.position = Offset(b.position.dx, _floorAboveLogo - effR);
        b.velocity = Offset(b.velocity.dx, -b.velocity.dy.abs() * 0.35);
      }
    }

    // Smooth elastic bubble-bubble collision resolution.
    for (var i = 0; i < _bubbles.length; i++) {
      final a = _bubbles[i];
      if (!a.spawned) continue;
      for (var j = i + 1; j < _bubbles.length; j++) {
        final b = _bubbles[j];
        if (!b.spawned) continue;
        final delta = b.position - a.position;
        final dist = delta.distance;
        final ra = a.radius * a.scale;
        final rb = b.radius * b.scale;
        final minDist = ra + rb + 4.0;
        if (dist < minDist && dist > 0.001) {
          final normal = delta / dist;
          final overlap = (minDist - dist) * 0.5;
          if (_draggedIndex != i) {
            a.position -= normal * overlap;
          }
          if (_draggedIndex != j) {
            b.position += normal * overlap;
          }

          final relVel = b.velocity - a.velocity;
          final vn = relVel.dx * normal.dx + relVel.dy * normal.dy;
          if (vn < 0) {
            final impulse = -0.64 * vn;
            if (_draggedIndex != i) {
              a.velocity -= normal * impulse;
            }
            if (_draggedIndex != j) {
              b.velocity += normal * impulse;
            }
          }
        }
      }
    }

    // Final airtight clamp so bubbles never intrude on the sketch logo or title.
    for (final b in _bubbles) {
      if (!b.spawned) continue;
      final effR = b.radius * b.scale;
      final minX = minXBase + effR;
      final maxX = math.max(minX, maxXBase - effR);
      final minY = _topCeiling + effR;
      final maxY = b.clearedFloor
          ? math.max(minY, _floorAboveLogo - effR)
          : _arenaSize.height;
      b.position = Offset(
        b.position.dx.clamp(minX, maxX),
        b.position.dy.clamp(minY, maxY),
      );
    }

    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    disposeTicker();
    super.dispose();
  }
}

/// Strictly flat 2D solid-fill CustomPainter: zero 3D gradients, zero specular
/// highlights, zero rim bevels, zero reflection dots, zero drop shadows.
class WabiFountainPainter extends CustomPainter {
  WabiFountainPainter({required this.controller}) : super(repaint: controller);

  final WabiFountainPhysicsController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final vis = controller.visibility;
    if (vis <= 0.01) return;

    for (final b in controller._bubbles) {
      if (!b.spawned) continue;
      final r = b.radius * b.scale;
      if (r <= 2.5) continue;

      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..isAntiAlias = true
        ..color = b.spec.fillColor.withValues(alpha: vis);
      canvas.drawCircle(b.position, r, fillPaint);

      final iconPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(b.spec.icon.codePoint),
          style: TextStyle(
            fontSize: r * 0.90,
            fontFamily: b.spec.icon.fontFamily,
            package: b.spec.icon.fontPackage,
            color: b.spec.iconColor.withValues(alpha: vis),
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      iconPainter.paint(
        canvas,
        Offset(
          b.position.dx - iconPainter.width / 2,
          b.position.dy - iconPainter.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant WabiFountainPainter oldDelegate) =>
      oldDelegate.controller != controller;
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Coordinates the 4 bespoke Braun / Dieter Rams tab icon micro-animations
/// across both layers of `GlassTabBar.bottom` (resting unselected row + lifted
/// magnifying refractive lens row).
///
/// Driving all 4 stateless [CustomPainter] icons from one parent-owned
/// controller guarantees:
/// - **Zero desync** between the normal row and the `LensContentWarp` magnified
///   copy while the glass lens sweeps or is scrubbed with a finger.
/// - **Constant-time arrival lead (~60 ms)** — each icon waits only long enough
///   for the lifted glass lens to reach the destination tab, even when Slow-Mo
///   (`0.38×`) is enabled (so Slow-Mo elongates the *mechanical motion*, never
///   a dead pause).
/// - **Zero leaked timers** — every transition runs on Flutter's own
///   [AnimationController] ticker.
class BraunTabIconController {
  BraunTabIconController({
    required TickerProvider vsync,
    int initialIndex = 0,
    bool slowMo = false,
  })  : _activeIndex = initialIndex,
        _slowMo = slowMo {
    _controllers = List<AnimationController>.generate(
      4,
      (i) => AnimationController(
        vsync: vsync,
        duration: _durationFor(i, slowMo),
        reverseDuration: _reverseDuration(slowMo),
        value: i == initialIndex ? 1.0 : 0.0,
      ),
    );
  }

  static const List<int> _baseDurationsMs = [860, 700, 780, 780];
  static const int _baseReverseMs = 220;
  static const double _slowMoFactor = 2.6;
  static const double _arrivalLeadMs = 64.0;

  late final List<AnimationController> _controllers;
  int _activeIndex;
  bool _slowMo;

  int get activeIndex => _activeIndex;
  bool get slowMo => _slowMo;

  Animation<double> animationFor(int index) => _controllers[index];

  /// Normalized arrival hold (`~58 ms` in real wall-clock time regardless of
  /// Slow-Mo multiplier).
  double leadFractionFor(int index) {
    final totalMs = _durationFor(index, _slowMo).inMilliseconds;
    return (_arrivalLeadMs / totalMs).clamp(0.02, 0.11);
  }

  static Duration _durationFor(int index, bool slowMo) {
    final ms =
        (_baseDurationsMs[index] * (slowMo ? _slowMoFactor : 1.0)).round();
    return Duration(milliseconds: ms);
  }

  static Duration _reverseDuration(bool slowMo) {
    final ms = (_baseReverseMs * (slowMo ? _slowMoFactor : 1.0)).round();
    return Duration(milliseconds: ms);
  }

  /// Updates the Slow-Mo showcase multiplier on all 4 icon controllers.
  void setSlowMo(bool enabled) {
    if (_slowMo == enabled) return;
    _slowMo = enabled;
    for (var i = 0; i < _controllers.length; i++) {
      _controllers[i].duration = _durationFor(i, enabled);
      _controllers[i].reverseDuration = _reverseDuration(enabled);
    }
  }

  /// Triggers the mechanical micro-animation for [index] and smoothly returns
  /// the previously active tab icon to its monochrome resting geometry.
  void selectTab(
    int index, {
    bool reduceMotion = false,
    bool replay = false,
  }) {
    assert(index >= 0 && index < _controllers.length);
    final previous = _activeIndex;
    _activeIndex = index;

    if (reduceMotion) {
      for (var i = 0; i < _controllers.length; i++) {
        _controllers[i].value = i == index ? 1.0 : 0.0;
      }
      return;
    }

    if (previous != index) {
      _controllers[previous].reverse();
      _controllers[index].forward(from: 0.0);
    } else if (replay) {
      _controllers[index].forward(from: 0.0);
    }
  }

  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
  }
}

/// Normalized tactile lift-and-snap impulse (`0 → exact 1.0 peak at p≈0.36 →
/// gentle magnetic tuck below 0 → exact 0.0 at p=1.0`).
double _tactilePopImpulse(double p) {
  final clamped = p.clamp(0.0, 1.0);
  if (clamped == 0.0 || clamped == 1.0) return 0.0;
  if (clamped <= 0.36) {
    return Curves.easeOutCubic.transform(clamped / 0.36);
  }
  final u = (clamped - 0.36) / 0.64;
  return (1.0 - u) * math.cos(u * math.pi * 1.45) * math.exp(-2.4 * u);
}

/// Weighted rotary knob detent twist: `−12°` tactile anticipation wind-up,
/// sweeping smoothly clockwise past the target to `~+61°` overshoot before
/// snapping decisively onto `+46°` (`1:30`).
double _rotaryDetentAngleRad(double motionT) {
  final t = motionT.clamp(0.0, 1.0);
  const anticipationRad = -12.0 * math.pi / 180.0;
  const targetRad = 46.0 * math.pi / 180.0;
  if (t <= 0.18) {
    return anticipationRad * Curves.easeInOut.transform(t / 0.18);
  }
  final u = (t - 0.18) / 0.82;
  final osc =
      math.exp(-2.7 * u) * math.cos(u * math.pi * 2.15) * (1.0 - u * u * u);
  return anticipationRad + (targetRad - anticipationRad) * (1.0 - osc);
}

// =============================================================================
// 1. Timer Icon — Chunky Braun Rotary Dial with Sweeping Accent Arc
// =============================================================================

/// Braun open-ring rotary timer icon (`Timer` tab).
///
/// Tuned to match the exact visual mass of `Routines`, `Clock`, and `Settings`:
/// chunky rounded outer arc (`0.145×` stroke), bold sculpted circular center
/// hub (`0.182×` radius), and a diagonal radial pointer meeting `~4:24`.
class BraunTimerTabIcon extends StatelessWidget {
  const BraunTimerTabIcon({
    super.key,
    this.animation,
    this.progress = 0.0,
    this.leadFraction = 0.09,
    required this.inkColor,
    required this.mutedTrackColor,
    required this.accentColor,
    this.size = 26.0,
  });

  final Animation<double>? animation;
  final double progress;
  final double leadFraction;
  final Color inkColor;
  final Color mutedTrackColor;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BraunTimerIconPainter(
          animation: animation,
          staticProgress: progress,
          leadFraction: leadFraction,
          inkColor: inkColor,
          mutedTrackColor: mutedTrackColor,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _BraunTimerIconPainter extends CustomPainter {
  _BraunTimerIconPainter({
    required this.animation,
    required this.staticProgress,
    required this.leadFraction,
    required this.inkColor,
    required this.mutedTrackColor,
    required this.accentColor,
  }) : super(repaint: animation);

  final Animation<double>? animation;
  final double staticProgress;
  final double leadFraction;
  final Color inkColor;
  final Color mutedTrackColor;
  final Color accentColor;

  static const double _leftStartRad = 148.0 * math.pi / 180.0; // ~8:00
  static const double _topRad = -math.pi / 2.0; // 12:00
  static const double _leftSweepRad = 122.0 * math.pi / 180.0; // 8:00 -> 12:00
  static const double _rightSweepRad = 132.0 * math.pi / 180.0; // 12:00 -> 4:24
  static const double _pointerAngleRad = _topRad + _rightSweepRad;
  // Silky S-curve so the vermilion arc visibly eases out of 12:00 after the
  // thumb lifts, glides gracefully around 1 -> 2 -> 3 -> 4:24, and kisses home.
  static const Cubic _sweepCurve = Cubic(0.42, 0.0, 0.14, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final t = (animation?.value ?? staticProgress).clamp(0.0, 1.0);
    final activeSpan = (1.0 - leadFraction).clamp(0.2, 1.0);
    final rawSweep = ((t - leadFraction) / (activeSpan * 0.94)).clamp(0.0, 1.0);
    final sweepT = _sweepCurve.transform(rawSweep);
    final fadeT = Curves.easeOut.transform(
      ((t - leadFraction * 0.6) / 0.14).clamp(0.0, 1.0),
    );

    final side = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = side * 0.39;
    final strokeW = side * 0.142;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. Left neutral gray open track (~8:00 -> 12:00).
    canvas.drawArc(
      rect,
      _leftStartRad,
      _leftSweepRad,
      false,
      Paint()
        ..color = mutedTrackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    // 2. Right dark track (12:00 -> 4:24) underneath the accent sweep.
    canvas.drawArc(
      rect,
      _topRad,
      _rightSweepRad,
      false,
      Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    // 3. Deliberate sweeping Braun vermilion-orange arc (12:00 -> 4:24).
    if (sweepT > 0.004) {
      canvas.drawArc(
        rect,
        _topRad,
        _rightSweepRad * sweepT,
        false,
        Paint()
          ..color = accentColor.withValues(alpha: fadeT)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW * 1.04
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4. Sculpted bold center hub + diagonal pointer needle at ~4:24 with a
    // delicate detent click right as the sweeping orange arc kisses it.
    final kissPhase = ((sweepT - 0.72) / 0.28).clamp(0.0, 1.0);
    final pointerDetent = math.sin(kissPhase * math.pi) *
        math.exp(-1.5 * kissPhase) *
        (7.5 * math.pi / 180.0);
    final needleAngle = _pointerAngleRad + pointerDetent;
    final needleEnd = Offset(
      center.dx + math.cos(needleAngle) * (radius * 1.02),
      center.dy + math.sin(needleAngle) * (radius * 1.02),
    );

    canvas.drawLine(
      center,
      needleEnd,
      Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW * 0.88
        ..strokeCap = StrokeCap.round,
    );

    final hubScale = 1.0 + 0.08 * math.sin(sweepT * math.pi);
    canvas.drawCircle(
      center,
      side * 0.178 * hubScale,
      Paint()
        ..color = inkColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _BraunTimerIconPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.staticProgress != staticProgress ||
        oldDelegate.leadFraction != leadFraction ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.mutedTrackColor != mutedTrackColor ||
        oldDelegate.accentColor != accentColor;
  }
}

// =============================================================================
// 2. Routines Icon — 2x2 Bento Grid with Popping Accent Top-Left Tile
// =============================================================================

/// Braun 2×2 bento grid icon (`Routines` tab).
class BraunRoutinesTabIcon extends StatelessWidget {
  const BraunRoutinesTabIcon({
    super.key,
    this.animation,
    this.progress = 0.0,
    this.leadFraction = 0.09,
    required this.inkColor,
    required this.accentColor,
    this.size = 26.0,
  });

  final Animation<double>? animation;
  final double progress;
  final double leadFraction;
  final Color inkColor;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BraunRoutinesIconPainter(
          animation: animation,
          staticProgress: progress,
          leadFraction: leadFraction,
          inkColor: inkColor,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _BraunRoutinesIconPainter extends CustomPainter {
  _BraunRoutinesIconPainter({
    required this.animation,
    required this.staticProgress,
    required this.leadFraction,
    required this.inkColor,
    required this.accentColor,
  }) : super(repaint: animation);

  final Animation<double>? animation;
  final double staticProgress;
  final double leadFraction;
  final Color inkColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final t = (animation?.value ?? staticProgress).clamp(0.0, 1.0);
    final activeSpan = (1.0 - leadFraction).clamp(0.2, 1.0);
    final phase = ((t - leadFraction) / activeSpan).clamp(0.0, 1.0);
    final colorT = Curves.easeOutCubic.transform(
      ((t - leadFraction * 0.6) / 0.34).clamp(0.0, 1.0),
    );

    // True 1.22x magnetic lift + subtle -6.5° Braun key tilt snapping flush.
    final pop = _tactilePopImpulse(phase);
    final tlScale = 1.0 + 0.22 * pop;
    final tlNudge = -size.shortestSide * 0.056 * pop;
    final tlTilt = (-6.5 * math.pi / 180.0) * pop;

    final side = size.shortestSide;
    final gridExtent = side * 0.81;
    final gap = side * 0.088;
    final cell = (gridExtent - gap) / 2.0;
    final originX = (size.width - gridExtent) / 2.0;
    final originY = (size.height - gridExtent) / 2.0;
    final cornerRadius = Radius.circular(cell * 0.27);

    final darkPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.fill;

    // Whisper-subtle micro-staggered settling ripple across TR, BL, BR tiles.
    final peerSpecs = [
      (offset: Offset(originX + cell + gap, originY), delay: 0.06), // TR
      (offset: Offset(originX, originY + cell + gap), delay: 0.12), // BL
      (
        offset: Offset(originX + cell + gap, originY + cell + gap),
        delay: 0.18,
      ), // BR
    ];
    for (final peer in peerSpecs) {
      final localP = ((phase - peer.delay) / 0.44).clamp(0.0, 1.0);
      final peerScale = 1.0 - 0.08 * math.sin(localP * math.pi);
      final rect = Rect.fromLTWH(peer.offset.dx, peer.offset.dy, cell, cell);
      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.scale(peerScale);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: cell, height: cell),
          cornerRadius,
        ),
        darkPaint,
      );
      canvas.restore();
    }

    // Hero top-left vermilion tile lifts, tilts slightly, and snaps back flush.
    final tlRect = Rect.fromLTWH(originX, originY, cell, cell);
    final tlPaint = Paint()
      ..color = Color.lerp(inkColor, accentColor, colorT)!
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.translate(tlRect.center.dx + tlNudge, tlRect.center.dy + tlNudge);
    canvas.rotate(tlTilt);
    canvas.scale(tlScale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: cell, height: cell),
        cornerRadius,
      ),
      tlPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BraunRoutinesIconPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.staticProgress != staticProgress ||
        oldDelegate.leadFraction != leadFraction ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.accentColor != accentColor;
  }
}

// =============================================================================
// 3. Clock Icon — Solid Dial with 360° Minute Sweep & Bold Accent Second Hand
// =============================================================================

/// Braun / Swiss analog watch icon (`Clock` tab).
class BraunClockTabIcon extends StatelessWidget {
  const BraunClockTabIcon({
    super.key,
    this.animation,
    this.progress = 0.0,
    this.leadFraction = 0.07,
    required this.inkColor,
    required this.knockoutColor,
    required this.accentColor,
    this.size = 26.0,
  });

  final Animation<double>? animation;
  final double progress;
  final double leadFraction;
  final Color inkColor;
  final Color knockoutColor;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BraunClockIconPainter(
          animation: animation,
          staticProgress: progress,
          leadFraction: leadFraction,
          inkColor: inkColor,
          knockoutColor: knockoutColor,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _BraunClockIconPainter extends CustomPainter {
  _BraunClockIconPainter({
    required this.animation,
    required this.staticProgress,
    required this.leadFraction,
    required this.inkColor,
    required this.knockoutColor,
    required this.accentColor,
  }) : super(repaint: animation);

  final Animation<double>? animation;
  final double staticProgress;
  final double leadFraction;
  final Color inkColor;
  final Color knockoutColor;
  final Color accentColor;

  static const double _hourRestRad = -5.0 * math.pi / 6.0; // 10:00
  static const double _minuteRestRad = -math.pi / 6.0; // 2:00
  static const double _secondRestRad = 3.0 * math.pi / 4.0; // 7:30

  @override
  void paint(Canvas canvas, Size size) {
    final t = (animation?.value ?? staticProgress).clamp(0.0, 1.0);
    final activeSpan = (1.0 - leadFraction).clamp(0.2, 1.0);
    final motionT = ((t - leadFraction) / activeSpan).clamp(0.0, 1.0);

    final side = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = side * 0.445;

    // 1. Solid Braun matte circular dial body.
    canvas.drawCircle(center, radius, Paint()..color = inkColor);

    // 2. Hour hand anchored near 10:00 with subtle mechanical sympathy.
    final hourSweep =
        _hourRestRad + math.sin(motionT * math.pi) * (8.0 * math.pi / 180.0);
    final handPaint = Paint()
      ..color = knockoutColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.092
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(hourSweep) * (radius * 0.48),
        center.dy + math.sin(hourSweep) * (radius * 0.48),
      ),
      handPaint,
    );

    // 3. Minute hand sweeps a full 360° clockwise revolution back to 2:00.
    final minuteEase = Curves.easeInOutCubic.transform(motionT);
    final minuteAngle = _minuteRestRad + (math.pi * 2.0) * minuteEase;
    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(minuteAngle) * (radius * 0.70),
        center.dy + math.sin(minuteAngle) * (radius * 0.70),
      ),
      handPaint,
    );

    // 4. Crisp vermilion-orange second hand appears promptly on arrival and
    // sweeps 360° clockwise to settle unmistakably at 7:30.
    final secondAlpha = Curves.easeOut.transform(
      ((t - leadFraction * 0.4) / 0.14).clamp(0.0, 1.0),
    );
    if (secondAlpha > 0.01) {
      final secondCurve = Curves.easeOutQuart.transform(motionT);
      final secondAngle = _secondRestRad + (math.pi * 2.0) * secondCurve;
      final secondLength = radius * ui.lerpDouble(0.38, 0.78, secondAlpha)!;

      canvas.drawLine(
        center,
        Offset(
          center.dx + math.cos(secondAngle) * secondLength,
          center.dy + math.sin(secondAngle) * secondLength,
        ),
        Paint()
          ..color = accentColor.withValues(alpha: secondAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = side * 0.074
          ..strokeCap = StrokeCap.round,
      );

      // Crisp accent center pivot cap.
      canvas.drawCircle(
        center,
        side * 0.068,
        Paint()..color = accentColor.withValues(alpha: secondAlpha),
      );
    } else {
      canvas.drawCircle(
        center,
        side * 0.056,
        Paint()..color = knockoutColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BraunClockIconPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.staticProgress != staticProgress ||
        oldDelegate.leadFraction != leadFraction ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.knockoutColor != knockoutColor ||
        oldDelegate.accentColor != accentColor;
  }
}

// =============================================================================
// 4. Settings Icon — CNC-Fluted Hardware Rotary Knob with Spring Overshoot
// =============================================================================

/// Braun fluted control knob icon (`Settings` tab).
///
/// Uses a smoothly sampled 18-lobe sinusoidal perimeter (`rMid + rAmp*cos(18θ)`)
/// so the knurling reads as CNC-machined Leica/Braun aluminum rather than
/// spiky sawtooth points, with a bold radial index notch rotating `~46°`
/// clockwise with spring overshoot and illuminating in the active accent.
class BraunSettingsTabIcon extends StatelessWidget {
  const BraunSettingsTabIcon({
    super.key,
    this.animation,
    this.progress = 0.0,
    this.leadFraction = 0.08,
    required this.inkColor,
    required this.knockoutColor,
    required this.accentColor,
    this.size = 26.0,
  });

  final Animation<double>? animation;
  final double progress;
  final double leadFraction;
  final Color inkColor;
  final Color knockoutColor;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BraunSettingsIconPainter(
          animation: animation,
          staticProgress: progress,
          leadFraction: leadFraction,
          inkColor: inkColor,
          knockoutColor: knockoutColor,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _BraunSettingsIconPainter extends CustomPainter {
  _BraunSettingsIconPainter({
    required this.animation,
    required this.staticProgress,
    required this.leadFraction,
    required this.inkColor,
    required this.knockoutColor,
    required this.accentColor,
  }) : super(repaint: animation);

  final Animation<double>? animation;
  final double staticProgress;
  final double leadFraction;
  final Color inkColor;
  final Color knockoutColor;
  final Color accentColor;

  static const int _fluteCount = 18;
  static const int _samples = 108;

  @override
  void paint(Canvas canvas, Size size) {
    final t = (animation?.value ?? staticProgress).clamp(0.0, 1.0);
    final activeSpan = (1.0 - leadFraction).clamp(0.2, 1.0);
    final motionT = ((t - leadFraction) / activeSpan).clamp(0.0, 1.0);
    final angleRad = _rotaryDetentAngleRad(motionT);
    // Subtle physical grip-turn swell as the aluminum knob twists past detent.
    final knobScale = 1.0 + 0.075 * math.sin(motionT * math.pi);
    final colorT = Curves.easeOutCubic.transform(
      ((motionT - 0.14) / 0.34).clamp(0.0, 1.0),
    );

    final side = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final rMid = side * 0.432;
    final rAmp = side * 0.028;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(knobScale);
    canvas.rotate(angleRad);

    // 1. Smoothly machined 18-lobe scalloped rotary knob perimeter.
    final path = Path();
    for (var i = 0; i < _samples; i++) {
      final theta = -math.pi / 2.0 + (i / _samples) * math.pi * 2.0;
      final r = rMid + rAmp * math.cos(_fluteCount * (theta + math.pi / 2.0));
      final x = math.cos(theta) * r;
      final y = math.sin(theta) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = inkColor);

    // 2. Crisp inset radial index notch (bold pill slot rotating 12:00 -> 1:30).
    final notchColor = Color.lerp(knockoutColor, accentColor, colorT)!;
    canvas.drawLine(
      Offset(0, -rMid * 0.28),
      Offset(0, -rMid * 0.78),
      Paint()
        ..color = notchColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * 0.106
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BraunSettingsIconPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.staticProgress != staticProgress ||
        oldDelegate.leadFraction != leadFraction ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.knockoutColor != knockoutColor ||
        oldDelegate.accentColor != accentColor;
  }
}

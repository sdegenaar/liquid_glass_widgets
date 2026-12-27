import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/takt_models.dart';
import '../theme/takt_theme.dart';
import '../widgets/braun_glyphs.dart';

/// Shared snapshot of the live timer engine rendered by [TaktTimerPage] and the
/// floating `GlassTabBar.bottomAccessory` capsule.
@immutable
class TaktTimerSnapshot {
  const TaktTimerSnapshot({
    required this.mode,
    required this.isRunning,
    required this.totalSeconds,
    required this.remainingSeconds,
    required this.elapsedMilliseconds,
    required this.hiitWorkSeconds,
    required this.hiitRestSeconds,
    required this.hiitRounds,
    required this.currentRound,
    required this.isRestPhase,
    required this.laps,
    this.activeRoutine,
  });

  final TaktTimerMode mode;
  final bool isRunning;
  final int totalSeconds;
  final double remainingSeconds;
  final int elapsedMilliseconds;
  final int hiitWorkSeconds;
  final int hiitRestSeconds;
  final int hiitRounds;
  final int currentRound;
  final bool isRestPhase;
  final List<Duration> laps;
  final TaktRoutine? activeRoutine;

  /// Fractional dial arc progress (`0.0 → 1.0`).
  ///
  /// For countdowns `<= 60 min`, maps remaining time directly onto the 60-tick
  /// physical Braun bezel (`15:00` aligns dead-center with `15`, `30:00` with
  /// `30`, `45:00` with `45`). Countdowns over 60 min normalize to [totalSeconds].
  double get dialProgress {
    switch (mode) {
      case TaktTimerMode.countdown:
        if (totalSeconds <= 0) return 0.0;
        final scale = totalSeconds <= 3600 ? 3600.0 : totalSeconds.toDouble();
        return (remainingSeconds / scale).clamp(0.0, 1.0);
      case TaktTimerMode.hiit:
        final phaseTotal = isRestPhase ? hiitRestSeconds : hiitWorkSeconds;
        if (phaseTotal <= 0) return 0.0;
        return (remainingSeconds / phaseTotal).clamp(0.0, 1.0);
      case TaktTimerMode.stopwatch:
        return ((elapsedMilliseconds % 60000) / 60000.0).clamp(0.0, 1.0);
    }
  }

  /// Primary formatted clock string for the dial center & live mini-bar.
  String get formattedPrimary {
    switch (mode) {
      case TaktTimerMode.countdown:
      case TaktTimerMode.hiit:
        final secs = remainingSeconds.ceil().clamp(0, 359999);
        final h = secs ~/ 3600;
        final m = (secs % 3600) ~/ 60;
        final s = secs % 60;
        if (h > 0) {
          return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
        }
        return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
      case TaktTimerMode.stopwatch:
        final totalMs = elapsedMilliseconds;
        final m = (totalMs ~/ 60000) % 100;
        final s = (totalMs ~/ 1000) % 60;
        final tenths = (totalMs % 1000) ~/ 100;
        return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.$tenths';
    }
  }

  String get phaseEyebrow {
    switch (mode) {
      case TaktTimerMode.countdown:
        return activeRoutine != null
            ? activeRoutine!.title.toUpperCase()
            : 'ROTARY TIMER';
      case TaktTimerMode.hiit:
        final label = isRestPhase ? 'RECOVERY' : 'WORK';
        return '$label · ROUND $currentRound / $hiitRounds';
      case TaktTimerMode.stopwatch:
        return laps.isEmpty ? 'STOPWATCH' : 'STOPWATCH · ${laps.length} LAPS';
    }
  }

  bool get hasActiveSession =>
      isRunning ||
      (mode == TaktTimerMode.stopwatch && elapsedMilliseconds > 0) ||
      (mode != TaktTimerMode.stopwatch &&
          remainingSeconds < totalSeconds - 0.5 &&
          remainingSeconds > 0);
}

/// Tab 1 (`Timer`): Sculptural Braun rotary timer instrument with direct
/// finger-bezel scrubbing, haptic minute detents, HIIT interval config, and
/// prominent Liquid Glass action controls.
class TaktTimerPage extends StatelessWidget {
  const TaktTimerPage({
    super.key,
    this.scrollController,
    required this.palette,
    required this.snapshot,
    required this.hapticsEnabled,
    required this.onModeChanged,
    required this.onToggleRun,
    required this.onReset,
    required this.onLapOrSkip,
    required this.onSetCountdownMinutes,
    required this.onBumpMinute,
    required this.onHiitChanged,
    required this.onClearRoutine,
  });

  final ScrollController? scrollController;

  final TaktPalette palette;
  final TaktTimerSnapshot snapshot;
  final bool hapticsEnabled;
  final ValueChanged<TaktTimerMode> onModeChanged;
  final VoidCallback onToggleRun;
  final VoidCallback onReset;
  final VoidCallback onLapOrSkip;
  final ValueChanged<int> onSetCountdownMinutes;
  final VoidCallback onBumpMinute;
  final void Function({int? workSec, int? restSec, int? rounds}) onHiitChanged;
  final VoidCallback onClearRoutine;

  static const _quickMinutes = [5, 15, 25, 45, 60];

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final selectedMinutes = (snapshot.totalSeconds / 60).round().clamp(1, 90);

    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(22, topInset + 56, 22, 136),
          sliver: SliverList.list(
            children: [
              // ── Header row (compact active routine chip when loaded) ──────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'Timer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                        letterSpacing: -0.9,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (snapshot.activeRoutine != null)
                    _CompactRoutineChip(
                      palette: palette,
                      routine: snapshot.activeRoutine!,
                      onClear: onClearRoutine,
                    )
                  else
                    Text(
                      'TAKT · 01',
                      style: palette.eyebrow(),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Mode switcher (standalone on canvas, zero glass nesting) ──
              GlassSegmentedControl(
                useOwnLayer: true,
                selectedIndex: snapshot.mode.index,
                onSegmentSelected: (i) =>
                    onModeChanged(TaktTimerMode.values[i]),
                segments: [
                  for (final m in TaktTimerMode.values)
                    GlassSegment(label: m.label),
                ],
              ),
              const SizedBox(height: 18),

              // ── Hero Braun Rotary Dial ────────────────────────────────────
              Center(
                child: _BraunRotaryDial(
                  palette: palette,
                  snapshot: snapshot,
                  hapticsEnabled: hapticsEnabled,
                  onMinutesScrubbed: onSetCountdownMinutes,
                ),
              ),
              const SizedBox(height: 22),

              // ── Primary Floating Liquid Glass Controls ────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GlassButton(
                    useOwnLayer: true,
                    size: GlassButtonSize.large,
                    label: 'Reset',
                    icon: const Icon(CupertinoIcons.arrow_counterclockwise),
                    onTap: onReset,
                  ),
                  const SizedBox(width: 16),
                  GlassButton.custom(
                    useOwnLayer: true,
                    size: GlassButtonSize.large,
                    style: GlassButtonStyle.prominent,
                    tintColor: snapshot.isRestPhase &&
                            snapshot.mode == TaktTimerMode.hiit
                        ? TaktAccents.matcha
                        : palette.accent,
                    width: 158,
                    onTap: onToggleRun,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          snapshot.isRunning
                              ? CupertinoIcons.pause_fill
                              : CupertinoIcons.play_fill,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          snapshot.isRunning ? 'Pause' : 'Start',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  GlassButton(
                    useOwnLayer: true,
                    size: GlassButtonSize.large,
                    label: snapshot.mode == TaktTimerMode.stopwatch
                        ? 'Lap'
                        : snapshot.mode == TaktTimerMode.hiit
                            ? 'Next phase'
                            : 'Add 1 minute',
                    icon: Icon(
                      snapshot.mode == TaktTimerMode.stopwatch
                          ? CupertinoIcons.flag_fill
                          : snapshot.mode == TaktTimerMode.hiit
                              ? CupertinoIcons.forward_end_fill
                              : CupertinoIcons.plus,
                    ),
                    onTap: snapshot.mode == TaktTimerMode.countdown
                        ? onBumpMinute
                        : onLapOrSkip,
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // ── Contextual bottom panel ───────────────────────────────────
              switch (snapshot.mode) {
                TaktTimerMode.countdown => _CountdownBottomPanel(
                    palette: palette,
                    presets: _quickMinutes,
                    selectedMinutes: selectedMinutes,
                    onSelect: onSetCountdownMinutes,
                    cues: snapshot.activeRoutine?.cues ?? const [],
                  ),
                TaktTimerMode.hiit => _HiitConfigPanel(
                    palette: palette,
                    snapshot: snapshot,
                    onHiitChanged: onHiitChanged,
                  ),
                TaktTimerMode.stopwatch => _StopwatchLapsPanel(
                    palette: palette,
                    laps: snapshot.laps,
                  ),
              },
            ],
          ),
        ),
      ],
    );
  }
}

/// Compact inline routine pill tucked neatly into the `Timer` header row when
/// a routine is loaded — zero bulky stacked banners above the rotary dial.
class _CompactRoutineChip extends StatelessWidget {
  const _CompactRoutineChip({
    required this.palette,
    required this.routine,
    required this.onClear,
  });

  final TaktPalette palette;
  final TaktRoutine routine;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final fill = routine.tone.fill(palette.isDark);
    final glyphColor = routine.tone.glyph(palette.isDark);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: glyphColor.withValues(alpha: palette.isDark ? 0.28 : 0.14),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BraunRoutineGlyph(
            kind: routine.glyph,
            color: glyphColor,
            size: 16,
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              routine.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.ink,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            container: true,
            excludeSemantics: true,
            label: 'Clear ${routine.title}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 17,
                  color: palette.secondaryInk,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Braun rotary bezel dial. In Countdown mode (when paused), users
/// can drag anywhere around the ring to set minutes (`1..60`) with crisp
/// haptic detents.
class _BraunRotaryDial extends StatefulWidget {
  const _BraunRotaryDial({
    required this.palette,
    required this.snapshot,
    required this.hapticsEnabled,
    required this.onMinutesScrubbed,
  });

  final TaktPalette palette;
  final TaktTimerSnapshot snapshot;
  final bool hapticsEnabled;
  final ValueChanged<int> onMinutesScrubbed;

  @override
  State<_BraunRotaryDial> createState() => _BraunRotaryDialState();
}

class _BraunRotaryDialState extends State<_BraunRotaryDial> {
  static const double _dialSize = 272.0;
  int? _lastScrubMinute;
  bool _scrubbing = false;

  bool get _canScrub =>
      widget.snapshot.mode == TaktTimerMode.countdown &&
      !widget.snapshot.isRunning;

  void _handlePointer(Offset localPosition) {
    if (!_canScrub) return;
    const center = Offset(_dialSize / 2, _dialSize / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    // Ignore accidental center taps.
    if (math.sqrt(dx * dx + dy * dy) < 38) return;

    var angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    final minutes = ((angle / (math.pi * 2)) * 60).round().clamp(1, 60);
    if (minutes != _lastScrubMinute) {
      _lastScrubMinute = minutes;
      if (widget.hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      widget.onMinutesScrubbed(minutes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.snapshot.isRestPhase &&
            widget.snapshot.mode == TaktTimerMode.hiit
        ? TaktAccents.matcha
        : widget.palette.accent;

    return GestureDetector(
      onPanStart: _canScrub
          ? (d) {
              setState(() => _scrubbing = true);
              _handlePointer(d.localPosition);
            }
          : null,
      onPanUpdate: _canScrub ? (d) => _handlePointer(d.localPosition) : null,
      onPanEnd: _canScrub
          ? (_) {
              setState(() => _scrubbing = false);
              _lastScrubMinute = null;
            }
          : null,
      child: SizedBox(
        width: _dialSize,
        height: _dialSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size.square(_dialSize),
              painter: _BraunRotaryDialPainter(
                palette: widget.palette,
                accent: accent,
                progress: widget.snapshot.dialProgress,
                isScrubbing: _scrubbing,
                isRunning: widget.snapshot.isRunning,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.snapshot.phaseEyebrow,
                  style: widget.palette.eyebrow(
                    color: widget.snapshot.isRunning
                        ? accent
                        : widget.palette.secondaryInk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.snapshot.formattedPrimary,
                  style: widget.palette.tabular(
                    fontSize: 46,
                    fontWeight: FontWeight.w300,
                    letterSpacing: -2.0,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _canScrub
                      ? (_scrubbing ? 'RELEASE TO SET' : 'DRAG DIAL TO SET')
                      : widget.snapshot.isRunning
                          ? 'LIVE INSTRUMENT'
                          : 'READY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.0,
                    color: widget.palette.mutedInk,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BraunRotaryDialPainter extends CustomPainter {
  const _BraunRotaryDialPainter({
    required this.palette,
    required this.accent,
    required this.progress,
    required this.isScrubbing,
    required this.isRunning,
  });

  final TaktPalette palette;
  final Color accent;
  final double progress;
  final bool isScrubbing;
  final bool isRunning;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.shortestSide * 0.485;
    final trackR = size.shortestSide * 0.405;

    // 1. Machined recessed instrument face with subtle studio elevation shadow.
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = CupertinoColors.black.withValues(
          alpha: palette.isDark ? 0.38 : 0.06,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    final bodyPaint = Paint()..color = palette.surface;
    canvas.drawCircle(center, outerR, bodyPaint);

    final rimPaint = Paint()
      ..color = palette.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    canvas.drawCircle(center, outerR, rimPaint);

    // Subtle 60 / 15 / 30 / 45 Braun bezel numerals inside the tick ring.
    const quarterLabels = ['60', '15', '30', '45'];
    for (var q = 0; q < 4; q++) {
      final angle = -math.pi / 2 + q * (math.pi / 2);
      final labelR = trackR - 17;
      final tp = TextPainter(
        text: TextSpan(
          text: quarterLabels[q],
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: palette.mutedInk.withValues(alpha: 0.72),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          center.dx + math.cos(angle) * labelR - tp.width / 2,
          center.dy + math.sin(angle) * labelR - tp.height / 2,
        ),
      );
    }

    // 2. 60 precision Braun radial ticks around the outer chapter ring.
    for (var i = 0; i < 60; i++) {
      final isQuarter = i % 15 == 0;
      final isMajor = i % 5 == 0;
      final angle = -math.pi / 2 + (i / 60.0) * math.pi * 2;
      final tickOuter = outerR - 8;
      final tickInner = tickOuter - (isQuarter ? 12 : (isMajor ? 8 : 4.5));
      final p1 = Offset(
        center.dx + math.cos(angle) * tickInner,
        center.dy + math.sin(angle) * tickInner,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * tickOuter,
        center.dy + math.sin(angle) * tickOuter,
      );
      final isElapsed = (i / 60.0) <= progress + 0.001 && progress > 0.001;
      final tickPaint = Paint()
        ..color = isElapsed
            ? accent.withValues(alpha: isQuarter ? 0.95 : 0.65)
            : (isMajor
                ? palette.ink.withValues(alpha: 0.45)
                : palette.mutedInk.withValues(alpha: 0.42))
        ..strokeWidth = isQuarter ? 2.0 : (isMajor ? 1.4 : 0.9)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3. Recessed circular progress track.
    final trackRect = Rect.fromCircle(center: center, radius: trackR);
    canvas.drawCircle(
      center,
      trackR,
      Paint()
        ..color = palette.recessed
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5,
    );

    // 4. Sweeping Braun vermilion-orange arc.
    final sweep = (progress.clamp(0.0, 1.0)) * math.pi * 2;
    if (sweep > 0.004) {
      canvas.drawArc(
        trackRect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = isScrubbing ? 7.8 : 6.5
          ..strokeCap = StrokeCap.round,
      );

      // Tactile indicator bead at arc tip.
      final tipAngle = -math.pi / 2 + sweep;
      final tipCenter = Offset(
        center.dx + math.cos(tipAngle) * trackR,
        center.dy + math.sin(tipAngle) * trackR,
      );
      canvas.drawCircle(
        tipCenter,
        isScrubbing ? 8.5 : 6.0,
        Paint()..color = palette.surface,
      );
      canvas.drawCircle(
        tipCenter,
        isScrubbing ? 5.8 : 4.2,
        Paint()..color = accent,
      );
    }

    // 5. Subtle 12 o'clock origin dot.
    canvas.drawCircle(
      Offset(center.dx, center.dy - trackR),
      2.2,
      Paint()..color = palette.ink.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(covariant _BraunRotaryDialPainter oldDelegate) {
    return oldDelegate.palette != palette ||
        oldDelegate.accent != accent ||
        oldDelegate.progress != progress ||
        oldDelegate.isScrubbing != isScrubbing ||
        oldDelegate.isRunning != isRunning;
  }
}

class _CountdownBottomPanel extends StatelessWidget {
  const _CountdownBottomPanel({
    required this.palette,
    required this.presets,
    required this.selectedMinutes,
    required this.onSelect,
    required this.cues,
  });

  final TaktPalette palette;
  final List<int> presets;
  final int selectedMinutes;
  final ValueChanged<int> onSelect;
  final List<String> cues;

  @override
  Widget build(BuildContext context) {
    // When a structured routine with blocks is active, show its Session Blocks
    // cleanly in place of Quick Detents so the entire Timer instrument fits
    // without awkward vertical stacking or scrolling.
    if (cues.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SESSION BLOCKS', style: palette.eyebrow()),
          const SizedBox(height: 10),
          GlassGroupedSection(
            surfaceStyle: GlassSurfaceStyle.solid,
            margin: EdgeInsets.zero,
            children: [
              for (var i = 0; i < cues.length; i++)
                GlassListTile(
                  leading: Text(
                    '0${i + 1}',
                    style: palette.tabular(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                  ),
                  title: Text(cues[i]),
                ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('QUICK DETENTS', style: palette.eyebrow()),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < presets.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _PresetDetentButton(
                  palette: palette,
                  minutes: presets[i],
                  selected: selectedMinutes == presets[i],
                  onTap: () => onSelect(presets[i]),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _PresetDetentButton extends StatelessWidget {
  const _PresetDetentButton({
    required this.palette,
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final TaktPalette palette;
  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: selected ? palette.ink : palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? palette.ink : palette.hairline,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$minutes',
              style: palette.tabular(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: selected ? palette.knockout : palette.ink,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'min',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: selected
                    ? palette.knockout.withValues(alpha: 0.72)
                    : palette.secondaryInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HiitConfigPanel extends StatelessWidget {
  const _HiitConfigPanel({
    required this.palette,
    required this.snapshot,
    required this.onHiitChanged,
  });

  final TaktPalette palette;
  final TaktTimerSnapshot snapshot;
  final void Function({int? workSec, int? restSec, int? rounds}) onHiitChanged;

  @override
  Widget build(BuildContext context) {
    return GlassGroupedSection(
      surfaceStyle: GlassSurfaceStyle.solid,
      margin: EdgeInsets.zero,
      header: Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text('INTERVAL STRUCTURE', style: palette.eyebrow()),
      ),
      children: [
        GlassListTile(
          title: const Text('Work Interval'),
          subtitle: Text('${snapshot.hiitWorkSeconds} seconds'),
          trailing: GlassStepper(
            value: snapshot.hiitWorkSeconds.toDouble(),
            min: 10,
            max: 180,
            step: 5,
            onChanged: (v) => onHiitChanged(workSec: v.round()),
          ),
        ),
        GlassListTile(
          title: const Text('Recovery'),
          subtitle: Text('${snapshot.hiitRestSeconds} seconds'),
          trailing: GlassStepper(
            value: snapshot.hiitRestSeconds.toDouble(),
            min: 5,
            max: 120,
            step: 5,
            onChanged: (v) => onHiitChanged(restSec: v.round()),
          ),
        ),
        GlassListTile(
          title: const Text('Rounds'),
          subtitle: Text('${snapshot.hiitRounds} sets'),
          trailing: GlassStepper(
            value: snapshot.hiitRounds.toDouble(),
            min: 1,
            max: 30,
            step: 1,
            onChanged: (v) => onHiitChanged(rounds: v.round()),
          ),
        ),
      ],
    );
  }
}

class _StopwatchLapsPanel extends StatelessWidget {
  const _StopwatchLapsPanel({
    required this.palette,
    required this.laps,
  });

  final TaktPalette palette;
  final List<Duration> laps;

  static String _formatLap(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final cs = ((d.inMilliseconds % 1000) ~/ 10).toString().padLeft(2, '0');
    return '$m:$s.$cs';
  }

  @override
  Widget build(BuildContext context) {
    if (laps.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.hairline),
        ),
        child: Row(
          children: [
            Icon(CupertinoIcons.flag, size: 18, color: palette.mutedInk),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Press Start and tap the flag button to capture split laps.',
                style: TextStyle(fontSize: 14, color: palette.secondaryInk),
              ),
            ),
          ],
        ),
      );
    }

    return GlassGroupedSection(
      surfaceStyle: GlassSurfaceStyle.solid,
      margin: EdgeInsets.zero,
      header: Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text('SPLIT LAPS', style: palette.eyebrow()),
      ),
      children: [
        for (var i = laps.length - 1; i >= 0; i--)
          GlassListTile(
            title: Text('Lap ${i + 1}'),
            trailing: Text(
              _formatLap(laps[i]),
              style: palette.tabular(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

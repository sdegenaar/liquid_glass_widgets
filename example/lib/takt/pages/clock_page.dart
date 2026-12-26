import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/takt_models.dart';
import '../theme/takt_theme.dart';

/// Tab 3 (`Clock`): Sculptural Braun BN0032 / AB 1–inspired analog desk & gym
/// wall clock driven smoothly at 120 Hz, responding live to Settings'
/// [TaktSecondHandStyle] (`sweep` · `tick` · `hidden`) and accent swatch.
class TaktClockPage extends StatefulWidget {
  const TaktClockPage({
    super.key,
    this.scrollController,
    required this.palette,
    required this.secondHandStyle,
    required this.dialStyle,
    required this.onDialStyleChanged,
  });

  final ScrollController? scrollController;

  final TaktPalette palette;
  final TaktSecondHandStyle secondHandStyle;
  final TaktClockDialStyle dialStyle;
  final ValueChanged<TaktClockDialStyle> onDialStyleChanged;

  @override
  State<TaktClockPage> createState() => _TaktClockPageState();
}

class _TaktClockPageState extends State<TaktClockPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<DateTime> _now = ValueNotifier<DateTime>(DateTime.now());

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      _now.value = DateTime.now();
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _now.dispose();
    super.dispose();
  }

  static const _weekdays = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];
  static const _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  static String _format24(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final s = t.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final p = widget.palette;

    return CustomScrollView(
      controller: widget.scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(22, topInset + 56, 22, 136),
          sliver: SliverList.list(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      'Clock',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                        letterSpacing: -0.9,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.secondHandStyle.label.toUpperCase(),
                    style: p.eyebrow(color: p.accent),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ── Dial style segmented control ──────────────────────────────
              GlassSegmentedControl(
                useOwnLayer: true,
                selectedIndex: widget.dialStyle.index,
                onSegmentSelected: (i) =>
                    widget.onDialStyleChanged(TaktClockDialStyle.values[i]),
                segments: [
                  for (final d in TaktClockDialStyle.values)
                    GlassSegment(label: d.label),
                ],
              ),
              const SizedBox(height: 28),

              // ── Hero Braun Analog Clock Face ──────────────────────────────
              Center(
                child: SizedBox(
                  width: 286,
                  height: 286,
                  child: CustomPaint(
                    painter: BraunAnalogClockPainter(
                      timeListenable: _now,
                      palette: p,
                      secondHandStyle: widget.secondHandStyle,
                      dialStyle: widget.dialStyle,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Digital precision readout + date ──────────────────────────
              ValueListenableBuilder<DateTime>(
                valueListenable: _now,
                builder: (context, t, _) {
                  final dateLabel =
                      '${_weekdays[t.weekday - 1]} · ${t.day.toString().padLeft(2, '0')} ${_months[t.month - 1]} ${t.year}';
                  return Column(
                    children: [
                      Text(
                        _format24(t),
                        style: p.tabular(
                          fontSize: 34,
                          fontWeight: FontWeight.w300,
                          letterSpacing: -1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(dateLabel, style: p.eyebrow()),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),

              // ── Studio World Reference Strip ──────────────────────────────
              Text('DESIGN STUDIOS', style: p.eyebrow()),
              const SizedBox(height: 10),
              ValueListenableBuilder<DateTime>(
                valueListenable: _now,
                builder: (context, t, _) {
                  final utc = t.toUtc();
                  return Row(
                    children: [
                      for (var i = 0;
                          i < TaktWorldCity.studios.length;
                          i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _StudioTimeTile(
                            palette: p,
                            studio: TaktWorldCity.studios[i],
                            time: utc.add(
                              Duration(
                                hours: TaktWorldCity.studios[i].utcOffsetHours,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StudioTimeTile extends StatelessWidget {
  const _StudioTimeTile({
    required this.palette,
    required this.studio,
    required this.time,
  });

  final TaktPalette palette;
  final TaktWorldCity studio;
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    final isDay = time.hour >= 7 && time.hour < 19;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(studio.code, style: palette.eyebrow()),
              const Spacer(),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDay ? palette.accent : palette.mutedInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$hh:$mm',
            style: palette.tabular(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            studio.city,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: palette.secondaryInk),
          ),
        ],
      ),
    );
  }
}

/// Sculptural 120 Hz Braun analog clock [CustomPainter].
class BraunAnalogClockPainter extends CustomPainter {
  BraunAnalogClockPainter({
    required this.timeListenable,
    required this.palette,
    required this.secondHandStyle,
    required this.dialStyle,
  }) : super(repaint: timeListenable);

  final ValueNotifier<DateTime> timeListenable;
  final TaktPalette palette;
  final TaktSecondHandStyle secondHandStyle;
  final TaktClockDialStyle dialStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final now = timeListenable.value;
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.485;

    // 1. Machined matte bezel, recessed inner ring & face.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = CupertinoColors.black.withValues(
          alpha: palette.isDark ? 0.38 : 0.06,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawCircle(center, r, Paint()..color = palette.surface);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = palette.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      center,
      r - 6,
      Paint()
        ..color = palette.hairline.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );

    // 2. Minute & hour index marks.
    for (var i = 0; i < 60; i++) {
      final isHour = i % 5 == 0;
      if (dialStyle == TaktClockDialStyle.minimal && !isHour) continue;
      final angle = -math.pi / 2 + (i / 60.0) * math.pi * 2;
      final outer = r - 11;
      final inner = outer - (isHour ? 11 : 5);
      canvas.drawLine(
        Offset(center.dx + math.cos(angle) * inner,
            center.dy + math.sin(angle) * inner),
        Offset(center.dx + math.cos(angle) * outer,
            center.dy + math.sin(angle) * outer),
        Paint()
          ..color =
              isHour ? palette.ink : palette.mutedInk.withValues(alpha: 0.55)
          ..strokeWidth = isHour ? 2.1 : 1.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Dial numerals for Classic 12 & Chronograph modes.
    if (dialStyle == TaktClockDialStyle.classic12) {
      for (var h = 1; h <= 12; h++) {
        final angle = -math.pi / 2 + (h / 12.0) * math.pi * 2;
        final labelR = r - 36;
        final isQuarter = h % 3 == 0;
        _drawDialLabel(
          canvas,
          '$h',
          Offset(
            center.dx + math.cos(angle) * labelR,
            center.dy + math.sin(angle) * labelR,
          ),
          fontSize: isQuarter ? 17 : 13.5,
          weight: isQuarter ? FontWeight.w600 : FontWeight.w400,
          color: isQuarter ? palette.ink : palette.secondaryInk,
        );
      }
    } else if (dialStyle == TaktClockDialStyle.chronograph) {
      for (var m = 5; m <= 60; m += 5) {
        final angle = -math.pi / 2 + (m / 60.0) * math.pi * 2;
        final labelR = r - 35;
        final isQuarter = m % 15 == 0;
        _drawDialLabel(
          canvas,
          m.toString().padLeft(2, '0'),
          Offset(
            center.dx + math.cos(angle) * labelR,
            center.dy + math.sin(angle) * labelR,
          ),
          fontSize: isQuarter ? 14 : 11,
          weight: isQuarter ? FontWeight.w600 : FontWeight.w400,
          color: isQuarter ? palette.ink : palette.mutedInk,
        );
      }
      // Recessed subtle chronograph sub-ring at 6 o'clock.
      final subCenter = Offset(center.dx, center.dy + r * 0.34);
      canvas.drawCircle(
        subCenter,
        r * 0.17,
        Paint()
          ..color = palette.hairline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      final dayProgress = (now.hour * 60 + now.minute) / 1440.0;
      final subAngle = -math.pi / 2 + dayProgress * math.pi * 2;
      canvas.drawLine(
        subCenter,
        Offset(
          subCenter.dx + math.cos(subAngle) * (r * 0.12),
          subCenter.dy + math.sin(subAngle) * (r * 0.12),
        ),
        Paint()
          ..color = palette.accent
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // Subtle "TAKT" Braun wordmark below 12 o'clock.
    _drawDialLabel(
      canvas,
      'TAKT',
      Offset(center.dx, center.dy - r * 0.34),
      fontSize: 10.5,
      weight: FontWeight.w700,
      color: palette.secondaryInk,
      letterSpacing: 2.2,
    );

    // 4. Hour & minute hand angles.
    final exactSeconds = now.second + now.millisecond / 1000.0;
    final exactMinutes = now.minute + exactSeconds / 60.0;
    final exactHours = (now.hour % 12) + exactMinutes / 60.0;

    final hourAngle = -math.pi / 2 + (exactHours / 12.0) * math.pi * 2;
    final minuteAngle = -math.pi / 2 + (exactMinutes / 60.0) * math.pi * 2;

    // Hour hand + crisp Braun luminous tip detail.
    final hourTip = Offset(
      center.dx + math.cos(hourAngle) * (r * 0.50),
      center.dy + math.sin(hourAngle) * (r * 0.50),
    );
    canvas.drawLine(
      center,
      hourTip,
      Paint()
        ..color = palette.ink
        ..strokeWidth = 5.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(
        center.dx + math.cos(hourAngle) * (r * 0.36),
        center.dy + math.sin(hourAngle) * (r * 0.36),
      ),
      Offset(
        center.dx + math.cos(hourAngle) * (r * 0.46),
        center.dy + math.sin(hourAngle) * (r * 0.46),
      ),
      Paint()
        ..color = palette.surface.withValues(alpha: 0.75)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Minute hand + crisp Braun luminous tip detail.
    final minuteTip = Offset(
      center.dx + math.cos(minuteAngle) * (r * 0.74),
      center.dy + math.sin(minuteAngle) * (r * 0.74),
    );
    canvas.drawLine(
      center,
      minuteTip,
      Paint()
        ..color = palette.ink
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(
        center.dx + math.cos(minuteAngle) * (r * 0.58),
        center.dy + math.sin(minuteAngle) * (r * 0.58),
      ),
      Offset(
        center.dx + math.cos(minuteAngle) * (r * 0.70),
        center.dy + math.sin(minuteAngle) * (r * 0.70),
      ),
      Paint()
        ..color = palette.surface.withValues(alpha: 0.75)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );

    // 5. Iconic Braun accent second hand (sweep / tick with micro-rebound / hidden).
    if (secondHandStyle != TaktSecondHandStyle.hidden) {
      final double displaySec;
      if (secondHandStyle == TaktSecondHandStyle.sweep) {
        displaySec = exactSeconds;
      } else {
        // Authentic 1 Hz quartz step with crisp 95 ms damped-spring tick!
        final frac = (now.millisecond / 1000.0).clamp(0.0, 1.0);
        if (frac < 0.095) {
          final u = frac / 0.095;
          final bounce =
              math.sin(u * math.pi * 1.4) * math.exp(-4.0 * u) * 0.16;
          displaySec = now.second + bounce;
        } else {
          displaySec = now.second.toDouble();
        }
      }

      final secondAngle = -math.pi / 2 + (displaySec / 60.0) * math.pi * 2;
      final tail = Offset(
        center.dx - math.cos(secondAngle) * (r * 0.18),
        center.dy - math.sin(secondAngle) * (r * 0.18),
      );
      final tip = Offset(
        center.dx + math.cos(secondAngle) * (r * 0.80),
        center.dy + math.sin(secondAngle) * (r * 0.80),
      );
      canvas.drawLine(
        tail,
        tip,
        Paint()
          ..color = palette.accent
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(center, 4.6, Paint()..color = palette.accent);
      canvas.drawCircle(center, 1.8, Paint()..color = palette.surface);
    } else {
      canvas.drawCircle(center, 4.5, Paint()..color = palette.ink);
    }
  }

  void _drawDialLabel(
    Canvas canvas,
    String text,
    Offset center, {
    required double fontSize,
    required FontWeight weight,
    required Color color,
    double letterSpacing = 0.0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant BraunAnalogClockPainter oldDelegate) {
    return oldDelegate.palette != palette ||
        oldDelegate.secondHandStyle != secondHandStyle ||
        oldDelegate.dialStyle != dialStyle;
  }
}

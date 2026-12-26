import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/takt_models.dart';
import '../theme/takt_theme.dart';

/// Tab 4 (`Settings`): Mirrors the Dieter Rams preferences view peeking behind
/// the floating tab bar in the reference clip — Accent swatch palette dots,
/// Light/Dark Appearance switcher, `Clock · second hand` selector, tactile
/// haptics, Slow-Mo showcase toggle, and a sculptural curved `12` Braun dial
/// crown peeking right beneath the floating glass capsule.
class TaktSettingsPage extends StatelessWidget {
  const TaktSettingsPage({
    super.key,
    this.scrollController,
    required this.palette,
    required this.brightness,
    required this.accent,
    required this.secondHandStyle,
    required this.hapticsEnabled,
    required this.slowMoIcons,
    required this.showcaseTourRunning,
    required this.onBrightnessChanged,
    required this.onAccentChanged,
    required this.onSecondHandChanged,
    required this.onHapticsChanged,
    required this.onSlowMoChanged,
    required this.onToggleShowcaseTour,
  });

  final ScrollController? scrollController;

  final TaktPalette palette;
  final Brightness brightness;
  final Color accent;
  final TaktSecondHandStyle secondHandStyle;
  final bool hapticsEnabled;
  final bool slowMoIcons;
  final bool showcaseTourRunning;
  final ValueChanged<Brightness> onBrightnessChanged;
  final ValueChanged<Color> onAccentChanged;
  final ValueChanged<TaktSecondHandStyle> onSecondHandChanged;
  final ValueChanged<bool> onHapticsChanged;
  final ValueChanged<bool> onSlowMoChanged;
  final VoidCallback onToggleShowcaseTour;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(22, topInset + 56, 22, 130),
          sliver: SliverList.list(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      'Settings',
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
                  Text(
                    TaktAccents.nameOf(accent).toUpperCase(),
                    style: palette.eyebrow(color: accent),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ── Accent Swatch Dots (top colour row visible in clip) ───────
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: palette.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('INSTRUMENT ACCENT', style: palette.eyebrow()),
                    const SizedBox(height: 4),
                    GlassPalettePicker<Color>(
                      style: GlassPaletteStyle.palette,
                      value: accent,
                      onChanged: onAccentChanged,
                      options: TaktAccents.swatches,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ── Appearance (Alabaster Light ↔ Matte Braun Dark) ──────────
              Text('APPEARANCE', style: palette.eyebrow()),
              const SizedBox(height: 8),
              GlassSegmentedControl(
                useOwnLayer: true,
                selectedIndex: brightness == Brightness.light ? 0 : 1,
                onSegmentSelected: (i) => onBrightnessChanged(
                  i == 0 ? Brightness.light : Brightness.dark,
                ),
                segments: const [
                  GlassSegment(label: 'Alabaster Light'),
                  GlassSegment(label: 'Matte Dark'),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Turns Takt between Dieter Rams alabaster light and matte graphite dark finishes.',
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.secondaryInk,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // ── Clock · Second Hand (matches the clip's exact setting row) ─
              Row(
                children: [
                  Text('CLOCK · SECOND HAND', style: palette.eyebrow()),
                  const Spacer(),
                  Text(
                    secondHandStyle.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GlassSegmentedControl(
                useOwnLayer: true,
                selectedIndex: secondHandStyle.index,
                onSegmentSelected: (i) =>
                    onSecondHandChanged(TaktSecondHandStyle.values[i]),
                segments: [
                  for (final s in TaktSecondHandStyle.values)
                    GlassSegment(label: s.label),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  secondHandStyle.description,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.secondaryInk,
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // ── Instrument & Showcase Controls (laser-aligned Swiss grid) ─
              Text('MICRO-INTERACTIONS', style: palette.eyebrow()),
              const SizedBox(height: 8),
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                margin: EdgeInsets.zero,
                children: [
                  GlassListTile(
                    leading: Icon(
                      CupertinoIcons.hand_draw,
                      color: palette.ink,
                      size: 20,
                    ),
                    title: const Text('Tactile Haptics'),
                    subtitle: const Text('Dial detents & tab feedback'),
                    trailing: GlassSwitch(
                      value: hapticsEnabled,
                      activeColor: accent,
                      onChanged: onHapticsChanged,
                    ),
                  ),
                  GlassListTile(
                    leading: Icon(
                      CupertinoIcons.slowmo,
                      color: palette.ink,
                      size: 20,
                    ),
                    title: const Text('Slow-Mo Icons (0.38×)'),
                    subtitle: const Text('Inspect every sweep & overshoot'),
                    trailing: GlassSwitch(
                      value: slowMoIcons,
                      activeColor: accent,
                      onChanged: onSlowMoChanged,
                    ),
                  ),
                  GlassListTile(
                    leading: Icon(
                      showcaseTourRunning
                          ? CupertinoIcons.stop_circle_fill
                          : CupertinoIcons.play_circle_fill,
                      color: accent,
                      size: 22,
                    ),
                    title: Text(
                      showcaseTourRunning
                          ? 'Stop Tab Showcase'
                          : 'Play Tab Bar Showcase',
                    ),
                    subtitle: const Text('Auto-cycle all 4 tabs'),
                    trailing: GlassListTile.chevron,
                    onTap: onToggleShowcaseTour,
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // ── Sculptural circular Braun `12` dial crown peeking cleanly
              //    behind and beneath the floating Liquid Glass tab bar! ────
              _ClockDialPreviewWatermark(
                palette: palette,
                secondHandStyle: secondHandStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClockDialPreviewWatermark extends StatelessWidget {
  const _ClockDialPreviewWatermark({
    required this.palette,
    required this.secondHandStyle,
  });

  final TaktPalette palette;
  final TaktSecondHandStyle secondHandStyle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 158,
      child: ClipRect(
        child: CustomPaint(
          painter: _BraunDialCrownPainter(
            palette: palette,
            secondHandStyle: secondHandStyle,
          ),
          child: Align(
            alignment: const Alignment(0, 0.28),
            child: Text(
              '12',
              style: palette.tabular(
                fontSize: 82,
                fontWeight: FontWeight.w300,
                color: palette.ghostInk,
                letterSpacing: -3.5,
                height: 0.95,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the top architectural dome of a giant circular Braun wall dial so
/// the curved perimeter ticks, vermilion 12 o'clock needle, and oversized `12`
/// refract cleanly through the floating frosted tab bar below.
class _BraunDialCrownPainter extends CustomPainter {
  const _BraunDialCrownPainter({
    required this.palette,
    required this.secondHandStyle,
  });

  final TaktPalette palette;
  final TaktSecondHandStyle secondHandStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.72;
    final center = Offset(size.width / 2, r + 6);

    // Sculpted circular dial surface dome.
    canvas.drawCircle(center, r, Paint()..color = palette.surface);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = palette.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Subtle precision radial ticks across the visible upper arc (-26°..+26°).
    for (var i = -5; i <= 5; i++) {
      final isTwelve = i == 0;
      final isHour = i % 5 == 0;
      final angle = -math.pi / 2 + i * (6.0 * math.pi / 180.0);
      final outer = r - 10;
      final inner = outer - (isTwelve ? 18 : (isHour ? 14 : 7));
      canvas.drawLine(
        Offset(
          center.dx + math.cos(angle) * inner,
          center.dy + math.sin(angle) * inner,
        ),
        Offset(
          center.dx + math.cos(angle) * outer,
          center.dy + math.sin(angle) * outer,
        ),
        Paint()
          ..color = isTwelve
              ? (secondHandStyle == TaktSecondHandStyle.hidden
                  ? palette.ink
                  : palette.accent)
              : (isHour
                  ? palette.ink.withValues(alpha: 0.45)
                  : palette.mutedInk.withValues(alpha: 0.45))
          ..strokeWidth = isTwelve ? 2.6 : (isHour ? 1.8 : 1.1)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BraunDialCrownPainter oldDelegate) =>
      oldDelegate.palette != palette ||
      oldDelegate.secondHandStyle != secondHandStyle;
}

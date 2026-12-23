import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../src/renderer/liquid_glass_renderer.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../overlays/glass_popover.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_focus_region.dart';
import '../shared/glass_solid_surface.dart';

/// A circular iOS 27 colour well swatch trigger matching UIKit's `UIColorWell`
/// and SwiftUI's `ColorPicker` indicator.
///
/// Renders the calibrated iOS 27 chromatic rainbow ring (`28 × 28 pt` visual
/// diameter with `3 pt` conic spectrum stroke, `2 pt` neutral gap, and `18 pt`
/// inner colour swatch that composites translucent colours smoothly over the
/// surface, matching native `UIColorWell`), optionally housed in a circular
/// Liquid Glass platter (`44 × 44 pt` default) for toolbars and floating
/// controls.
///
/// Automatically adapts to [InheritedGlassSurfaceStyle]:
/// - Under [GlassSurfaceStyle.glass] (default standalone / toolbar): wraps the
///   chromatic well in a circular [AdaptiveGlass] (`LiquidOval`) platter.
/// - Under [GlassSurfaceStyle.solid] (e.g. inside `GlassGroupedSection(surfaceStyle: .solid)`
///   or `GlassContainer.card(surfaceStyle: .solid)`): renders the bare native
///   `28 pt` chromatic ring inside a `44 × 44 pt` hit target with zero shader
///   passes.
///
/// ## Pairing with an Arrowed `GlassPopover`
///
/// Pass [popoverBuilder] to automatically present an arrowed
/// `GlassPopover(showArrow: true)` anchored to the well (for example, hosting a
/// `GlassPalettePicker(style: GlassPaletteStyle.palette, wrap: true)`):
///
/// ```dart
/// GlassColorWell(
///   color: _accentColor,
///   popoverBuilder: (context, close) => Padding(
///     padding: const EdgeInsets.all(12),
///     child: GlassPalettePicker<Color>(
///       style: GlassPaletteStyle.palette,
///       wrap: true,
///       crossAxisCount: 5,
///       value: _accentColor,
///       onChanged: (c) {
///         setState(() => _accentColor = c);
///         close();
///       },
///       options: swatches,
///     ),
///   ),
/// )
/// ```
///
/// Alternatively, pass [onPressed] to trigger a custom picker sheet or dialog.
class GlassColorWell extends StatefulWidget {
  /// Creates an iOS 27 circular colour well trigger.
  const GlassColorWell({
    super.key,
    required this.color,
    this.onPressed,
    this.popoverBuilder,
    this.popoverController,
    this.arrowEdge,
    this.popoverWidth = 260.0,
    this.popoverHeight,
    this.autoAdjustToScreen = true,
    this.supportsAlpha = true,
    this.showAlphaCheckerboard = false,
    this.size = 28.0,
    this.platterSize = 44.0,
    this.showGlassPlatter,
    this.surfaceStyle,
    this.quality,
    this.settings,
    this.enabled = true,
    this.enableHaptics = true,
    this.semanticLabel,
    this.onPopoverOpen,
    this.onPopoverClose,
  })  : assert(size > 0, 'size must be positive'),
        assert(platterSize >= size, 'platterSize must be >= size');

  /// Currently selected colour displayed in the centre swatch disc.
  final Color color;

  /// Custom tap handler. If [popoverBuilder] is also provided, tapping toggles
  /// the arrowed popover and invokes [onPressed].
  final VoidCallback? onPressed;

  /// Optional builder for an arrowed `GlassPopover(showArrow: true)` anchored
  /// directly to this colour well.
  final Widget Function(BuildContext context, VoidCallback close)?
      popoverBuilder;

  /// Optional external controller for the anchored [GlassPopover] when
  /// [popoverBuilder] is provided.
  final GlassPopoverController? popoverController;

  /// Preferred arrow edge for the anchored [GlassPopover]. When `null`,
  /// `GlassPopover` auto-places `above → below → right → left`.
  final GlassPopoverArrowEdge? arrowEdge;

  /// Width of the anchored [GlassPopover] in logical pixels. Defaults to `260`.
  final double popoverWidth;

  /// Optional fixed height for the anchored [GlassPopover].
  final double? popoverHeight;

  /// Whether the anchored [GlassPopover] automatically flips/clamps to stay
  /// within the safe viewport. Defaults to `true`.
  final bool autoAdjustToScreen;

  /// Whether translucent colours (`color.a < 1.0`) preserve their alpha inside
  /// the inner swatch disc and semantics value. Defaults to `true`.
  ///
  /// When `false`, the inner swatch renders fully opaque.
  final bool supportsAlpha;

  /// Whether translucent colours (`supportsAlpha && color.a < 1.0`) render over
  /// a micro-checkerboard backing inside the `18 pt` swatch dot.
  ///
  /// Defaults to `false` to match native iOS 27 `UIColorWell`, which composites
  /// translucent colours smoothly over the underlying glass/surface without a
  /// checkerboard inside the compact trigger dot.
  final bool showAlphaCheckerboard;

  /// Visual diameter of the chromatic colour well ring in logical pixels.
  ///
  /// Defaults to `28.0` (exact live iOS 27.0 `UIColorWell` intrinsic size).
  final double size;

  /// Diameter of the surrounding circular glass platter (and minimum hit target
  /// size) in logical pixels.
  ///
  /// Defaults to `44.0` (matching iOS HIG minimum tap target and circular
  /// toolbar glass buttons).
  final double platterSize;

  /// Explicit override controlling whether the circular Liquid Glass platter is
  /// drawn around the colour well.
  ///
  /// When `null` (default), draws the glass platter under
  /// [GlassSurfaceStyle.glass] and omits it under [GlassSurfaceStyle.solid].
  final bool? showGlassPlatter;

  /// Surface style override. Inherits from [InheritedGlassSurfaceStyle] when
  /// `null` (defaulting to [GlassSurfaceStyle.glass]).
  final GlassSurfaceStyle? surfaceStyle;

  /// Rendering quality for the circular glass platter and anchored popover.
  final GlassQuality? quality;

  /// Glass material settings for the circular glass platter and anchored
  /// popover.
  final LiquidGlassSettings? settings;

  /// Whether the colour well responds to user interaction. Defaults to `true`.
  final bool enabled;

  /// Whether to emit a subtle selection haptic on tap. Defaults to `true`.
  final bool enableHaptics;

  /// Accessibility label announced by VoiceOver / TalkBack.
  ///
  /// Defaults to `'Color picker'`.
  final String? semanticLabel;

  /// Called when the anchored [GlassPopover] opens.
  final VoidCallback? onPopoverOpen;

  /// Called when the anchored [GlassPopover] closes.
  final VoidCallback? onPopoverClose;

  @override
  State<GlassColorWell> createState() => _GlassColorWellState();
}

class _GlassColorWellState extends State<GlassColorWell> {
  bool _isPressed = false;

  @override
  void didUpdateWidget(covariant GlassColorWell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isPressed &&
        (!widget.enabled ||
            (widget.popoverBuilder == null && widget.onPressed == null))) {
      _isPressed = false;
    }
  }

  String _formatColorValue(Color c) {
    final r = (c.r * 255.0).round().clamp(0, 255);
    final g = (c.g * 255.0).round().clamp(0, 255);
    final b = (c.b * 255.0).round().clamp(0, 255);
    final hex = '#${r.toRadixString(16).padLeft(2, '0')}'
            '${g.toRadixString(16).padLeft(2, '0')}'
            '${b.toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();
    if (widget.supportsAlpha && c.a < 0.995) {
      final pct = (c.a * 100).round();
      return '$hex, $pct%';
    }
    return hex;
  }

  Widget _buildWellVisual(
    BuildContext context, {
    required VoidCallback? onActivate,
  }) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    final resolvedSurface = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final bool usePlatter =
        widget.showGlassPlatter ?? (resolvedSurface == GlassSurfaceStyle.glass);

    final double hitDiameter = math.max(44.0, widget.platterSize);
    final Widget ring = CustomPaint(
      size: Size.square(widget.size),
      painter: _ColorWellRingPainter(
        color: widget.color,
        supportsAlpha: widget.supportsAlpha,
        showAlphaCheckerboard: widget.showAlphaCheckerboard,
        isDark: isDark,
      ),
    );

    Widget visual;
    if (usePlatter) {
      final effectiveQuality = GlassThemeHelpers.resolveQuality(
        context,
        widgetQuality: widget.quality,
        fallback: GlassQuality.premium,
      );
      final effectiveSettings = GlassThemeHelpers.resolveSettings(
        context,
        explicit: widget.settings,
        quality: effectiveQuality,
      );
      visual = SizedBox.square(
        dimension: widget.platterSize,
        child: AdaptiveGlass(
          shape: const LiquidOval(),
          settings: effectiveSettings,
          quality: effectiveQuality,
          useOwnLayer: true,
          child: Center(child: ring),
        ),
      );
    } else {
      visual = SizedBox.square(
        dimension: hitDiameter,
        child: Center(child: ring),
      );
    }

    if (!reduceMotion) {
      visual = AnimatedScale(
        scale: _isPressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: visual,
      );
    }

    final bool interactive = widget.enabled && onActivate != null;
    void trigger() {
      if (!interactive) return;
      if (widget.enableHaptics) {
        HapticFeedback.selectionClick();
      }
      onActivate();
    }

    return SizedBox.square(
      dimension: hitDiameter,
      child: Center(
        child: Opacity(
          opacity: widget.enabled ? 1.0 : 0.4,
          child: GlassFocusRegion(
            enabled: interactive,
            isButton: true,
            semanticLabel: widget.semanticLabel ?? 'Color picker',
            semanticValue: _formatColorValue(widget.color),
            shape: const LiquidOval(),
            onKeyboardActivate: interactive ? trigger : null,
            semanticOnTap: interactive ? trigger : null,
            child: MouseRegion(
              cursor: interactive
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: interactive
                    ? (_) => setState(() => _isPressed = true)
                    : null,
                onTapUp: interactive
                    ? (_) {
                        if (_isPressed) setState(() => _isPressed = false);
                      }
                    : null,
                onTapCancel: () {
                  if (_isPressed) setState(() => _isPressed = false);
                },
                onTap: interactive ? trigger : null,
                child: visual,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.popoverBuilder == null) {
      return _buildWellVisual(context, onActivate: widget.onPressed);
    }

    return GlassPopover(
      controller: widget.popoverController,
      showArrow: true,
      arrowEdge: widget.arrowEdge,
      autoAdjustToScreen: widget.autoAdjustToScreen,
      popoverWidth: widget.popoverWidth,
      popoverHeight: widget.popoverHeight,
      settings: widget.settings,
      quality: widget.quality,
      onOpen: widget.onPopoverOpen,
      onClose: widget.onPopoverClose,
      triggerBuilder: (context, toggle) => _buildWellVisual(
        context,
        onActivate: widget.enabled
            ? () {
                toggle();
                widget.onPressed?.call();
              }
            : null,
      ),
      contentBuilder: widget.popoverBuilder!,
    );
  }
}

/// Single-pass painter rendering iOS 27's chromatic rainbow ring + neutral gap
/// + inner colour swatch disc (with optional alpha checkerboard and contrast
/// hairline).
///
/// The [SweepGradient] definition is cached statically; zero `saveLayer` calls
/// or per-frame shader allocations occur during painting.
class _ColorWellRingPainter extends CustomPainter {
  const _ColorWellRingPainter({
    required this.color,
    required this.supportsAlpha,
    required this.showAlphaCheckerboard,
    required this.isDark,
  });

  final Color color;
  final bool supportsAlpha;
  final bool showAlphaCheckerboard;
  final bool isDark;

  // Measured live iOS 27.0 UIColorWell spectrum orientation:
  // 12 o'clock Yellow → Orange → Red → Magenta → Purple → Blue → Cyan → Green → Yellow.
  static const SweepGradient _kSpectrumGradient = SweepGradient(
    transform: GradientRotation(-math.pi / 2.0),
    colors: <Color>[
      Color(0xFFFFD60A), // 12:00 Yellow
      Color(0xFFFF9500), // 01:30 Orange
      Color(0xFFFF3B30), // 03:00 Red
      Color(0xFFFF2D55), // 04:30 Pink / Magenta
      Color(0xFFAF52DE), // 06:00 Purple
      Color(0xFF007AFF), // 07:30 Blue
      Color(0xFF32ADE6), // 09:00 Cyan
      Color(0xFF34C759), // 10:30 Green
      Color(0xFFFFD60A), // 12:00 Yellow (wrap)
    ],
    stops: <double>[
      0.0,
      0.125,
      0.25,
      0.375,
      0.50,
      0.625,
      0.75,
      0.875,
      1.0,
    ],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final double diameter = math.min(size.width, size.height);
    if (diameter <= 0) return;

    final center = Offset(size.width * 0.5, size.height * 0.5);
    final outerRect = Rect.fromCircle(center: center, radius: diameter * 0.5);

    // Calibrated ratios from live iOS 27.0 UIColorWell (28 pt outer, 3.0 pt
    // ring stroke, 2.0 pt concentric gap, 18.0 pt inner swatch disc).
    final double ringStroke = diameter * (3.0 / 28.0);
    final double ringRadius = (diameter - ringStroke) * 0.5;
    final double innerRadius = diameter * (9.0 / 28.0);

    // 1. Chromatic rainbow ring.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringStroke
      ..shader = _kSpectrumGradient.createShader(outerRect);
    canvas.drawCircle(center, ringRadius, ringPaint);

    // 2. Inner swatch disc. Native iOS 27 UIColorWell composites translucent
    // colours smoothly over the underlying surface/glass (no checkerboard in
    // the 18 pt dot unless showAlphaCheckerboard is explicitly enabled).
    final innerRect = Rect.fromCircle(center: center, radius: innerRadius);
    if (supportsAlpha && color.a < 0.995) {
      if (showAlphaCheckerboard) {
        canvas.save();
        canvas.clipPath(Path()..addOval(innerRect));
        _paintAlphaCheckerboard(canvas, innerRect, isDark: isDark);
        canvas.drawCircle(center, innerRadius, Paint()..color = color);
        canvas.restore();
      } else {
        canvas.drawCircle(center, innerRadius, Paint()..color = color);
      }
    } else {
      canvas.drawCircle(
        center,
        innerRadius,
        Paint()..color = color.withValues(alpha: 1.0),
      );
    }

    // 3. Subtle hairline around the inner swatch so pure white / black remain
    // crisply separated from the concentric gap.
    canvas.drawCircle(
      center,
      innerRadius - 0.25,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = isDark ? const Color(0x38FFFFFF) : const Color(0x1F000000),
    );
  }

  static void _paintAlphaCheckerboard(
    Canvas canvas,
    Rect rect, {
    required bool isDark,
  }) {
    const double cellSize = 4.5;
    final lightPaint = Paint()
      ..color = isDark ? const Color(0xFF636366) : const Color(0xFFFFFFFF);
    final darkPaint = Paint()
      ..color = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFD1D1D6);
    canvas.drawRect(rect, lightPaint);
    final cols = (rect.width / cellSize).ceil();
    final rows = (rect.height / cellSize).ceil();
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if ((row + col).isOdd) {
          canvas.drawRect(
            Rect.fromLTWH(
              rect.left + col * cellSize,
              rect.top + row * cellSize,
              cellSize,
              cellSize,
            ),
            darkPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ColorWellRingPainter oldDelegate) =>
      color != oldDelegate.color ||
      supportsAlpha != oldDelegate.supportsAlpha ||
      showAlphaCheckerboard != oldDelegate.showAlphaCheckerboard ||
      isDark != oldDelegate.isDark;
}

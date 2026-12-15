import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../../../constants/glass_defaults.dart';
import '../../../theme/glass_theme.dart';
import '../../../theme/glass_theme_data.dart';
import '../../../theme/glass_theme_helpers.dart';
import '../../../theme/glass_theme_settings.dart';
import '../../../types/glass_quality.dart';
import '../../../types/glass_style.dart';
import '../../../utils/glass_morph_controller.dart';
import '../../../widgets/shared/glass_accessibility_scope.dart';
import '../../renderer/liquid_glass_renderer.dart';

/// Extra repaint-boundary headroom for press scale (`1.04×`) and open-spring
/// overshoot (`~1.015×`) on Impeller arrowed overlays (`GlassPopover`,
/// `GlassTip`).
const EdgeInsets kArrowPopoverClipExpansion = EdgeInsets.all(14);

/// Calibrated iOS 27 `UIPopoverPresentationController` / TipKit `.popoverTip`
/// frost sigma (`12.0 pt`, matching live Retina 10%→90% stripe-edge blur of
/// `~10 pt` Dark / `7–9 pt` Light vs. the `8.0 pt` small-control baseline).
const double kArrowPopoverIos27Frost = 12.0;

/// Soft wide popover shadow calibrated against live iOS 27.0
/// `UIPopoverPresentationController` captures (`RMSE = 0.37 LSB`,
/// `sigma = 16 pt`, `offset = (0, 8)`, `alpha ≈ 0.11` post-attenuation).
///
/// On `GlassQuality.premium` with `sizeAdaptive: true`, `LiquidGlassLayer`
/// attenuates shadow alpha by `shadowOpacityScale` (`~0.57` at popover height),
/// so [kArrowPopoverShadowPremium] supplies the pre-attenuation alpha (`0.19`)
/// while [kArrowPopoverShadowDirect] supplies the direct `0.11` alpha for
/// non-attenuated paths (`standard`, `minimal`, or `sizeAdaptive: false`).
const List<BoxShadow> kArrowPopoverShadowPremium = <BoxShadow>[
  BoxShadow(
    color: Color.fromRGBO(0, 0, 0, 0.19),
    blurRadius: 27.0,
    offset: Offset(0, 8),
  ),
];

/// Direct (non-attenuated) popover drop shadow for `standard`, `minimal`, or
/// `sizeAdaptive: false`.
const List<BoxShadow> kArrowPopoverShadowDirect = <BoxShadow>[
  BoxShadow(
    color: Color.fromRGBO(0, 0, 0, 0.11),
    blurRadius: 27.0,
    offset: Offset(0, 8),
  ),
];

/// Default fallback settings for arrowed overlay platters (`GlassPopover` and
/// `GlassTip`) when no ancestor theme or explicit settings are provided.
const LiquidGlassSettings kDefaultArrowPopoverSettings = LiquidGlassSettings(
  blur: 10,
  thickness: 10,
  glassColor: Color.fromRGBO(255, 255, 255, 0.12),
  lightAngle: GlassDefaults.lightAngle,
  lightIntensity: 0.7,
  ambientStrength: 0.4,
  saturation: 1.2,
  refractiveIndex: 0.7,
  chromaticAberration: 0.0,
);

/// Live iOS 27.0 `UIPopoverPresentationController` / TipKit `.popoverTip`
/// scale & opacity spring parameters scaled by [speed].
///
/// Captured on iOS 27.0 iPhone 18 Pro simulator:
/// - open:    `mass = 1.0, stiffness = 331.90, damping = 29.15` (`ω₀ ≈ 18.22, ζ ≈ 0.80`)
/// - dismiss: `mass = 1.0, stiffness = 283.97, damping = 28.65` (`ω₀ ≈ 16.85, ζ ≈ 0.85`)
SpringDescription arrowedPopoverSpring({
  required bool closing,
  required MorphSpeed speed,
}) {
  final double freq = switch (speed) {
    MorphSpeed.instant => 1.0,
    MorphSpeed.fast => 1.35,
    MorphSpeed.normal => 1.0,
    MorphSpeed.slow => 0.75,
  };
  final double baseStiffness = closing ? 283.97 : 331.90;
  final double baseDamping = closing ? 28.65 : 29.15;
  return SpringDescription(
    mass: 1.0,
    stiffness: baseStiffness * freq * freq,
    damping: baseDamping * freq,
  );
}

/// Resolves the calibrated iOS 27 arrowed popover settings, premium pipeline
/// flag, and lightweight-glass contour-rim flag for both `GlassPopover` and
/// `GlassTip`.
({
  LiquidGlassSettings settings,
  bool usesPremiumPipeline,
  bool usesLightweightGlass,
}) resolveArrowedPopoverOptics(
  BuildContext context, {
  required LiquidGlassSettings? explicitSettings,
  required GlassQuality effectiveQuality,
  required bool platformViewBackdrop,
  LiquidGlassSettings fallback = kDefaultArrowPopoverSettings,
}) {
  final baseSettings = GlassThemeHelpers.resolveSettings(
    context,
    explicit: explicitSettings,
    fallback: fallback,
    isOverlayPlatter: true,
    quality: effectiveQuality,
  );

  final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
  final reduceTransparency =
      GlassAccessibilityData.of(context).reduceTransparency;
  final bool usesPremiumPipeline = effectiveQuality == GlassQuality.premium &&
      !platformViewBackdrop &&
      !reduceTransparency &&
      ImageFilter.isShaderFilterSupported;

  final themeData = GlassThemeData.of(context);
  final themeVariant = themeData.settingsFor(context);
  final themeShadow = themeVariant?.shadow;
  final bool isBaselineShadow = baseSettings.shadow == null ||
      listEquals(baseSettings.shadow, GlassThemeSettings.ios27Light.shadow) ||
      listEquals(baseSettings.shadow, GlassThemeSettings.ios26Light.shadow);
  final bool hasCustomThemeShadow = themeShadow != null &&
      !listEquals(themeShadow, GlassThemeSettings.ios27Light.shadow) &&
      !listEquals(themeShadow, GlassThemeSettings.ios26Light.shadow);
  final bool shouldApplyArrowShadow = !isDark &&
      explicitSettings?.shadow == null &&
      (explicitSettings == null || explicitSettings.shadowElevation > 0) &&
      baseSettings.shadowElevation > 0 &&
      isBaselineShadow &&
      !hasCustomThemeShadow;

  final double ios27BaselineFrost = isDark
      ? GlassThemeSettings.ios27Dark.frost!
      : GlassThemeSettings.ios27Light.frost!;
  final bool shouldApplyArrowFrost = explicitSettings == null &&
      themeData.style == GlassStyle.ios27 &&
      baseSettings.frost == ios27BaselineFrost &&
      (themeVariant?.frost == null ||
          themeVariant!.frost == ios27BaselineFrost);

  final effectiveSettings = (shouldApplyArrowShadow || shouldApplyArrowFrost)
      ? baseSettings.copyWith(
          shadow: shouldApplyArrowShadow
              ? ((usesPremiumPipeline && baseSettings.sizeAdaptive)
                  ? kArrowPopoverShadowPremium
                  : kArrowPopoverShadowDirect)
              : baseSettings.shadow,
          frost: shouldApplyArrowFrost
              ? kArrowPopoverIos27Frost
              : baseSettings.frost,
        )
      : baseSettings;

  final bool usesLightweightGlass = effectiveQuality != GlassQuality.minimal &&
      !platformViewBackdrop &&
      !reduceTransparency &&
      !usesPremiumPipeline;

  return (
    settings: effectiveSettings,
    usesPremiumPipeline: usesPremiumPipeline,
    usesLightweightGlass: usesLightweightGlass,
  );
}

/// Single-entry cache for [LiquidArrowedRoundedSuperellipse.getOuterPath] so
/// [ArrowedContourRimPainter] allocates zero [Path] objects across opacity
/// ticks of the open/dismiss spring on `GlassQuality.standard`.
class ArrowedPathCache {
  LiquidArrowedRoundedSuperellipse? _shape;
  Size? _size;
  Path? _path;

  /// Returns the cached outer [Path] for [shape] at [size].
  Path resolve(LiquidArrowedRoundedSuperellipse shape, Size size) {
    if (_path != null && _shape == shape && _size == size) {
      return _path!;
    }
    _shape = shape;
    _size = size;
    return _path = shape.getOuterPath(Offset.zero & size);
  }
}

/// Hairline rim overlay painted around [LiquidArrowedRoundedSuperellipse] on
/// `GlassQuality.standard` so the recessed arrow edge and diagonal flanks
/// share the same continuous perimeter highlight as `premium` and `minimal`.
class ArrowedContourRimPainter extends CustomPainter {
  /// Creates an [ArrowedContourRimPainter].
  const ArrowedContourRimPainter({
    required this.shape,
    required this.pathCache,
    required this.isDark,
    required this.opacity,
  });

  /// Arrowed shape whose perimeter is stroked.
  final LiquidArrowedRoundedSuperellipse shape;

  /// Single-entry path cache owned by the parent state.
  final ArrowedPathCache pathCache;

  /// Ambient dark-mode flag controlling rim tint polarity.
  final bool isDark;

  /// Opacity multiplier `[0.0, 1.0]` synced to the platter visibility spring.
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final path = pathCache.resolve(shape, size);
    final rimColor = isDark
        ? Color.fromRGBO(255, 255, 255, 0.22 * opacity)
        : Color.fromRGBO(0, 0, 0, 0.10 * opacity);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = rimColor;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(ArrowedContourRimPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.isDark != isDark ||
      oldDelegate.opacity != opacity;
}

// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: MIT

// ignore_for_file: public_member_api_docs

import 'dart:math' as math;

import 'liquid_glass_settings.dart';

/// Resolved CoreAnimation-calibrated face tone & edge-bleed parameters for a
/// single glass surface at a specific logical shortest side [shortestSide].
///
/// Consumed by both the Impeller premium render shader (`uFace`, `uFaceExtra`)
/// and the cross-platform lightweight shader (`uFace`).
final class ResolvedGlassFaceOptics {
  const ResolvedGlassFaceOptics({
    required this.faceBlack,
    required this.faceWhite,
    required this.faceMaxLuma,
    required this.faceFillAlpha,
    required this.faceChroma,
    required this.bleedStrength,
    required this.bleedSign,
    required this.lumaBracketTint,
    required this.effectiveFrostSigma,
    this.effectiveFrostOpacity = 1.0,
    this.effectiveThickness = 0.0,
    this.shadowOpacityScale = 1.0,
  });

  /// Identity / disabled face optics (bit-exact no-op in shaders).
  static const ResolvedGlassFaceOptics disabled = ResolvedGlassFaceOptics(
    faceBlack: 0.0,
    faceWhite: 0.0,
    faceMaxLuma: 1.0,
    faceFillAlpha: 0.0,
    faceChroma: 1.0,
    bleedStrength: 0.0,
    bleedSign: 0.0,
    lumaBracketTint: 0.0,
    effectiveFrostSigma: 0.0,
    effectiveFrostOpacity: 1.0,
    effectiveThickness: 0.0,
    shadowOpacityScale: 1.0,
  );

  /// Lower luminance anchor (`inputFaceColorMatrixBlack`).
  final double faceBlack;

  /// Upper luminance anchor (`inputFaceColorMatrixWhite`).
  ///
  /// Shaders enable the CoreAnimation face model strictly when
  /// `faceWhite > faceBlack`.
  final double faceWhite;

  /// SDR maximum luminance cap (`inputFaceColorMatrixMaxLumaSDR` / holding
  /// tone). `1.0` leaves luminance uncapped.
  final double faceMaxLuma;

  /// Signed fill mix opacity: positive mixes toward white (`+alpha`), negative
  /// mixes toward black (`-alpha`), `0.0` disables fill mixing.
  final double faceFillAlpha;

  /// Chroma preservation multiplier (`inputFaceColorMatrixSaturation`).
  final double faceChroma;

  /// Edge bleed strength `[0..1]` for large surfaces (`h > 64 pt`).
  final double bleedStrength;

  /// `+1.0` for light-mode frost bleed, `-1.0` for dark-mode smoked bleed.
  final double bleedSign;

  /// `1.0` enables luma-bracketed chromatic tinting; `0.0` keeps legacy
  /// luminance-shift tinting for custom/classic presets.
  final double lumaBracketTint;

  /// Effective frost blur sigma (quantized to 0.5 pt steps when size-adaptive
  /// so resizing animations do not thrash `ImageFilter.blur` caches).
  final double effectiveFrostSigma;

  /// Effective frost cloud opacity `[0..1]`.
  ///
  /// - **iOS 27:** Matches live iOS 27 `inputBlurFillNormalOpacity = 0.50`
  ///   light / `0.65` dark on small/medium controls (`h <= 64 pt`, including
  ///   buttons and tab bars) so scrolling content and bevel refractions remain
  ///   crisp, ramping smoothly up to `1.0` on large platters (`h >= 160 pt`) so
  ///   large cards unlock the zero-`FrostRows` / single-pass shader fast path.
  /// - **iOS 26:** Resolves to `1.0` (single-pass full-shape frost, zero
  ///   `FrostRows`, 1–4 tap full-resolution cloud read), matching CoreAnimation
  ///   iOS 26's heavy blur without iOS 27's directional ghost pass.
  ///
  /// Explicit caller overrides away from the preset baseline (including
  /// overlay platters at `1.0`) pass through unchanged.
  final double effectiveFrostOpacity;

  /// Effective bevel thickness in logical pixels, synchronized between the
  /// cached geometry matte and the render pass. For tiny size-adaptive pills
  /// (`h < 44 pt`) this caps smoothly at `max(8.0, 0.75 * h)` so refraction
  /// does not over-bend the center; standard controls (`h >= 44 pt`) keep
  /// `settings.effectiveThickness` unchanged.
  final double effectiveThickness;

  /// Multiplier applied to drop-shadow alpha for large size-adaptive platters:
  /// `1.0` for small/medium controls (`h <= 64 pt`), easing smoothly down to
  /// `0.55` at `h >= 160 pt` (matching CoreAnimation's shadow attenuation on
  /// large alerts, menus, and cards).
  final double shadowOpacityScale;

  /// Whether the CoreAnimation face model is active.
  bool get isActive => faceWhite > faceBlack;

  /// Packs `uFace` (slots 54..57 in `liquid_glass_render.frag` and 39..42 in
  /// `lightweight_glass.frag`).
  List<double> get uFace => <double>[
        faceBlack,
        faceWhite,
        faceMaxLuma,
        faceFillAlpha,
      ];

  /// Packs `uFaceExtra` (slots 58..61 in `liquid_glass_render.frag`).
  List<double> get uFaceExtra => <double>[
        faceChroma,
        bleedStrength,
        bleedSign,
        lumaBracketTint,
      ];
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// Maximum logical shortest side (`pt`) receiving full-strength continuous
/// backdrop-luma face modulation. Above this extent, modulation feathers
/// linearly back to the static system-appearance calibration at
/// [kSmallGlassAdaptiveFadeEnd] so controls morphing across `64 pt` do not pop.
const double kSmallGlassAdaptiveMaxExtent = 64.0;

/// Logical shortest side (`pt`) at and above which continuous backdrop-luma
/// face modulation weight reaches `0.0`. Large platters (menus, alerts, sheets,
/// popovers) remain strictly anchored to system appearance.
const double kSmallGlassAdaptiveFadeEnd = 72.0;

/// Quantizes a blur sigma to 0.5 logical-pixel steps to prevent per-frame
/// `ImageFilter.blur` allocation churn during height animations.
double quantizeSigmaHalfPt(double sigma) =>
    sigma <= 0 ? 0.0 : (sigma * 2.0).round() / 2.0;

/// Resolves the logical bevel thickness shared between the cached geometry
/// matte (`RenderLiquidGlassBlendGroup`) and the render pass
/// (`LiquidGlassRenderObject`).
///
/// When `settings.sizeAdaptive` is enabled and `shortestSide` is positive,
/// compact controls (`h < 44 pt`, e.g. 24–36 pt pills/badges) cap their bevel
/// smoothly at `max(8.0, shortestSide * 0.75)` so refraction never over-bends
/// the interior; all standard controls (`h >= 44 pt`) and non-adaptive
/// settings keep `settings.effectiveThickness` unchanged.
double resolveEffectiveGlassThickness(
  LiquidGlassSettings settings,
  double shortestSide,
) {
  final base = settings.effectiveThickness;
  if (!settings.sizeAdaptive ||
      base <= 0.0 ||
      !shortestSide.isFinite ||
      shortestSide <= 0.0) {
    return base;
  }
  final cap = math.max(8.0, shortestSide * 0.75);
  return math.min(base, cap);
}

/// Resolves CoreAnimation-calibrated face tone, SDR max-luma ceiling, edge
/// bleed, and size-adaptive frost sigma for [settings] at logical shortest
/// side [shortestSide].
///
/// Calibration sources:
/// - **iOS 27 (`ios27Light` / `ios27Dark`):** Measured directly from live
///   iOS 27.0 CoreAnimation `glassBackground` filter archives (`h = 30..160 pt`):
///   - Light: `black=0.40, white=1.03, chroma=1.20, fill=+0.20, maxLuma=0.94`,
///     bleed `0.5 * t` (`t = clamp((h - 64) / 96, 0, 1)`).
///   - Dark: `black=0.125, white=1.125, chroma=1.30, fill=0.0`,
///     `maxLuma = lerp(0.60, 0.35, clamp((h - 64) / 40, 0, 1))`,
///     bleed `0.8 * t`.
/// - **iOS 26 (`ios26Light` / `ios26Dark`):** Calibrated to iOS 26.5
///   CoreAnimation `glassBackground` small (`≤ 64 pt`) vs large (`160 pt`)
///   face laws with `0.97` SDR holding tone.
///
/// Returns disabled optics (preserving `effectiveFrostSigma =
/// settings.effectiveFrost`) whenever:
/// - `settings.sizeAdaptive` is `false` (all custom, classic, indicator, and
///   clear presets — bit-exact backwards compatibility), OR
/// - `settings.bodyMode == GlassBodyMode.clear` (explicit design-token hex
///   tints such as prominent buttons stay pixel-accurate), OR
/// - `settings.visibility <= 0.001`, OR
/// - the glass surface has been faded dormant (e.g. `GlassModalSheet` scaling
///   `glassColor.a`, `frost`, `blur`, and `thickness` to zero), OR
/// - the caller explicitly replaced the preset's achromatic `glassColor` with
///   a custom achromatic tint or higher opacity (honoring explicit overrides).
/// When [backdropLuma] (mean perceived sRGB backdrop luminance in `[0, 1]`,
/// supplied by `GlassContentAwareScope`) is provided and [shortestSide] is at
/// most [kSmallGlassAdaptiveMaxExtent] (`64 pt`), smoothly modulates the face
/// tone anchors and signed fill opacity to track live iOS 27.0's small-glass
/// transfer curves across dark-to-bright backdrops:
/// - **iOS 27 dark (`h ≤ 64 pt`):** holds `faceBlack = 0.125`, `faceWhite = 1.0`,
///   caps post-smoke luminance at `0.72` (`faceMaxLuma = min(1.0, 0.72 / (1 - smoke))`)
///   so bright local highlights peeking behind mostly dark glass stay readable
///   under white glyphs, and scales negative smoke fill
///   (`faceFillAlpha ∈ [-0.285, 0.0]`) to fit live iOS 27.0
///   `UIGlassEffect(style: .regular)` (`32..182 / 255`, `0.44 LSB` theoretical /
///   `0.33 LSB` live RMSE).
/// - **iOS 27 light (`h ≤ 64 pt`):** sets `faceBlack = 0.40`, `faceWhite = 0.99`,
///   `faceMaxLuma = 0.99`, and `faceFillAlpha = 0.25 - 0.02 * L_bar` matching
///   live iOS 27.0 (`140..253 / 255`, `1.14 LSB` RMSE).
/// - **iOS 26 (`h ≤ 64 pt`):** shifts `faceFillAlpha` monotonically around the
///   iOS 26 small-glass baseline.
/// - **Transition (`64 < h < 72 pt`):** feathers linearly to the static curve
///   so height morphs never pop across the threshold.
/// - **Large platters (`h ≥ 72 pt`) or `backdropLuma == null`:** untouched and
///   bit-identical to the static system-appearance calibration.
ResolvedGlassFaceOptics resolveGlassFaceOptics(
  LiquidGlassSettings settings,
  double shortestSide, {
  double? backdropLuma,
}) {
  final baseFrost = settings.effectiveFrost;
  final effectiveThickness =
      resolveEffectiveGlassThickness(settings, shortestSide);
  ResolvedGlassFaceOptics inactive() => ResolvedGlassFaceOptics(
        faceBlack: 0.0,
        faceWhite: 0.0,
        faceMaxLuma: 1.0,
        faceFillAlpha: 0.0,
        faceChroma: 1.0,
        bleedStrength: 0.0,
        bleedSign: 0.0,
        lumaBracketTint: 0.0,
        effectiveFrostSigma: baseFrost,
        effectiveFrostOpacity: settings.frostOpacity.clamp(0.0, 1.0),
        effectiveThickness: settings.effectiveThickness,
        shadowOpacityScale: 1.0,
      );

  if (!settings.sizeAdaptive ||
      settings.bodyMode == GlassBodyMode.clear ||
      settings.visibility <= 0.001) {
    return inactive();
  }

  // Dormant / faded-off surfaces (e.g. GlassModalSheet at full detent or
  // SheetMorphGeometry.dormantSurface) zero out frost, blur, thickness, and
  // glassColor.a without altering visibility.
  if (baseFrost <= 0.001 &&
      settings.effectiveBlur <= 0.001 &&
      settings.effectiveThickness <= 0.001 &&
      settings.glassColor.a <= 0.001) {
    return inactive();
  }

  final bool isDark = settings.frostClamp < 0.0;
  final int colorRgb = settings.glassColor.toARGB32() & 0x00FFFFFF;
  // Identify iOS 27 vs iOS 26 cleanly even when rimShade is scaled toward 0
  // during GlassModalSheet fade-out.
  final bool isIos27 = settings.rimShade > 0.0 ||
      (!isDark && colorRgb == 0xF8F8F8) ||
      (isDark && (settings.frostClamp - (-0.45)).abs() < 0.01);

  final presetColor = isIos27
      ? (isDark
          ? LiquidGlassSettings.ios27Dark.glassColor
          : LiquidGlassSettings.ios27Light.glassColor)
      : (isDark
          ? LiquidGlassSettings.ios26Dark.glassColor
          : LiquidGlassSettings.ios26Light.glassColor);
  final int presetRgb = presetColor.toARGB32() & 0x00FFFFFF;

  final gc = settings.glassColor;
  final double maxC = math.max(gc.r, math.max(gc.g, gc.b));
  final double minC = math.min(gc.r, math.min(gc.g, gc.b));
  final double chroma = maxC - minC;
  final bool isChromatic = chroma > 0.04;
  final bool matchesPresetRgb = colorRgb == presetRgb;

  // Respect explicit user overrides of achromatic glassColor (different neutral
  // color, or explicitly raised opacity above the preset baseline) instead of
  // silently discarding them in the shader's uFace branch.
  if (!isChromatic) {
    if (!matchesPresetRgb || gc.a > presetColor.a + 0.005) {
      return inactive();
    }
  }

  // When a widget (such as GlassModalSheet) fades an era preset out by scaling
  // glassColor.a downward toward 0, track that presence factor in lockstep so
  // uFace dissolves smoothly to identity with zero pop at full expansion.
  final double alphaPresence = !isChromatic && presetColor.a > 0.001
      ? (gc.a / presetColor.a).clamp(0.0, 1.0)
      : 1.0;
  final double presence = settings.visibility.clamp(0.0, 1.0) * alphaPresence;
  if (presence <= 0.001) {
    return inactive();
  }

  final h = shortestSide.isFinite && shortestSide > 0
      ? shortestSide.clamp(24.0, 160.0)
      : 44.0;
  // Large-surface ramp: 0 at h <= 64 pt (pills/buttons/bars), 1 at h >= 160 pt
  // (menus/cards/dialogs/sheets).
  final double largeT =
      ((h - kSmallGlassAdaptiveMaxExtent) / 96.0).clamp(0.0, 1.0);
  // iOS 27 dark maxLuma transitions tightly between 64 pt and 104 pt.
  final double ios27DarkCapT =
      ((h - kSmallGlassAdaptiveMaxExtent) / 40.0).clamp(0.0, 1.0);
  // Full modulation for small regular glass (h <= 64 pt), feathered smoothly
  // to 0 across 64..72 pt so height morphs cannot produce a single-frame snap.
  final double smallAdaptiveWeight = ((kSmallGlassAdaptiveFadeEnd - h) /
          (kSmallGlassAdaptiveFadeEnd - kSmallGlassAdaptiveMaxExtent))
      .clamp(0.0, 1.0);
  final double? sampledLuma =
      (backdropLuma != null && backdropLuma.isFinite && smallAdaptiveWeight > 0)
          ? backdropLuma.clamp(0.0, 1.0)
          : null;

  double faceBlack;
  double faceWhite;
  double faceMaxLuma;
  double faceFillAlpha;
  double faceChroma;
  double bleedStrength;
  double bleedSign;

  if (isIos27) {
    if (isDark) {
      faceBlack = 0.125;
      faceWhite = 1.125;
      faceMaxLuma = _lerp(0.60, 0.35, ios27DarkCapT);
      faceFillAlpha = 0.0;
      faceChroma = 1.30;
      bleedStrength = 0.80 * largeT;
      bleedSign = -1.0;
    } else {
      faceBlack = 0.40;
      // Keep faceWhite == faceMaxLuma (0.97) in sRGB SDR so bright backdrops
      // and frost-lifted grey text/cards on white pages retain a continuous
      // non-zero luminance slope all the way to white (~249/255 bg, ~6% ghost
      // contrast matching live iOS 27 Notes) instead of flat-clipping every
      // luma above 0.857 to a uniform fill (#588).
      faceWhite = 0.97;
      faceMaxLuma = 0.97;
      faceFillAlpha = 0.20;
      faceChroma = 1.20;
      bleedStrength = 0.50 * largeT;
      bleedSign = 1.0;
    }
  } else {
    if (isDark) {
      faceBlack = _lerp(0.06, 0.14, largeT);
      faceWhite = _lerp(0.72, 0.48, largeT);
      faceMaxLuma = 0.97;
      faceFillAlpha = -_lerp(0.06, 0.16, largeT);
      faceChroma = 1.15;
      bleedStrength = 0.55 * largeT;
      bleedSign = -1.0;
    } else {
      faceBlack = _lerp(0.36, 0.42, largeT);
      faceWhite = 0.97;
      faceMaxLuma = 0.97;
      faceFillAlpha = _lerp(0.22, 0.44, largeT);
      faceChroma = _lerp(1.15, 0.95, largeT);
      bleedStrength = 0.35 * largeT;
      bleedSign = 1.0;
    }
  }

  if (sampledLuma != null) {
    var modBlack = faceBlack;
    var modWhite = faceWhite;
    var modMaxLuma = faceMaxLuma;
    var modFillAlpha = faceFillAlpha;
    if (isIos27) {
      if (isDark) {
        // Fit to live iOS 27.0 small regular glass (44 pt capsule & 34 pt
        // button across neutral sRGB 0..1: 32..182 / 255). Capping post-smoke
        // output at 0.72 (~184/255) preserves every uniform grey stop (peak
        // 182/255 = 0.714) while preventing bright highlights peeking beneath
        // a mostly dark control from passing through at 255/255 behind white
        // glyphs, and retains dark smoke on Standard PATH B at L_bar = 0.
        final baseMapped = 0.125 + 0.875 * sampledLuma;
        final target =
            0.124 + 0.967 * sampledLuma - 0.376 * sampledLuma * sampledLuma;
        final smoke = (1.0 - target / baseMapped).clamp(0.0, 0.35);
        final keep = 1.0 - smoke;
        modBlack = 0.125;
        modWhite = 1.0;
        modMaxLuma = (0.72 / keep).clamp(0.0, 1.0);
        modFillAlpha = -smoke;
      } else {
        // Fit to live iOS 27.0 small light regular glass (140..253 / 255,
        // 1.14 LSB RMSE) while keeping a continuous ~0.45 luminance slope.
        modBlack = 0.40;
        modWhite = 0.99;
        modMaxLuma = 0.99;
        modFillAlpha = 0.25 - 0.02 * sampledLuma;
      }
    } else {
      modFillAlpha = isDark
          ? -_lerp(0.06, 0.24, sampledLuma)
          : _lerp(0.26, 0.20, sampledLuma);
    }
    faceBlack = _lerp(faceBlack, modBlack, smallAdaptiveWeight);
    faceWhite = _lerp(faceWhite, modWhite, smallAdaptiveWeight);
    faceMaxLuma = _lerp(faceMaxLuma, modMaxLuma, smallAdaptiveWeight);
    faceFillAlpha = _lerp(faceFillAlpha, modFillAlpha, smallAdaptiveWeight);
  }

  // Smoothly dissolve the face transform toward identity as presence -> 0
  // (covers both GlassMaterializeScope visibility fades and GlassModalSheet
  // alpha/frost expansion fades).
  if (presence < 1.0) {
    faceBlack = _lerp(0.0, faceBlack, presence);
    faceWhite = _lerp(1.0, faceWhite, presence);
    faceMaxLuma = _lerp(1.0, faceMaxLuma, presence);
    faceFillAlpha *= presence;
    faceChroma = _lerp(1.0, faceChroma, presence);
    bleedStrength *= presence;
  }

  // Frost blur scaling:
  // - Live iOS 27.0 CoreAnimation probing (h = 30..160 pt) shows Apple keeps
  //   inputBlurFillBlurRadius = 8.0 strictly constant across all surface sizes
  //   (adapting only maxLumaSDR and bleedOpacity). Keeping baseFrost constant
  //   on iOS 27 also guarantees Impeller's GlassBackdropGroup filter cache
  //   (all_filters_equal) never busts when 44 pt app-bar buttons share a group
  //   with a 64..72 pt bottom tab bar.
  // - On iOS 26, standalone large surfaces (h > 64 pt) deepen frost up to +35%,
  //   quantized to 0.5 pt steps to avoid per-frame ImageFilter cache churn.
  final double scaledFrost = baseFrost <= 0
      ? 0.0
      : isIos27
          ? baseFrost
          : quantizeSigmaHalfPt(baseFrost * (1.0 + 0.35 * largeT));

  final double shadowOpacityScale = _lerp(1.0, 0.55, largeT);

  // Size-adaptive frost opacity:
  // - iOS 26 (ios26Light / ios26Dark): single-pass full-shape frost (1.0),
  //   eliminating odd-row FrostRows clip tessellation and the ghost loop for a
  //   1-4 tap full-resolution refracted cloud read (~9-36x lower fragment
  //   bandwidth). Matches CoreAnimation iOS 26 (heavy blur without iOS 27's
  //   crisp directional ghost pass).
  // - iOS 27 (ios27Light / ios27Dark): keeps 0.50 light / 0.65 dark on controls
  //   <= 64 pt (buttons, pills, tab bars) so scrolling content & bevel
  //   refractions stay sharp and vivid, ramping smoothly to 1.0 by h = 160 pt
  //   so large non-overlay cards unlock the zero-FrostRows / single-pass fast
  //   path.
  // Explicit overrides (e.g. isOverlayPlatter frostOpacity = 1.0 or custom
  // caller overrides away from the preset baseline) pass through untouched.
  final double baseFrostOpacity = settings.frostOpacity.clamp(0.0, 1.0);
  final double presetFrostOpacity = isIos27
      ? (isDark
          ? LiquidGlassSettings.ios27Dark.frostOpacity
          : LiquidGlassSettings.ios27Light.frostOpacity)
      : (isDark
          ? LiquidGlassSettings.ios26Dark.frostOpacity
          : LiquidGlassSettings.ios26Light.frostOpacity);
  final bool usesPresetFrostOpacity =
      (baseFrostOpacity - presetFrostOpacity).abs() < 0.005;
  final double effectiveFrostOpacity = !usesPresetFrostOpacity
      ? baseFrostOpacity
      : isIos27
          ? _lerp(baseFrostOpacity, 1.0, largeT)
          : 1.0;

  return ResolvedGlassFaceOptics(
    faceBlack: faceBlack,
    faceWhite: faceWhite,
    faceMaxLuma: faceMaxLuma,
    faceFillAlpha: faceFillAlpha,
    faceChroma: faceChroma,
    bleedStrength: bleedStrength,
    bleedSign: bleedSign,
    lumaBracketTint: 1.0,
    effectiveFrostSigma: math.max(0.0, scaledFrost),
    effectiveFrostOpacity: effectiveFrostOpacity,
    effectiveThickness: effectiveThickness,
    shadowOpacityScale: shadowOpacityScale,
  );
}

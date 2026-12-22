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
    this.effectiveRefractScale = 1.0,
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
    effectiveRefractScale: 1.0,
    shadowOpacityScale: 1.0,
  );

  /// Lower luminance anchor (`inputFaceColorMatrixBlack`).
  final double faceBlack;

  /// Upper luminance anchor (`inputFaceColorMatrixWhite`).
  ///
  /// Shaders enable the CoreAnimation face model strictly when
  /// `faceWhite > faceBlack`. Values strictly above `1.0` (exclusive to
  /// `ios27Dark`, dissolving smoothly toward `1.0` as `presence -> 0`) select
  /// iOS 27 dark glass's extended-range per-pixel quadratic roll-off.
  final double faceWhite;

  /// SDR maximum luminance parameter (`inputFaceColorMatrixMaxLumaSDR`).
  ///
  /// When `faceWhite <= 1.0`, shaders apply this as a post-lift flat SDR
  /// luminance ceiling (`1.0` leaves luminance uncapped). When
  /// `faceWhite > 1.0` (`ios27Dark`, ramping linearly from `0.60` at
  /// `h <= 64 pt` to `0.35` at `h >= 104 pt`), shaders use it as the white-end
  /// pre-lift scale factor in
  /// `faceBlack + (faceWhite - faceBlack) * L * mix(1, faceMaxLuma, L)`.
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
  ///   in both light and dark appearances on small/medium controls (`h <= 64 pt`,
  ///   including buttons and tab bars) so scrolling content and bevel refractions
  ///   remain crisp, ramping smoothly up to `1.0` on large platters (`h >= 160 pt`)
  ///   so large cards unlock the zero-`FrostRows` / single-pass shader fast path.
  /// - **iOS 26:** Resolves to `1.0` (single-pass full-shape frost, zero
  ///   `FrostRows`, 1–4 tap full-resolution cloud read), matching CoreAnimation
  ///   iOS 26's heavy blur without iOS 27's directional ghost pass.
  ///
  /// Explicit caller overrides away from the preset baseline (including
  /// overlay platters at `1.0`) pass through unchanged.
  final double effectiveFrostOpacity;

  /// Effective bevel thickness in 3×-referenced logical units (`3.0 * B_pt`),
  /// synchronized between the cached geometry matte and the render pass.
  ///
  /// For size-adaptive iOS 26/27 paraxial presets at the baseline
  /// `thickness: 32.0`, this follows live CoreAnimation
  /// `inputInnerRefractionHeight = min(0.25 * h, 20.0)` pt
  /// (`clamp(0.75 * h, 8.0, 60.0)`), giving `33.0` at `44 pt`, `42.0` at
  /// `56 pt`, `46.5` at `62 pt` (`UITabBar`), and `60.0` at `≥ 80 pt`.
  /// For `ios27Clear` (`thickness: 40.0`), this follows `min(0.36 * h, 20.0)`
  /// pt (`clamp(1.08 * h, 8.0, 60.0)`). Explicit caller thickness overrides
  /// keep the small-pill safety cap without scaling upward.
  final double effectiveThickness;

  /// Multiplier applied to `uOpticalProps.w` (`uRefractScale`) so the
  /// CoreAnimation dome profile `A * (1 - sqrt(1 - t^2))` matches live
  /// CoreAnimation `inputInnerRefractionAmount` (`-min(0.50 * h, 60.0)` pt for
  /// iOS 27 `.regular`, `-min(0.65 * h, 60.0)` pt for iOS 27 `.clear`,
  /// `-min(0.80 * h, 60.0)` pt for iOS 26 `.regular`) across all control
  /// heights while keeping custom `refractiveIndex` linear down to `n = 1.0`.
  /// Always `1.0` outside size-adaptive iOS 26/27 regular and clear paraxial
  /// presets.
  final double effectiveRefractScale;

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

/// Quantizes a blur sigma to 0.5 logical-pixel steps to prevent per-frame
/// `ImageFilter.blur` allocation churn during height animations.
double quantizeSigmaHalfPt(double sigma) =>
    sigma <= 0 ? 0.0 : (sigma * 2.0).round() / 2.0;

bool _isIos27Settings(LiquidGlassSettings settings) {
  final bool isDark = settings.frostClamp < 0.0;
  final int colorRgb = settings.glassColor.toARGB32() & 0x00FFFFFF;
  return settings.rimShade > 0.0 ||
      (!isDark && colorRgb == 0xF8F8F8) ||
      (isDark && (settings.frostClamp - (-0.45)).abs() < 0.01);
}

bool _isIos27ClearBaseline(LiquidGlassSettings settings) =>
    settings.bodyMode == GlassBodyMode.clear &&
    settings.frost <= 0.001 &&
    settings.lensModel == GlassLensModel.paraxial &&
    settings.rimShade > 0.0 &&
    settings.rimShadeEnds < 0.01 &&
    (settings.thickness - 40.0).abs() < 0.01;

/// Resolves the logical bevel thickness shared between the cached geometry
/// matte (`RenderLiquidGlassBlendGroup`) and the render pass
/// (`LiquidGlassRenderObject`).
///
/// When `settings.sizeAdaptive` is enabled and `shortestSide` is positive:
/// - iOS 26 and iOS 27 adaptive paraxial presets (`thickness == 32.0`) track
///   live CoreAnimation `inputInnerRefractionHeight = min(0.25 * h, 20.0)` pt
///   (`clamp(0.75 * h, 8.0, 60.0)` in 3×-referenced units, scaled by
///   `visibility`): `18.0` at `24 pt`, `33.0` at `44 pt`, `42.0` at `56 pt`,
///   `46.5` at `62 pt` (`GlassTabBar`), and `60.0` at `h >= 80 pt`.
/// - iOS 27 clear paraxial presets (`ios27Clear`, `thickness == 40.0`) track
///   live iOS 27 CoreAnimation `.clear` `inputInnerRefractionHeight =
///   min(0.36 * h, 20.0)` pt (`clamp(1.08 * h, 8.0, 60.0)` in 3×-referenced
///   units, scaled by `visibility`): `30.24` at `28 pt`, `36.72` at `34 pt`,
///   `47.52` at `44 pt`, `54.0` at `50 pt`, and `60.0` at `h >= 55.6 pt`.
/// - Explicit caller overrides away from the preset baseline keep the
///   compact-pill safety cap `min(base, max(8.0, 0.75 * h))`.
/// - Non-adaptive settings return `settings.effectiveThickness` unchanged.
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
  final bool usesEraRegularBaseline =
      settings.bodyMode == GlassBodyMode.adaptive &&
          settings.lensModel == GlassLensModel.paraxial &&
          (settings.thickness - 32.0).abs() < 0.01;
  if (usesEraRegularBaseline) {
    final target = (shortestSide * 0.75).clamp(8.0, 60.0);
    return target * settings.visibility.clamp(0.0, 1.0);
  }
  if (_isIos27ClearBaseline(settings)) {
    final target = (shortestSide * 1.08).clamp(8.0, 60.0);
    return target * settings.visibility.clamp(0.0, 1.0);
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
ResolvedGlassFaceOptics resolveGlassFaceOptics(
  LiquidGlassSettings settings,
  double shortestSide,
) {
  final baseFrost = settings.effectiveFrost;
  final effectiveThickness =
      resolveEffectiveGlassThickness(settings, shortestSide);
  ResolvedGlassFaceOptics inactive({double refractScale = 1.0}) =>
      ResolvedGlassFaceOptics(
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
        effectiveThickness: effectiveThickness,
        effectiveRefractScale: refractScale,
        shadowOpacityScale: 1.0,
      );

  if (!settings.sizeAdaptive ||
      settings.bodyMode == GlassBodyMode.clear ||
      settings.visibility <= 0.001) {
    // Live iOS 27 CoreAnimation `.clear` keeps `uFace` disabled (uses the
    // shader's appearance-invariant `isClearGlass` additive lift), while
    // tracking `B = min(0.36 * h, 20.0)` pt and `A = min(0.65 * h, 60.0)` pt
    // across all native heights (`28..120+ pt`). With preset `n = 1.28`,
    // `8 * (n - 1) = 2.24`, so scaling by `A / (2.24 * B)` hits exact `A`
    // while keeping custom `refractiveIndex` linear down to `0` at `n = 1.0`.
    if (settings.sizeAdaptive &&
        settings.visibility > 0.001 &&
        shortestSide.isFinite &&
        shortestSide > 0.0 &&
        _isIos27ClearBaseline(settings)) {
      final double baseBevelPt = (0.36 * shortestSide).clamp(8.0 / 3.0, 20.0);
      final double targetAmpPt = math.min(0.65 * shortestSide, 60.0);
      return inactive(refractScale: targetAmpPt / (2.24 * baseBevelPt));
    }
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
  final bool isIos27 = _isIos27Settings(settings);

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
  final double largeT = ((h - 64.0) / 96.0).clamp(0.0, 1.0);
  // iOS 27 dark maxLuma transitions tightly between 64 pt and 104 pt.
  final double ios27DarkCapT = ((h - 64.0) / 40.0).clamp(0.0, 1.0);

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
    // Live iOS 26.0 CoreAnimation glassBackground (iPhone 17 Pro, 23A343):
    // crisp low-blur liquid glass (inputBlurRadius = 1.33..4.0 pt -> Flutter
    // Gaussian sigma 2.5..7.0 pt, zero blurFill cloud, zero frostWeight).
    if (isDark) {
      faceBlack = _lerp(0.18, 0.15, ios27DarkCapT);
      faceWhite = _lerp(0.84, 0.56, ios27DarkCapT);
      faceMaxLuma = 0.97;
      faceFillAlpha = -_lerp(0.38, 0.40, ios27DarkCapT);
      faceChroma = 0.90;
      bleedStrength = 0.80 * largeT;
      bleedSign = -1.0;
    } else {
      faceBlack = _lerp(0.42, 0.50, largeT);
      faceWhite = 0.97;
      faceMaxLuma = 0.97;
      faceFillAlpha = 0.43;
      faceChroma = 1.00;
      bleedStrength = 0.50 * largeT;
      bleedSign = 1.0;
    }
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
  // - Live iOS 26.0 CoreAnimation probing (iPhone 17 Pro, 23A343) shows
  //   inputBlurRadius = lerp(4/3, 4.0, clamp((h - 48) / 112, 0, 1)) pt,
  //   mapping to Flutter Gaussian sigma 1.75 * inputBlurRadius (matching
  //   measured 2.92 pt at h = 62 pt): 2.5 pt (h <= 48), 3.0 pt (h = 62),
  //   5.5 pt (h = 120), 7.0 pt (h >= 160), quantized to 0.5 pt steps to avoid
  //   per-frame ImageFilter cache churn.
  final double ios26BlurT = ((h - 48.0) / 112.0).clamp(0.0, 1.0);
  final double ios26TargetSigma = _lerp(7.0 / 3.0, 7.0, ios26BlurT);
  final double scaledFrost = baseFrost <= 0
      ? 0.0
      : isIos27
          ? baseFrost
          : quantizeSigmaHalfPt(ios26TargetSigma * (baseFrost / 3.0));

  final double shadowOpacityScale = _lerp(1.0, 0.55, largeT);

  // Size-adaptive frost opacity:
  // - iOS 26 (ios26Light / ios26Dark): single-pass full-shape blur (1.0),
  //   eliminating odd-row FrostRows clip tessellation and the ghost loop for a
  //   1-4 tap full-resolution refracted read (~9-36x lower fragment bandwidth).
  //   Matches live CoreAnimation iOS 26.0 (single-pass 2.5..8.0 pt blur with
  //   no blurFill cloud).
  // - iOS 27 (ios27Light / ios27Dark): keeps 0.50 (live CoreAnimation
  //   inputBlurFillNormalOpacity = 0.50 in both light and dark) on controls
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

  // CoreAnimation inner refraction amplitude law:
  //   B = min(0.25 * h, 20.0) pt for both iOS 26 & iOS 27 .regular.
  //   A = min(0.50 * h, 60.0) pt on iOS 27, min(0.80 * h, 60.0) pt on iOS 26.
  // With preset refractiveIndex = 1.24, 8 * (n - 1) = 1.92, so scaling by
  // A / (1.92 * B) hits exact A at n = 1.24 while keeping custom
  // refractiveIndex overrides linear down to 0 at n = 1.0.
  final double baseBevelPt = (0.25 * h).clamp(8.0 / 3.0, 20.0);
  final double targetAmpPt =
      isIos27 ? math.min(0.50 * h, 60.0) : math.min(0.80 * h, 60.0);
  final double effectiveRefractScale =
      settings.lensModel == GlassLensModel.paraxial
          ? (targetAmpPt / (1.92 * baseBevelPt))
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
    effectiveRefractScale: effectiveRefractScale,
    shadowOpacityScale: shadowOpacityScale,
  );
}

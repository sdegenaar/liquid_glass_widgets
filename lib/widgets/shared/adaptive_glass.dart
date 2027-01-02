import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import '../../constants/glass_defaults.dart';
import '../../src/renderer/glass_frost_budget.dart';
import '../../src/renderer/glass_backdrop_group.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/utils/ios_accessibility_bridge.dart';
import '../../src/widgets/shared/impeller_override.dart';
import '../../src/widgets/shared/oval_clip_policy.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import '../../types/glass_quality.dart';
import '../../utils/glass_performance_monitor.dart';
import 'glass_accessibility_scope.dart';
import 'glass_adaptive_scope.dart';
import 'glass_isolation_scope.dart';
import 'glass_window_activity_scope.dart';
import 'lightweight_liquid_glass.dart';
import 'inherited_liquid_glass.dart';

/// A renderer-agnostic glass surface that intelligently selects the best
/// rendering path based on [GlassQuality] and the active Flutter renderer.
///
/// **Fallback chain:**
/// 1. Premium quality + Impeller available → Full shader (best quality)
/// 2. Premium quality + Skia/web → Lightweight shader (our calibrated shader)
/// 3. Standard quality → Always lightweight shader
/// 4. If lightweight shader fails → FakeGlass (final fallback)
///
/// Prefer this over [LiquidGlass] directly: [LiquidGlass] is Impeller-only
/// and silently renders nothing on Skia/Web.
///
/// Example:
/// ```dart
/// AdaptiveGlass(
///   shape: LiquidRoundedSuperellipse(borderRadius: 20),
///   settings: LiquidGlassSettings(blur: 8),
///   child: Text('Hello glass'),
/// )
/// ```
class AdaptiveGlass extends StatelessWidget {
  /// Creates a new [AdaptiveGlass].
  const AdaptiveGlass({
    required this.shape,
    required this.settings,
    required this.child,
    this.quality = GlassQuality.standard,
    this.useOwnLayer = true,
    this.clipBehavior = Clip.antiAlias,
    this.allowElevation = true,
    this.glowIntensity = 0.0,
    this.isInteractive = false,
    this.platformViewBackdrop = false,
    this.clipExpansion = EdgeInsets.zero,
    super.key,
  });

  /// The shape that defines the outline and clipping path of the glass surface.
  final LiquidShape shape;

  /// Visual parameters for the glass effect (blur radius, tint, specular etc.).
  final LiquidGlassSettings settings;

  /// The widget displayed inside the glass surface.
  final Widget child;

  /// Controls render fidelity. Defaults to [GlassQuality.standard].
  ///
  /// [GlassQuality.premium] enables the full shader pipeline with specular
  /// reflections and dynamic refraction.
  /// [GlassQuality.minimal] always renders the frosted fallback, avoiding the
  /// shader entirely (useful during animations or on low-end devices).
  final GlassQuality quality;

  /// If `true`, wraps the glass layer in a [RepaintBoundary] (own compositing
  /// layer). This can improve performance when the glass surface moves
  /// independently of the rest of the widget tree, at the cost of extra GPU
  /// memory. Defaults to `true`.
  final bool useOwnLayer;

  /// Extra space (logical pixels) to inflate the [RepaintBoundary] paint bounds
  /// in all four directions, forwarded to [LiquidGlass.withOwnLayer].
  ///
  /// Set this when an ancestor [Transform.scale] (e.g. [LiquidStretch]) can
  /// push glass pixels outside the original layout bounds, producing a hard
  /// clip at the layer edge. A value of `EdgeInsets.all(12)` handles the
  /// default 5\% press scale for buttons up to 480 px in any dimension.
  ///
  /// Ignored for grouped glass (no own-layer, no own RepaintBoundary).
  /// Defaults to [EdgeInsets.zero] — no extra GPU cost at rest.
  final EdgeInsets clipExpansion;

  /// How to clip the child widget to the [shape] boundary.
  /// Defaults to [Clip.antiAlias].
  final Clip clipBehavior;

  /// When `true`, optimises the frosted fallback for surfaces that update their
  /// layout bounds frequently (e.g. spring-animated buttons). Omits the
  /// [BackdropFilter] on [GlassQuality.minimal] to avoid compositor flicker.
  final bool isInteractive;

  /// Whether to allow "Specular Elevation" when in a grouped context.
  /// Should be true for interactive objects (buttons) and false for layers/containers.
  final bool allowElevation;

  /// Interactive glow intensity for Skia/Web (0.0-1.0).
  ///
  /// On Impeller, this is ignored and [GlassGlow] widget is used instead.
  /// On Skia/Web, this controls shader-based button press feedback.
  ///
  /// Defaults to 0.0 (no glow).
  final double glowIntensity;

  /// When true, this glass renders via the live `BackdropFilter` path (the
  /// lightweight render) EVEN at [GlassQuality.premium] — because the premium
  /// shader samples a `toImageSync` texture, which cannot capture an iOS
  /// PlatformView (map, video). Set this on glass directly over a PlatformView
  /// so the live view shows through instead of a solid slab. Refraction is lost
  /// (no texture), but rim/lighting and the live blur remain. Premium children
  /// that refract Flutter content (e.g. the indicator) should NOT set this.
  final bool platformViewBackdrop;

  /// Detects if Impeller rendering engine is active.
  ///
  /// Returns true when shader filters are supported (Impeller),
  /// false when using Skia or web renderers.
  ///
  /// This is the same check used internally by liquid_glass_renderer.
  static bool get _canUseImpeller => isImpellerShaderFilterSupported;

  /// Static helper to render glass in a grouped context without creating a new layer.
  /// This is the adaptive replacement for [LiquidGlass.withOwnLayer].
  static Widget grouped({
    required LiquidShape shape,
    required Widget child,
    GlassQuality quality = GlassQuality.standard,
    Clip clipBehavior = Clip.antiAlias,
    double glowIntensity = 0.0,
    bool isInteractive = false,
    bool platformViewBackdrop = false,
  }) {
    return AdaptiveGlass(
      shape: shape,
      settings: const LiquidGlassSettings(), // Inherited via inLayer
      quality: quality,
      useOwnLayer: false,
      clipBehavior: clipBehavior,
      glowIntensity: glowIntensity,
      isInteractive: isInteractive,
      platformViewBackdrop: platformViewBackdrop,
      child: child,
    );
  }

  /// Static helper that registers a smooth boolean cutout inside an enclosing
  /// [AdaptiveLiquidGlassLayer] / [LiquidGlassBlendGroup].
  ///
  /// On Impeller with [GlassQuality.premium], [shape] is smoothly subtracted
  /// from the group's positive glass shapes in the SDF geometry pass
  /// (`smoothMax(dPos, -dCut, blend)`), giving the carved edge full Snell's-law
  /// refraction, chromatic dispersion, and specular Fresnel highlights.
  ///
  /// On non-Impeller backends (Skia/Web), non-premium tiers, or outside a
  /// [LiquidGlassBlendGroup], this renders [child] directly without painting a
  /// glass surface.
  static Widget cutout({
    required LiquidShape shape,
    Widget child = const SizedBox.shrink(),
    GlassQuality quality = GlassQuality.premium,
    Key? key,
  }) {
    return _AdaptiveGlassCutout(
      key: key,
      shape: shape,
      quality: quality,
      child: child,
    );
  }

  /// Static helper that renders an iOS 26 vibrancy fill for nested glass.
  ///
  /// Returns a [_VibrancyFill]: a translucent tinted surface with specular rim
  /// but no [BackdropFilter]. Used when [InheritedLiquidGlass.avoidsRefraction]
  /// is `true` (set by [GlassContainer]) to prevent recursive compositor reads
  /// that cause Impeller GPU tile-memory stalls and missing surfaces.
  ///
  /// This matches the UIKit model: a `UIVibrancyEffect` nested inside a
  /// `UIVisualEffectView` never performs a second backdrop read.
  static Widget vibrancy({
    required LiquidShape shape,
    required LiquidGlassSettings settings,
    required Widget child,
  }) {
    return _VibrancyFill(
      shape: shape,
      settings: settings,
      child: child,
    );
  }

  static LiquidGlassSettings _resolveOwnLayerSettings({
    required LiquidGlassSettings settings,
    required bool useOwnLayer,
    InheritedLiquidGlass? inherited,
  }) {
    final bool hasExplicitBodyMode =
        settings.bodyMode != GlassBodyMode.adaptive;
    final bool hasExplicitTint = settings.glassColor.a > 0;
    final bool useExplicitSettings =
        useOwnLayer || hasExplicitBodyMode || hasExplicitTint;
    return (!useExplicitSettings && inherited != null)
        ? inherited.settings
        : settings;
  }

  @override
  Widget build(BuildContext context) {
    // Zero-boilerplate iOS reactivity: when no GlassAccessibilityScope is
    // mounted above this widget, subscribe directly to IosAccessibilityBridge
    // so live Reduce Transparency toggles and the async frame-1 native read
    // rebuild this glass surface cleanly. When GlassAccessibilityScope IS
    // present, it owns the single app-wide listener with zero extra widgets.
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        GlassAccessibilityData.maybeOf(context) == null) {
      IosAccessibilityBridge.instance.observe();
      return ValueListenableBuilder<bool?>(
        valueListenable: IosAccessibilityBridge.instance,
        builder: (innerContext, _, __) => _buildGlass(innerContext),
      );
    }
    return _buildGlass(context);
  }

  Widget _buildGlass(BuildContext context) {
    // 1. Resolve Settings
    // In grouped mode, the explicit `settings` field is a const placeholder;
    // we must inherit the real settings from the ancestor layer.
    final inherited =
        context.dependOnInheritedWidgetOfExactType<InheritedLiquidGlass>();
    // A running materialize transition dissolves this surface through the
    // settings' visibility channel. Applying it here covers the Frosted and
    // Standard tiers and the widget-level decorations (shadow, backer); the
    // Premium tiers pass the raw `resolvedSettings` into a [LiquidGlassLayer],
    // which resolves the same scope itself — the two never overlap, so the
    // transform is never applied twice.
    // When the caller explicitly overrides the body rendering mode (e.g.
    // GlassBodyMode.clear for tintColor flooding) or provides an opaque
    // glassColor, their settings MUST take precedence over the inherited
    // ancestor's settings, regardless of useOwnLayer.
    //
    // The inherited path exists for the batch-blur optimisation: buttons
    // inside a shared glass container blend into the parent surface and
    // don't apply an independent glass layer. That optimisation is
    // correct for default/adaptive surfaces, but MUST be bypassed when
    // the caller has intentionally requested a different body mode —
    // otherwise GlassBodyMode.clear tintColor requests are silently
    // discarded and the capsule stays neutral grey.
    final rawResolvedSettings = _resolveOwnLayerSettings(
      settings: settings,
      useOwnLayer: useOwnLayer,
      inherited: inherited,
    );
    final bool appearsActive =
        GlassWindowActivityScope.appearsActiveOf(context);
    final bool alreadyAttenuated = inherited != null &&
        inherited.isWindowAttenuated &&
        identical(rawResolvedSettings, inherited.settings);
    final resolvedSettings = (!appearsActive && !alreadyAttenuated)
        ? GlassWindowActivityScope.attenuateSettings(rawResolvedSettings)
        : rawResolvedSettings;
    final baseSettings = GlassMaterializeScope.resolveSettings(
      context,
      resolvedSettings,
    );

    // The content channel fades and blurs the child on the tiers that render
    // it as plain paint. Premium/grouped children flow through [LiquidGlass],
    // which applies the same wrap internally.
    //
    // Note: there is intentionally no early `if (visibility <= 0) return Opacity`
    // branch here — every rendering tier below natively skips painting and
    // semantics at visibility == 0.0 while keeping the exact same widget tree
    // mounted across `0.0 ↔ 0.5 ↔ 1.0` so stateful children (e.g. focused
    // inputs inside GlassDialog.show on frame 0) never remount on frame 1.
    final content = GlassMaterializeScope.wrapContent(context, child);

    // ---- MINIMAL FAST-PATH ---------------------------------------------------
    // GlassQuality.minimal bypasses all custom shaders. Renders via
    // _FrostedFallback: ClipPath(ShapeBorderClipper) + BackdropFilter + tint.
    // ClipPath correctly clips ALL shape types (oval, superellipse, rect).
    // Zero fragment shader cost on any device.
    //
    // platformViewBackdrop ALSO routes here: over a PlatformView only a live
    // BackdropFilter samples the composited map. The premium/standard shaders
    // read a captured backdrop that EXCLUDES the platform view (see
    // canUsePremiumShader below), so they render inert there — the frost is the
    // one tier that actually blurs over a PlatformView. This finally delivers
    // the "live BackdropFilter path" the canUsePremiumShader comment promises.
    // --------------------------------------------------------------------------
    if (quality == GlassQuality.minimal || platformViewBackdrop) {
      final minimalSettings = _withoutNativeMaterial(baseSettings);
      return _wrapWithDecorations(
        context,
        baseSettings,
        _FrostedFallback(
          shape: shape,
          settings: minimalSettings,
          clipBehavior: clipBehavior,
          glowIntensity: glowIntensity,
          isAccessibilityFallback: false,
          isInteractive: isInteractive,
          platformViewBackdrop: platformViewBackdrop,
          child: content,
        ),
      );
    }

    // ---- NESTED GLASS VIBRANCY FAST-PATH (avoidsRefraction: true) ------------
    // Triggered when an ancestor GlassContainer (or any widget that sets
    // InheritedLiquidGlass.avoidsRefraction = true) is in the tree. A second
    // BackdropFilter inside the parent glass surface causes Impeller GPU tile-
    // memory thrash, missing surfaces, and visible compositor artifacts.
    //
    // The correct iOS 26 behaviour for nested glass is a UIVibrancyEffect-style
    // translucent tinted fill: no refraction, no blur, but rim and specular
    // highlights are preserved. _VibrancyFill delivers exactly this.
    //
    // Isolated in a RepaintBoundary so that interaction animations (such as
    // GlassGlow, touch scale, or saturation pulses on nested buttons) do NOT
    // trigger repaints of the ancestor GlassContainer layer or sibling glass cards.
    // Exterior drop shadow is suppressed: nested vibrancy controls sit flush on
    // the host glass surface without casting exterior drop shadows onto it.
    if (!useOwnLayer && (inherited?.avoidsRefraction ?? false)) {
      return _wrapWithBacker(
        baseSettings,
        RepaintBoundary(
          child: _VibrancyFill(
            shape: shape,
            settings: baseSettings,
            child: child,
          ),
        ),
      );
    }

    // ---- IP1: ACCESSIBILITY FAST-PATH ----------------------------------------
    // iOS 26 glass degrades to a solid frosted panel when "Reduce Transparency"
    // is enabled. We honour the equivalent Flutter signal (highContrast, which
    // is the closest available platform proxy for isReduceTransparencyEnabled).
    //
    // When triggered, the entire glass shader pipeline is bypassed. The fallback
    // is a ClipRRect + BackdropFilter(blur) + semi-opaque tinted container —
    // still visually layered, but with no refraction, no specular, and no
    // chromatic aberration. Zero GPU shader cost.
    //
    // GlassAccessibilityScope must be in the widget tree for this to activate;
    // without it, defaults.reduceTransparency = false and we proceed normally.
    // --------------------------------------------------------------------------
    final accessibilityData = GlassAccessibilityData.of(context);
    if (accessibilityData.reduceTransparency) {
      final accessibilitySettings = _withoutNativeMaterial(baseSettings);
      return _wrapWithDecorations(
        context,
        baseSettings,
        _FrostedFallback(
          shape: shape,
          settings: accessibilitySettings,
          clipBehavior: clipBehavior,
          glowIntensity: glowIntensity,
          isAccessibilityFallback: true,
          isInteractive: isInteractive,
          child: content,
        ),
      );
    }

    // If we are on Skia/Web, we CANNOT use LiquidGlass.withOwnLayer or withOwnLayer
    // because those will fall back to FakeGlass (solid color) inside the renderer.
    // We MUST use our LightweightLiquidGlass to get actual glass effects.

    // If no ancestor LiquidGlassLayer (or AdaptiveLiquidGlassLayer) exists,
    // grouped rendering is physically impossible (renderLink would be null,
    // triggering an assertion failure). In that case, automatically fall back
    // to provisioning its own layer (effectiveUseOwnLayer = true) so the widget
    // renders safely and seamlessly in premium quality.
    final hasAncestorLayer = InheritedGeometryRenderLink.of(context) != null;
    final effectiveUseOwnLayer = useOwnLayer ||
        GlassIsolationScope.isIsolated(context) ||
        !hasAncestorLayer;

    // platformViewBackdrop forces the live BackdropFilter path even at premium:
    // the premium shader's toImageSync backdrop can't capture a PlatformView, so
    // over one it must use BackdropFilter (live) instead. The local/cheap checks
    // are evaluated before the platform shader-support query (_canUseImpeller).
    final bool canUsePremiumShader = !kIsWeb &&
        !platformViewBackdrop &&
        quality == GlassQuality.premium &&
        _canUseImpeller;

    if (!canUsePremiumShader) {
      // 1. Detect Grouped Elevation
      // When a parent provides the blur (Batch-Blur Optimization), we lose the
      // "double-darkening" effect of nested blurs. We compensate with the
      // densityFactor parameter (0.0-1.0) which triggers synthetic density physics
      // in the shader to make elevated widgets "pop" against the background.
      final bool shouldElevate =
          allowElevation && (inherited?.isBlurProvidedByAncestor ?? false);

      // Calculate density factor for shader (0.0 = normal, 1.0 = elevated)
      final double densityFactor = shouldElevate ? 1.0 : 0.0;

      // Normalise settings for the 2D lightweight shader to prevent it from looking
      // overpowering when the user has tuned their settings for the 3D premium shader.
      //
      // BYPASS: When quality is explicitly GlassQuality.standard, the settings
      // are already calibrated for the Standard renderer — skip normalization.
      // Normalization only makes sense when adapting Premium-tuned settings to
      // Standard; if the caller already knows they're on Standard, their values
      // must be passed through unchanged so tuning sliders take full effect.
      final bool skipNormalization = quality == GlassQuality.standard;
      final standardSettings = _withoutNativeMaterial(baseSettings);

      final LiquidGlassSettings normalizedSettings;
      if (skipNormalization) {
        normalizedSettings = standardSettings.copyWith(
          glassColor: standardSettings.glassColor.withValues(
            alpha: (standardSettings.glassColor.a *
                    standardSettings.standardOpacityMultiplier)
                .clamp(0.0, 1.0),
          ),
        );
      } else {
        // Frosting normalization: adapts Premium settings for the 2D shader.
        // Thickness scaled down (2D inner shadows look much thicker than 3D bevels).
        // Light intensity scaled down (2D gradients look brighter than 3D speculars).
        // Transform raw fields (not effective*) so visibility stays un-baked on
        // the settings object and fades linearly once in LightweightLiquidGlass.
        normalizedSettings = standardSettings.copyWith(
          thickness:
              (standardSettings.thickness * 0.4).clamp(0.0, double.infinity),
          lightIntensity:
              (standardSettings.lightIntensity * 0.6).clamp(0.0, 10.0),
          glassColor: standardSettings.glassColor.withValues(
            alpha: (standardSettings.glassColor.a *
                    standardSettings.standardOpacityMultiplier)
                .clamp(0.0, 1.0),
          ),
        );
      }

      // Apply subtle elevation boost to settings (preserves saturation,
      // visibility, and all native material fields such as fresnelStrength,
      // edgeAbsorption, and rim).
      final effectiveSettings = shouldElevate
          ? normalizedSettings.copyWith(
              lightIntensity:
                  (normalizedSettings.lightIntensity * 1.2).clamp(0.0, 10.0),
              ambientStrength:
                  (normalizedSettings.ambientStrength * 0.4).clamp(0.0, 1.0),
            )
          : normalizedSettings;

      // If this is a container (allowElevation=false), we are providing a blur
      // for all our children to use. We update the InheritedLiquidGlass tree.
      // Visibility fades inside LightweightLiquidGlass (uVisibility uniform +
      // child-only Opacity) so no ancestor OpacityLayer ever wraps its
      // BackdropFilterLayer.
      if (!allowElevation) {
        final Widget container = LightweightLiquidGlass(
          shape: shape,
          settings: effectiveSettings,
          densityFactor: 0.0, // Containers are never elevated
          glowIntensity: 0.0, // Containers don't glow
          child: InheritedLiquidGlass(
            settings: effectiveSettings,
            quality: quality,
            isBlurProvidedByAncestor: true,
            hasExplicitSettings: inherited?.hasExplicitSettings ?? false,
            hasExplicitQuality: inherited?.hasExplicitQuality ?? false,
            isWindowAttenuated: !appearsActive,
            child: content,
          ),
        );
        return _wrapWithDecorations(context, baseSettings, container);
      }

      // Elevated widgets use PATH B (no backgroundKey). They composite via
      // SrcOver against the container's output.
      final Widget lightweightWidget = LightweightLiquidGlass(
        shape: shape,
        settings: effectiveSettings,
        densityFactor: densityFactor, // 0.0 or 1.0 based on elevation
        glowIntensity:
            glowIntensity * 0.35, // Normalise additive glow to match Impeller
        child: content,
      );

      return _wrapWithDecorations(context, baseSettings, lightweightWidget);
    }

    // Impeller + Premium Path: Use the renderer's native path.
    // Wrap in PremiumGlassTracker so GlassPerformanceMonitor can correlate
    // slow raster frames with active premium surfaces.
    //
    // Force useOwnLayer when inside a GlassIsolationScope (e.g. GlassScaffold
    // bottom bar). This gives bars their own compositing layer so body glass
    // cards don't composite over bar buttons.
    //
    // NOTE: isInteractive is NOT included here. It only controls
    // RepaintBoundary wrapping (lines below). Including it would force
    // every GlassButton into its own compositing layer, breaking grouped
    // rendering inside bars (e.g. BottomBarExtraBtn must blend with the
    // tab pill, not render as a separate glass surface). Buttons that need
    // independent refraction should set useOwnLayer: true explicitly.
    //
    // De-isolate children of the own-layer so nested glass (e.g. tab
    // items inside a bottom bar) groups with this layer rather than
    // creating additional own-layers (which would cause double-glass).
    if (effectiveUseOwnLayer) {
      // Resolve shadows for the GPU cutout method
      final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;

      // Fallback to the CSS-style shadow for platforms with known saveLayer Impeller bugs
      final useFallbackShadow =
          kIsWeb || defaultTargetPlatform == TargetPlatform.windows;

      final shadows =
          (isDark || _FrostedFallback._isFlatEdge(shape) || useFallbackShadow)
              ? const <BoxShadow>[]
              : baseSettings.effectiveShadow;

      Widget premium = LiquidGlass.withOwnLayer(
        shape: shape,
        settings: resolvedSettings,
        shadows: shadows,
        clipBehavior: clipBehavior,
        clipExpansion: clipExpansion,
        // De-isolate children so nested glass groups with this own-layer
        // rather than creating its own (which causes double-glass).
        // Carry the parent's defaultQuality through so quality hints
        // (e.g. premium for bars) are preserved even when de-isolated.
        child: GlassIsolationScope(
          isolated: false,
          defaultQuality: GlassIsolationScope.defaultQualityOf(context),
          child: child,
        ),
      );

      final premiumTracker = _wrapWithBacker(
        baseSettings,
        PremiumGlassTracker(
          child: premium,
        ),
      );

      // If we bypassed the GPU cutout shadow, apply the standard CSS-style shadow instead
      if (useFallbackShadow &&
          _hasConfiguredShadow(baseSettings) &&
          !isDark &&
          !_FrostedFallback._isFlatEdge(shape)) {
        return _wrapWithLightModeShadow(context, baseSettings, premiumTracker);
      }
      return premiumTracker;
    } else {
      // Grouped elements (e.g. inside GlassTabBar.bottom) rely on the ancestor's
      // LiquidGlassLayer to provide the RepaintBoundary and BackdropGroup.
      // IMPORTANT: Do NOT wrap grouped elements with the shadow Stack — it
      // inserts a widget between the grouped glass and its ancestor blend
      // group, breaking metaball morphing (the blend SDF pass requires
      // grouped render objects to be direct descendants of the shared layer).
      return PremiumGlassTracker(
        child: LiquidGlass.grouped(
          shape: shape,
          clipBehavior: clipBehavior,
          child: child,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Light-mode drop shadow — iOS 26 glass elevation
  //
  // Apple's iOS 26 uses a soft, diffuse drop shadow to give glass surfaces
  // depth and elevation in light mode, instead of relying on a visible border.
  // In dark mode, the shadow is invisible (absorbed by the dark background),
  // so we skip it entirely to avoid unnecessary compositing cost.
  //
  // Suppressed for flat-edge shapes (borderRadius: 0) like app bars and bottom
  // bars, which span edge-to-edge and don't need individual elevation.
  // ---------------------------------------------------------------------------
  static bool _hasConfiguredShadow(LiquidGlassSettings settings) =>
      settings.shadow != null
          ? settings.shadow!.isNotEmpty
          : settings.shadowElevation > 0;

  Widget _wrapWithLightModeShadow(
      BuildContext context, LiquidGlassSettings baseSettings, Widget glass) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;

    // Skip shadow in dark mode, for flat-edge shapes, or when no shadow is
    // configured at rest. Checking resting configuration (rather than
    // effectiveShadow, which is empty at visibility == 0.0) keeps the Stack
    // mounted across 0.0 ↔ 1.0 so [glass] never remounts on frame 1.
    if (isDark ||
        _FrostedFallback._isFlatEdge(shape) ||
        !_hasConfiguredShadow(baseSettings)) {
      return glass;
    }

    final shadows = baseSettings.effectiveShadow;
    final Decoration shadowDecoration;
    if (useWebOvalClip && shape is LiquidOval) {
      shadowDecoration = ShapeDecoration(
        shape: const OvalBorder(),
        shadows: shadows,
      );
    } else {
      final borderRadius = _borderRadiusFromShape(shape);
      shadowDecoration = borderRadius != null
          ? BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: shadows,
            )
          : ShapeDecoration(
              shape: shape,
              shadows: shadows,
            );
    }

    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        // 1. The glass surface (BackdropFilter captures only the background)
        glass,

        // 2. The drop shadow (painted on top, but inverse-clipped so it only
        // appears OUTSIDE the glass). Omitted when fully dematerialized
        // (shadows.isEmpty) without shifting [glass]'s slot in the Stack.
        if (shadows.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: ClipPath(
                clipBehavior: Clip.antiAlias,
                clipper: _InverseShapeClipper(shape),
                child: DecoratedBox(
                  decoration: shadowDecoration,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Applies the backer (behind the glass) and the light-mode drop shadow
  /// (outside the glass) to [glass]. Both are no-ops when their respective
  /// settings are unset, so existing recipes are unaffected. Same signature as
  /// [_wrapWithLightModeShadow] so the non-premium call sites just swap names.
  Widget _wrapWithDecorations(
      BuildContext context, LiquidGlassSettings baseSettings, Widget glass) {
    return _wrapWithBacker(
      baseSettings,
      _wrapWithLightModeShadow(context, baseSettings, glass),
    );
  }

  // ---------------------------------------------------------------------------
  // Backer — Apple "dimming layer" behind the glass
  //
  // A shape-matched color pad composited BEHIND the glass (the inverse of the
  // drop shadow, which sits OUTSIDE the boundary). Gives a control's content
  // contrast over rich/colorful backdrops — video, maps, photography — where
  // the glass tint alone can't. Rendered at the widget level via [_ShapeClip]
  // (ClipRRect for superellipses, so the clip forwards to the iOS PlatformView
  // mutator stack), independent of the shader tier — so it works over a
  // PlatformView, where a shader-side tint cannot reach.
  //
  // Unlike the shadow, it applies in BOTH brightnesses and for flat-edge shapes
  // (a bar over a map is a primary use case). NOT applied on the grouped path:
  // like the shadow, inserting a Stack between a grouped glass and its shared
  // layer would break metaball morphing.
  // ---------------------------------------------------------------------------
  Widget _wrapWithBacker(LiquidGlassSettings baseSettings, Widget glass) {
    final configuredBacker = baseSettings.backerColor;
    if (configuredBacker == null || configuredBacker.a == 0) return glass;
    final backerColor = baseSettings.effectiveBackerColor!;

    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        // 1. The dimming pad — BEHIND the glass, clipped to the glass shape.
        // Kept in place even at alpha == 0 (ColoredBox skips paint when
        // alpha == 0) so [glass] keeps its Stack slot across 0.0 ↔ 1.0.
        Positioned.fill(
          child: IgnorePointer(
            child: _ShapeClip(
              shape: shape,
              platformViewBackdrop: platformViewBackdrop,
              child: ColoredBox(color: backerColor),
            ),
          ),
        ),
        // 2. The glass on top; its translucency lets the pad dim it through.
        glass,
      ],
    );
  }

  /// Extracts a [BorderRadius] from a [LiquidShape] for shadow decoration.
  static BorderRadius? _borderRadiusFromShape(LiquidShape shape) {
    if (shape is LiquidOval) {
      // Large radius approximation for oval/circle shapes.
      return BorderRadius.circular(GlassDefaults.capsuleRadius);
    }
    return shape.toBorderRadius();
  }
}

/// Clips out the interior of a shape, leaving only the exterior.
/// Used to prevent drop shadows from bleeding under translucent glass.
class _InverseShapeClipper extends CustomClipper<Path> {
  const _InverseShapeClipper(this.shape);

  final LiquidShape shape;

  @override
  Path getClip(Size size) {
    final rect = Offset.zero & size;
    final shapePath = shape.getOuterPath(rect);

    // Create an outer rect that encompasses the entire shadow blur radius
    // (including wide 16pt-sigma popover shadows with 8pt offset).
    final outerRect = rect.inflate(72.0);

    // Subtract the shape from the outer bounds, leaving a hole in the middle.
    // Uses the winding rule (evenOdd) to avoid buggy CPU boolean path operations on Impeller.
    return Path()
      ..addRect(outerRect)
      ..addPath(shapePath, Offset.zero)
      ..fillType = PathFillType.evenOdd;
  }

  @override
  bool shouldReclip(_InverseShapeClipper oldClipper) =>
      oldClipper.shape != shape;
}

// ---------------------------------------------------------------------------
// _VibrancyFill — nested glass vibrancy layer (avoidsRefraction: true)
//
// Used by:
//   • GlassEffect when InheritedLiquidGlass.avoidsRefraction == true
//     (set by GlassContainer to prevent recursive backdrop reads)
//
// iOS behaviour reference:
//   When a UIVibrancyEffect is placed inside a UIVisualEffectView, the inner
//   layer never issues a second backdrop read. It renders a translucent tinted
//   fill over the already-blurred parent surface — exactly what this widget does.
//
// Visual composition (bottom to top):
//   1. Translucent tinted ShapeDecoration fill (respects bodyMode/glassColor/
//      whitenStrength — same knobs as the Standard shader path)
//   2. Child content, clipped to shape via _ShapeClip
//   3. _SpecularRimPainter — identical rim/specular as _FrostedFallback
//
// No BackdropFilter. No FragmentShader. No GPU compositor stall.
// Runs identically on Skia, Impeller, Web, Windows, and Linux.
//
// Alpha ceiling: 0.45 (vs 0.80 in accessibility _FrostedFallback). Nested
// glass sits behind the parent glass surface's own blur, so it must read
// lighter than a standalone surface to avoid appearing opaque.
// In GlassBodyMode.clear the exact tint alpha is used with no ceiling.
// ---------------------------------------------------------------------------
class _VibrancyFill extends StatelessWidget {
  const _VibrancyFill({
    required this.shape,
    required this.settings,
    required this.child,
  });

  final LiquidShape shape;
  final LiquidGlassSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final baseSettings = GlassMaterializeScope.resolveSettings(
      context,
      settings,
    );
    final content = GlassMaterializeScope.wrapContent(context, child);

    // Apply whitenStrength veil from resting settings — GlassControlledOpacity
    // below fades the entire vector stack linearly across 0.0 ↔ 1.0 without
    // t² double-fading, 0.08 floor snapping, or subtree remounts.
    const double kWhitenVeilGain = 1.5;
    final double whiten =
        baseSettings.whitenStrength.clamp(0.0, 1.0).toDouble();
    final double veil = whiten <= 0.0
        ? 0.0
        : (whiten * kWhitenVeilGain).clamp(0.0, 1.0).toDouble();
    final tint = veil <= 0.0
        ? baseSettings.glassColor
        : Color.lerp(baseSettings.glassColor, const Color(0xFFFFFFFF), veil)!;

    // Alpha: lighter ceiling than _FrostedFallback — nested glass is always
    // behind a parent blur surface and must not look like an opaque panel.
    final double vibrancyAlpha = baseSettings.bodyMode == GlassBodyMode.clear
        ? tint.a.clamp(0.0, 1.0)
        : tint.a.clamp(0.08, 0.45);
    final vibrancyColor = tint.withValues(alpha: vibrancyAlpha);

    final stack = Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        // 1. Tinted fill — no BackdropFilter, pure vector composition.
        Positioned.fill(
          child: DecoratedBox(
            decoration: ShapeDecoration(color: vibrancyColor, shape: shape),
            child: const SizedBox.expand(),
          ),
        ),

        // 2. Child content clipped to shape.
        _ShapeClip(
          shape: shape,
          child: content,
        ),

        // 3. Specular rim — reuses _FrostedFallback's painter unchanged.
        //    Suppressed for flat-edge shapes (app bars / bottom bars) as in
        //    _FrostedFallback, where the rim reads as a Material divider.
        if (!_FrostedFallback._isFlatEdge(shape) &&
            settings.effectiveLightIntensity > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: _ShapeClip(
                shape: shape,
                child: CustomPaint(
                  painter: _SpecularRimPainter(
                    shape: shape,
                    settings: settings,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return GlassControlledOpacity(
      opacity: baseSettings.visibility,
      child: stack,
    );
  }
}

// ---------------------------------------------------------------------------
// _FrostedFallback — shader-free glass fallback surface
//
// Used by:
//   • GlassQuality.minimal      — developer-requested safe mode
//   • GlassAccessibilityScope   — OS Reduce Transparency preference
//
// Visual quality parity with upstream FakeGlass (whynotmake.it):
//   • BackdropFilter blur  — same sigma as the normal glass blur
//   • Saturation matrix    — Rec. 709 luma-coefficient ColorFilter
//   • Specular rim         — two Canvas strokes with a light-angle linear
//                            gradient (pure srcOver — no GPU readback)
//   • Shape clipping       — ClipRRect for rect/squircle, or ClipOval
//
// No GLSL shaders. No FragmentShader. No Impeller-specific paths.
// Runs identically on Skia, Impeller, Web, Windows, and Linux.
// ---------------------------------------------------------------------------
class _FrostedFallback extends StatelessWidget {
  const _FrostedFallback({
    required this.shape,
    required this.settings,
    required this.child,
    this.clipBehavior = Clip.antiAlias,
    this.glowIntensity = 0.0,
    this.isAccessibilityFallback = false,
    this.isInteractive = false,
    this.platformViewBackdrop = false,
  });

  final LiquidShape shape;
  final LiquidGlassSettings settings;
  final Widget child;
  final Clip clipBehavior;
  final double glowIntensity;

  /// When true (OS Reduce Transparency), opacity is boosted for legibility:
  /// alpha = (tint.a × 0.5 + 0.40).clamp(0.40, 0.80).
  ///
  /// When false (GlassQuality.minimal — developer choice), the glass color
  /// alpha is used more directly so the surface stays translucent:
  /// alpha = tint.a.clamp(0.05, 0.55).
  final bool isAccessibilityFallback;

  /// Signals that this surface frequently updates its layout bounds or transform
  /// via spring animations (e.g. GlassButton, interactive pill indicators).
  ///
  /// When true, during [GlassQuality.minimal] we omit the [BackdropFilter] to
  /// prevent compositor desync flicker caused by the bounds changing continuously.
  final bool isInteractive;

  /// When true, this frost sits directly over a PlatformView (map/video) via the
  /// `platformViewBackdrop` route. The live [BackdropFilter] is the ONLY path
  /// that blurs a hybrid-composed PlatformView, so it must run even for
  /// interactive surfaces — otherwise the [isInteractive] blur-omission below
  /// leaves over-map buttons with no blur at all (the brief tap-scale flicker is
  /// negligible next to having no blur).
  final bool platformViewBackdrop;

  /// Rec. 709 saturation matrix — identical to upstream FakeGlass.
  ///
  /// saturation = 0  → grayscale
  /// saturation = 1  → unchanged
  /// saturation > 1  → over-saturated (default glass is 1.5)
  ///
  /// Uses ITU-R BT.709 luma weights (corrected from BT.601 in v1.4.2).
  static List<double> _saturationMatrix(double saturation) {
    // ITU-R BT.709 / IEC 61966-2-1 (sRGB) luminance coefficients.
    const lumR = 0.2126;
    const lumG = 0.7152;
    const lumB = 0.0722;
    final s = saturation;
    final inv = 1.0 - s;
    return [
      lumR * inv + s, lumG * inv, lumB * inv, 0, 0, // R
      lumR * inv, lumG * inv + s, lumB * inv, 0, 0, // G
      lumR * inv, lumG * inv, lumB * inv + s, 0, 0, // B
      0, 0, 0, 1, 0, // A
    ];
  }

  @override
  Widget build(BuildContext context) {
    final double visibility = settings.visibility.clamp(0.0, 1.0);
    // Over a PlatformView (e.g. iOS UiKitView map/WebView), _FrostedFallback is
    // the sole blur surface (no refractive shader or frost cloud runs), so
    // scale the preset's frost sigma by frostOpacity (4.0 pt for ios27Light and
    // ios27Dark, 3.0 pt for ios26Light and ios26Dark) rather than dropping to
    // the 0.25x GlassFrostBudget floor.
    final double platformFrostBlur = platformViewBackdrop && settings.frost > 0
        ? settings.frost * settings.frostOpacity.clamp(0.0, 1.0) * visibility
        : 0.0;
    final blur =
        math.max(settings.effectiveBlur, platformFrostBlur).clamp(0.0, 40.0);
    // Whiten veil: lift the tint toward white by a ramp of
    // [LiquidGlassSettings.whitenStrength], matching the Standard path
    // (lightweight_liquid_glass.dart). This is why minimal-tier controls
    // whiten from the same single knob — no per-widget code needed. The veil
    // ramp uses the same gain as the Standard path so a single whitenStrength
    // value reads consistently across tiers. Minimal's tint is already a
    // uniform flat fill, so this lerp is the whole whiten here.
    const double kWhitenVeilGain = 1.5;
    final double whiten = settings.whitenStrength.clamp(0.0, 1.0).toDouble();
    final double veil = whiten <= 0.0
        ? 0.0
        : (whiten * kWhitenVeilGain).clamp(0.0, 1.0).toDouble();
    final tint = veil <= 0.0
        ? settings.glassColor
        : Color.lerp(settings.glassColor, const Color(0xFFFFFFFF), veil)!;

    final double? scopeMinimalOpacity = (!isAccessibilityFallback &&
            !platformViewBackdrop &&
            settings.bodyMode != GlassBodyMode.clear &&
            (tint.a > 0.0 || blur > 0.0))
        ? GlassAdaptiveScopeData.maybeOf(context)?.minimalOpacity
        : null;
    final Color effectiveTint;
    final double rawFrostedAlpha;
    if (isAccessibilityFallback) {
      // Accessibility: boost opacity so content remains legible
      // even when Reduce Transparency removes blur on older hardware.
      effectiveTint = tint;
      rawFrostedAlpha = (tint.a * 0.5 + 0.40).clamp(0.40, 0.80);
    } else if (settings.bodyMode == GlassBodyMode.clear) {
      // In clear mode (GlassBodyMode.clear), allow exact alpha down to 0.0
      // without clamping.
      effectiveTint = tint;
      rawFrostedAlpha = tint.a.clamp(0.0, 1.0);
    } else if (scopeMinimalOpacity != null) {
      // Scope-configured minimal opacity floor (e.g. GlassAdaptiveScopeConfig
      // .minimalOpacity): applies across all non-clear minimal surfaces,
      // including widgets with explicit settings, using a brightness-matched
      // neutral base so dark mode never white-washes.
      effectiveTint = GlassThemeHelpers.applyMinimalOpacityFloor(
        tint,
        isDark: GlassTheme.brightnessOf(context) == Brightness.dark,
        minAlpha: math.max(0.05, scopeMinimalOpacity),
      );
      rawFrostedAlpha = effectiveTint.a.clamp(0.05, 1.0);
    } else {
      // Minimal (developer choice): honour the specified glass color alpha.
      effectiveTint = tint;
      rawFrostedAlpha = tint.a.clamp(0.05, 1.0);
    }
    // Scale post-clamp alpha by visibility so minimal and accessibility floors
    // (0.05 / 0.40) dissolve smoothly to 0.0 without snapping or t² fading.
    final frostedColor = effectiveTint.withValues(
      alpha: (rawFrostedAlpha * visibility).clamp(0.0, 1.0),
    );

    final sat = settings.effectiveSaturation;
    // On iOS, Flutter's platform_view_layer_conversion.mm only applies a
    // BackdropFilter over a UiKitView when `filter->asBlur()` succeeds
    // (flutter/flutter#138443). Composing a ColorFilter.matrix saturation pass
    // into the ImageFilter causes iOS to drop the entire blur over maps,
    // WebViews, and video — so keep a plain ImageFilter.blur whenever
    // platformViewBackdrop is true.
    final bool needsSaturation =
        !platformViewBackdrop && (sat - 1.0).abs() > 0.01;

    // ── Layer stack (bottom to top) ─────────────────────────────────────────
    //
    // Accessibility fallback: opacity heavily boosted for legibility (Reduce
    // Transparency intent — less see-through = more readable).
    //
    // Minimal developer mode: alpha is used more directly (honours the
    // developer's specified glassColor), giving a lighter, more translucent
    // surface.
    //
    // BackdropFilter rules:
    // - Always used in accessibility mode to ensure strong contrast.
    // - In minimal mode, used for STATIONARY surfaces (app bar, bottom bar)
    //   to retain the frosted glass aesthetic.
    // - OMITTED for INTERACTIVE surfaces (buttons, sliding pills) in minimal
    //   mode because BackdropFilter re-samples the background every frame and
    //   desyncs with spring bounds changes, causing a "flashing" or flickering
    //   artifact beneath the element.
    // - EXCEPT when platformViewBackdrop is set: over a PlatformView the live
    //   BackdropFilter is the only path that blurs the (hybrid-composed) map, so
    //   it must run even for interactive buttons. Without this, #128's frost
    //   route delivers no blur for over-map controls (heading, 2D, ⋯ buttons).
    // ────────────────────────────────────────────────────────────────────────
    final bool useBlur =
        (isAccessibilityFallback || !isInteractive || platformViewBackdrop) &&
            blur > 0;

    // The white specular rim is invisible on the light fallback body.
    final bool needsContrastRim = isAccessibilityFallback &&
        GlassTheme.brightnessOf(context) == Brightness.light;

    final backdropKey = GlassBackdropGroup.keyOf(context);
    Widget body;
    if (useBlur) {
      // Compose blur + saturation into a single BackdropFilter pass instead of
      // nesting two separate BackdropFilters (halves full-screen backdrop reads
      // on Minimal and Reduce Transparency surfaces).
      final ui.ImageFilter filter = needsSaturation
          ? ui.ImageFilter.compose(
              outer: ui.ColorFilter.matrix(_saturationMatrix(sat)),
              inner: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            )
          : ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur);
      body = BackdropFilter(
        backdropGroupKey: backdropKey,
        filter: filter,
        child: DecoratedBox(
          decoration: BoxDecoration(color: frostedColor),
          child: const SizedBox.expand(),
        ),
      );
    } else {
      // Minimal interactive path: blur-free frosted tint prevents cache flicker
      // when updating rapidly during spring physics drag.
      body = DecoratedBox(
        decoration: BoxDecoration(color: frostedColor),
        child: const SizedBox.expand(),
      );
    }

    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip
          .hardEdge, // Locks dirty region to widget bounds — prevents page-wide flicker
      children: [
        if (useBlur)
          // Stationary surfaces: blur + tint clipped to shape.
          //
          // Use ClipRRect when the shape resolves to a rounded rect —
          // Flutter PR #177551 (in 3.41+) forwards ClipRRect clip data
          // to iOS PlatformView mutators, so ClipRRect (not ClipPath)
          // is what lets the engine clip a descendant BackdropFilter
          // over a PlatformView. Eliminates the rectangular blur halo
          // around rounded glass surfaces stacked over PlatformViews
          // (e.g. mapbox_maps_flutter, video_player on iOS).
          Positioned.fill(
            child: _ShapeClip(
              shape: shape,
              platformViewBackdrop: platformViewBackdrop,
              child: body,
            ),
          ),

        if (!useBlur)
          // Interactive surfaces: pure ShapeDecoration vector — bypasses the
          // stencil buffer so sub-pixel spring deceleration never causes edge flicker.
          Positioned.fill(
            child: DecoratedBox(
              decoration: ShapeDecoration(color: frostedColor, shape: shape),
              child: const SizedBox.expand(),
            ),
          ),

        // Glow intensity wrapper for GlassButton tap feedback
        if (glowIntensity > 0)
          Positioned.fill(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: shape,
                color: (GlassTheme.brightnessOf(context) == Brightness.dark
                        ? CupertinoColors.white
                        : CupertinoColors.black)
                    .withValues(alpha: 0.15 * glowIntensity * visibility),
              ),
            ),
          ),

        // Text and contents MUST be strictly clipped to corner radii.
        // Same ClipRRect-over-ClipPath rationale as the blur body
        // above — see the [_ShapeClip] doc comment.
        // Opacity wraps only the child (sibling above BackdropFilter, never an
        // ancestor of BackdropFilterLayer) and stays mounted for stable identity.
        _ShapeClip(
          shape: shape,
          platformViewBackdrop: platformViewBackdrop,
          child: GlassControlledOpacity(
            opacity: visibility,
            child: child,
          ),
        ),

        // Specular Rim: drawn as a pure native overlay vector perfectly on top.
        // Wrapped in _ShapeClip because canvas.drawPath draws a center-aligned
        // stroke. Clipping it removes the outer half, creating a true 'inner
        // border' which is optically correct for glass internal reflections.
        //
        // Suppressed for flat-edge shapes (borderRadius: 0) like app bars,
        // where the rim looks like a Material divider rather than a glass edge.
        if (!_isFlatEdge(shape) &&
            (settings.effectiveLightIntensity > 0 ||
                (needsContrastRim && settings.rimShade > 0)))
          Positioned.fill(
            child: IgnorePointer(
              child: _ShapeClip(
                shape: shape,
                platformViewBackdrop: platformViewBackdrop,
                child: CustomPaint(
                  painter: needsContrastRim
                      ? _ContrastRimPainter(
                          shape: shape,
                          opacity: visibility,
                          strokeWidth:
                              1.0 / MediaQuery.devicePixelRatioOf(context),
                        )
                      : _SpecularRimPainter(
                          shape: shape,
                          settings: settings,
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Returns true when [shape] has no rounded corners (borderRadius == 0).
  ///
  /// Full-width surfaces (app bars, bottom bars) use `borderRadius: 0` and
  /// the specular rim on their straight edges looks like a Material divider
  /// rather than an internal glass reflection.
  static bool _isFlatEdge(LiquidShape shape) {
    final br = shape.toBorderRadius();
    return br != null && br == BorderRadius.zero;
  }
}

// ---------------------------------------------------------------------------
// _SpecularRimPainter — light-angle specular rim stroke
//
// Ported from FakeGlass._paintSpecular() (whynotmake.it, MIT).
// Pure Canvas drawing: two gradient strokes with BlendMode.hardLight and
// BlendMode.overlay. Zero GPU shader cost on any platform.
// ---------------------------------------------------------------------------
class _SpecularRimPainter extends CustomPainter {
  const _SpecularRimPainter({
    required this.shape,
    required this.settings,
  });

  final LiquidShape shape;
  final LiquidGlassSettings settings;

  @override
  void paint(Canvas canvas, Size size) {
    final lightIntensity = settings.effectiveLightIntensity.clamp(0.0, 1.0);
    if (lightIntensity == 0) return;

    final ambientStrength = settings.effectiveAmbientStrength.clamp(0.0, 1.0);
    final alpha = Curves.easeOut.transform(lightIntensity);
    final white = CupertinoColors.white.withValues(alpha: alpha);

    final rad = settings.lightAngle;
    final x = math.cos(rad);
    // Invert Y to match the GLSL fragment shader coordinate space (up is positive).
    final y = -math.sin(rad);

    // Expand to a square so the gradient angle matches the light angle exactly:
    // a squashed gradient rect distorts the effective direction.
    final bounds = Offset.zero & size;
    final squareBounds = Rect.fromCircle(
      center: bounds.center,
      radius: bounds.size.longestSide / 2,
    );

    // How far the light covers the glass (gradient stop spread).
    final lightCoverage = ui.lerpDouble(.3, .5, lightIntensity)!;

    // Adjust gradient scale for non-square aspect ratios.
    final aspectRatio = size.width / size.height.clamp(0.001, double.infinity);
    final alignmentWithShortestSide = (aspectRatio < 1 ? y : x).abs();
    final aspectAdjustment = 1 - 1 / aspectRatio.clamp(0.001, double.infinity);
    final gradientScale = aspectAdjustment * (1 - alignmentWithShortestSide);

    final inset = ui.lerpDouble(0, .5, gradientScale.clamp(0, 1))!;
    final secondInset =
        ui.lerpDouble(lightCoverage, .5, gradientScale.clamp(0, 1))!;

    final gradient = LinearGradient(
      colors: [
        white,
        white.withValues(alpha: ambientStrength),
        white.withValues(alpha: ambientStrength),
        white,
      ],
      stops: [inset, secondInset, 1 - secondInset, 1 - inset],
      begin: Alignment(x, y),
      end: Alignment(-x, -y),
    ).createShader(squareBounds);

    // Visible inner stroke widths:
    // Pass 1: soft base stroke (visible width 0.5 to 1.0 px)
    final w1 = ui.lerpDouble(0.5, 1.0, lightIntensity)!;
    // Pass 2: sharp inner rim (visible width 0.25 to 1.0 px)
    final w2 = (settings.effectiveThickness / 40).clamp(0.25, 1.0);

    final path1 = _rimPath(shape, bounds, w1);
    canvas.drawPath(
      path1,
      Paint()
        ..shader = gradient
        ..color = white.withValues(alpha: white.a * 0.4)
        ..blendMode = BlendMode.overlay
        ..style = PaintingStyle.stroke
        ..strokeWidth = w1,
    );

    final path2 = _rimPath(shape, bounds, w2);
    canvas.drawPath(
      path2,
      Paint()
        ..shader = gradient
        ..color = white.withValues(alpha: white.a * 0.6)
        ..blendMode = BlendMode.overlay
        ..style = PaintingStyle.stroke
        ..strokeWidth = w2,
    );
  }

  @override
  bool shouldRepaint(_SpecularRimPainter old) =>
      old.settings != settings || old.shape != shape;
}

/// The path for a rim stroke of [strokeWidth] just inside [shape].
///
/// Strokes run along deflated paths so the stroke outer edge coincides with
/// the shape boundary and stays strictly inside bounds. This eliminates
/// coincident-edge anti-aliasing conflict with _ShapeClip during
/// scaling/transforms.
Path _rimPath(LiquidShape shape, Rect bounds, double strokeWidth) {
  final inset = strokeWidth / 2;
  if (bounds.width <= strokeWidth * 2 || bounds.height <= strokeWidth * 2) {
    return shape.getOuterPath(bounds);
  }
  final deflated = bounds.deflate(inset);
  if (shape case final LiquidArrowedRoundedSuperellipse arrowed) {
    return arrowed
        .copyWith(
          borderRadius: math.max(0.0, arrowed.borderRadius - inset),
          arrowCenter: arrowed.arrowCenter - inset,
        )
        .getOuterPath(deflated);
  }
  return shape.getOuterPath(deflated);
}

// ---------------------------------------------------------------------------
// _ContrastRimPainter — dark hairline for the light-mode accessibility fallback
//
// The specular rim is white and blends with BlendMode.overlay, so it vanishes
// on the near-white fallback body and the surface loses its outline. Native
// iOS 26/27 glass keeps its dark contour under Increase Contrast.
// ---------------------------------------------------------------------------
class _ContrastRimPainter extends CustomPainter {
  const _ContrastRimPainter({
    required this.shape,
    required this.opacity,
    required this.strokeWidth,
  });

  /// Darkest pixel of the native contour over white on iOS 27 (176/255).
  static const double _kInkAlpha = 0.31;

  final LiquidShape shape;
  final double opacity;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    canvas.drawPath(
      _rimPath(shape, Offset.zero & size, strokeWidth),
      Paint()
        ..color = CupertinoColors.black.withValues(alpha: _kInkAlpha * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(_ContrastRimPainter old) =>
      old.shape != shape ||
      old.opacity != opacity ||
      old.strokeWidth != strokeWidth;
}

/// Wraps [child] in [ClipRRect] when the shape resolves to a
/// `RoundedRectangleBorder` (i.e. [LiquidRoundedSuperellipse] or
/// [LiquidVerticalRoundedSuperellipse]), otherwise falls back to
/// [ClipPath] with `ShapeBorderClipper`.
///
/// **Why this matters:** Flutter framework PR #177551 (merged Dec 2025,
/// shipped in 3.41.0-0.0.pre and forward) forwards `ClipRRect` clip data
/// to the iOS PlatformView mutator stack — which lets the engine
/// correctly clip a descendant [BackdropFilter] over a PlatformView.
/// The same fix does NOT apply to `ClipPath`, even when the path inside
/// is mathematically a rounded rect.
///
/// Eliminates the rectangular blur halo that appeared around rounded
/// `_FrostedFallback` surfaces when stacked over a PlatformView (e.g.
/// `mapbox_maps_flutter`'s `MapWidget`, `video_player` on iOS).
///
/// When [platformViewBackdrop] is true off-web, any shape that can be expressed
/// as a [BorderRadius] (including [LiquidOval] → `circular(9999)` and
/// [LiquidRoundedRectangle]) is routed through [ClipRRect] so the clip is
/// forwarded and the frost is bounded to the shape on iOS PlatformViews.
///
/// On Web (`kIsWeb`), [LiquidOval] always routes through [ClipOval] so
/// CanvasKit uses its native oval clip rather than the `circular(9999)` radius
/// workaround (which only applies to iOS PlatformViews and breaks CanvasKit
/// path clipping). Off-web and off a PlatformView, [LiquidOval] retains an
/// exact [ClipPath] ellipse.
class _ShapeClip extends StatelessWidget {
  const _ShapeClip({
    required this.shape,
    required this.child,
    this.platformViewBackdrop = false,
  });

  final LiquidShape shape;
  final Widget child;

  /// When the clipped subtree sits over an iOS PlatformView, force a
  /// [ClipRRect]-based clip even for shapes that would otherwise fall through to
  /// a [ClipPath] (e.g. [LiquidOval], [LiquidRoundedRectangle]).
  ///
  /// Flutter's clip forwarding (#177551, 3.41+) only sends ClipRRect clip data
  /// to the iOS PlatformView mutator stack — a ClipPath leaves a descendant
  /// [BackdropFilter] unclipped, so the frost leaks a rectangular halo around
  /// the (visually round) surface. A ClipRRect with a full radius renders the
  /// same circle/stadium but IS forwarded, bounding the frost to the shape.
  /// On Web (`kIsWeb`), [LiquidOval] uses [ClipOval] directly because #177551
  /// does not apply and CanvasKit rejects oversized `circular(9999)` radii.
  /// Off-web and off a PlatformView, the ClipPath path is exact (a true
  /// ellipse), so the swap is gated on this flag.
  final bool platformViewBackdrop;

  @override
  Widget build(BuildContext context) {
    final shape = this.shape;

    // On Web (CanvasKit), clip LiquidOval with ClipOval directly — Flutter PR
    // #177551 is iOS-only and CanvasKit breaks on oversized `circular(9999)`
    // ClipRRect radii.
    if (useWebOvalClip && shape is LiquidOval) {
      return ClipOval(child: child);
    }

    // Over a PlatformView, ClipRSuperellipse is NOT forwarded to the
    // PlatformView mutator stack (Flutter PR #177551 only forwards ClipRRect).
    // The platformViewBackdrop guard must be checked FIRST so it can override
    // shape-specific routing — otherwise a LiquidRoundedSuperellipse would take
    // the ClipRSuperellipse branch below and leave the BackdropFilter unclipped,
    // producing a rectangular halo around the glass surface.
    if (platformViewBackdrop) {
      final borderRadius = AdaptiveGlass._borderRadiusFromShape(shape);
      if (borderRadius != null) {
        return ClipRRect(borderRadius: borderRadius, child: child);
      }
    }

    // Not over a PlatformView: use the native superellipse clip for exact
    // iOS-continuous-curve fidelity. ClipRSuperellipse matches the shader SDF
    // boundary precisely, eliminating the clip/shader mismatch that caused
    // sub-pixel edge fringing on the frosted fallback path.
    final borderRadius = shape.toBorderRadius();
    if (borderRadius != null) {
      if (shape.isSuperellipse) {
        return ClipRSuperellipse(borderRadius: borderRadius, child: child);
      }
      return ClipRRect(borderRadius: borderRadius, child: child);
    }

    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape.toOutlinedBorder()),
      child: child,
    );
  }
}

/// [settings] for the lightweight shader, which draws neither the iOS 27 frost,
/// its rim light, nor its body shade ([LiquidGlassSettings.frost],
/// [LiquidGlassSettings.rimLight], [LiquidGlassSettings.bodyShade]).
///
/// The iOS 27 and iOS 26 presets rely on those for their look and turn the
/// classic directional highlight down or off (`lightIntensity: 0`), so drawn
/// as they are the surface comes out flat and nearly clear. Here the frost is
/// stood in for by the regular blur (as [GlassFrostBudget] does for premium
/// without frost), the rim light is added to the directional highlight at its
/// default strength, and the dark-mode body shade is added to
/// [LiquidGlassSettings.ambientStrength]. Settings without those terms are
/// returned unchanged.
LiquidGlassSettings _withoutNativeMaterial(LiquidGlassSettings settings) {
  if (settings.frost <= 0 &&
      settings.rimLight <= 0 &&
      settings.bodyShade <= 0) {
    return settings;
  }
  // Full-opacity single-pass low blur (iOS 26: frost: 3.0, frostOpacity: 1.0)
  // has no crisp ghost pass to average against, so preserve its full sigma on
  // standard/minimal fallbacks instead of quartering it to 0.75 pt.
  final double frostFallbackBlur =
      (settings.frostOpacity >= 0.999 && settings.frost <= 4.0)
          ? settings.frost
          : settings.frost * GlassFrostBudget.blurPerFrost;
  return settings.copyWith(
    blur: math.max(settings.blur, frostFallbackBlur),
    lightIntensity: (settings.lightIntensity +
            const LiquidGlassSettings().lightIntensity *
                settings.rimLight.clamp(0.0, 1.0))
        .clamp(0.0, 10.0),
    ambientStrength:
        (settings.ambientStrength + settings.bodyShade.clamp(0.0, 1.0))
            .clamp(0.0, 1.0),
  );
}

class _AdaptiveGlassCutout extends StatelessWidget {
  const _AdaptiveGlassCutout({
    required this.shape,
    required this.quality,
    required this.child,
    super.key,
  });

  final LiquidShape shape;
  final GlassQuality quality;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final canUsePremiumShader = !kIsWeb &&
        quality == GlassQuality.premium &&
        AdaptiveGlass._canUseImpeller;
    if (!canUsePremiumShader) return child;
    if (LiquidGlassBlendGroup.maybeOf(context) == null) return child;
    return LiquidGlass.cutout(
      shape: shape,
      child: child,
    );
  }
}

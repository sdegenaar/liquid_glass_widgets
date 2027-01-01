import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'theme/glass_theme.dart';
import 'theme/glass_theme_data.dart';
import 'types/glass_quality.dart';
import 'utils/accessibility_config.dart' as glass_config;
import 'utils/glass_brightness.dart' show glassExternalBrightnessResolver;
import 'utils/glass_performance_monitor.dart';
import 'src/renderer/liquid_glass_renderer.dart';
import 'src/engine/shaders.dart';

import 'src/engine/multi_shader_builder.dart';
import 'src/utils/ios_accessibility_bridge.dart';
import 'src/widgets/surfaces/lens_content_warp.dart';
import 'widgets/shared/glass_adaptive_scope.dart';
import 'widgets/shared/glass_effect.dart';
import 'widgets/shared/glass_accessibility_scope.dart';
import 'widgets/shared/lightweight_liquid_glass.dart';
import 'widgets/effects/progressive_blur.dart';

/// Entry point and configuration for the Liquid Glass Widgets library.
///
/// ## Setup
///
/// Every glass widget lazily compiles its fragment shaders on first mount with
/// a calibrated fallback frame and zero subtree remounts, so basic apps can
/// drop glass widgets straight into `runApp()` without calling [initialize].
///
/// For zero first-frame shader transition on iOS/macOS, call [initialize] in
/// `main()` before `runApp()` to pre-warm shaders in parallel:
///
/// ```dart
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   await LiquidGlassWidgets.initialize(); // optional startup pre-warm
///
///   runApp(LiquidGlassWidgets.wrap(
///     child: const MyApp(),
///     adaptiveQuality: true,
///     theme: GlassThemeData(
///       light: GlassThemeVariant(settings: GlassThemeSettings(blur: 10)),
///       dark:  GlassThemeVariant(settings: GlassThemeSettings(blur: 14)),
///     ),
///   ));
/// }
/// ```
class LiquidGlassWidgets {
  LiquidGlassWidgets._();

  // ── Global accessors ───────────────────────────────────────────────────────

  /// Whether glass widgets automatically respect system accessibility settings
  /// (Reduce Motion, Reduce Transparency / High Contrast).
  ///
  /// Set via [wrap]. Defaults to `true`. Read by glass widgets at build time
  /// via [GlassAccessibilityScope] or a direct [MediaQuery] fallback.
  ///
  /// The setter is provided as an escape hatch for tests and advanced runtime
  /// overrides. In production code, prefer setting this through [wrap].
  static bool get respectSystemAccessibility =>
      glass_config.respectSystemAccessibility;
  static set respectSystemAccessibility(bool value) =>
      glass_config.respectSystemAccessibility = value;

  /// Global [LiquidGlassSettings] override for the entire application.
  ///
  /// When set, these settings are used as the base for all glass widgets
  /// unless overridden at the widget or layer level.
  static LiquidGlassSettings? globalSettings;

  // ── initialize() ───────────────────────────────────────────────────────────

  /// Optionally pre-warms platform-level resources for the Liquid Glass library.
  ///
  /// **Optional optimization**: every glass widget lazily compiles its shaders
  /// on first mount (rendering a calibrated fallback frame with zero Element
  /// subtree remounts until ready), so omitting [initialize] works cleanly out
  /// of the box. Calling [initialize] once in `main()` before [runApp] avoids
  /// that first-frame fallback transition on supported platforms and registers
  /// the debug performance monitor. All behavioral configuration belongs in
  /// [wrap].
  ///
  /// ```dart
  /// void main() async {
  ///   WidgetsFlutterBinding.ensureInitialized();
  ///   await LiquidGlassWidgets.initialize();
  ///   runApp(LiquidGlassWidgets.wrap(const MyApp()));
  /// }
  /// ```
  ///
  /// ### Parameters
  ///
  /// **`enablePerformanceMonitor`** (default `true`)\
  /// In debug and profile builds, the library registers a
  /// `SchedulerBinding.addTimingsCallback` that watches raster durations while
  /// [GlassQuality.premium] surfaces are mounted. When frames consistently
  /// exceed the GPU budget, a single [FlutterError] is emitted with actionable
  /// guidance. The monitor is **automatically disabled in release builds** —
  /// zero overhead in shipped apps. Set to `false` to suppress it during
  /// profiling sessions where the warning would be a false positive.
  ///
  /// ### Tasks performed
  ///
  /// 1. Pre-warms / precaches the lightweight fragment shader.
  /// 2. Pre-warms the interactive indicator shader (custom refraction).
  /// 3. Pre-warms the Impeller rendering pipeline (iOS / Android / macOS).
  /// 4. Optionally registers the debug performance monitor.
  ///
  /// ### Shaders pre-warmed
  ///
  /// | Shader | Role |
  /// |---|---|
  /// | `lightweight_glass.frag` | Standard single-pass glass layer |
  /// | `interactive_indicator.frag` | Custom refraction effect |
  /// | `progressive_blur.frag` | Graduated backdrop blur ([ProgressiveBlur]) |
  /// | `liquid_glass_geometry_blended.frag` | Geometry / SDF pass |
  /// | `liquid_glass_render.frag` | Final composite pass |
  /// | `lens_content_warp.frag` | Tab-bar / segmented-control lens content warp |
  ///
  /// Every glass widget lazy-loads its shader on first mount when preloading is
  /// skipped. See [GlassWarmUpMode] for platform defaults.
  static Future<void> initialize({
    bool enablePerformanceMonitor = true,
    GlassWarmUpMode warmUpMode = GlassWarmUpMode.auto,
  }) async {
    debugPrint('[LiquidGlass] Initializing library...');

    // 1. Pre-warm shader programs when enabled.
    // On Impeller, FragmentProgram.fromAsset() returns once the .iplr asset is
    // parsed and posts an async runtime-stage compile/link (CacheRuntimeStage
    // -> BootstrapShader). In Flutter 3.50+ (flutter/flutter#185723), the GLES
    // backend runs those jobs sequentially on the single-threaded IO task
    // runner shared with instantiateImageCodec, so eager startup preloading on
    // Android can stall active frames or break image decoding on affected GLES
    // drivers (e.g. Adreno 610 driver 0615.91, issue #616; flutter/flutter#193048).
    //
    // Because dart:ui exposes no Vulkan-vs-GLES query and every widget already
    // lazy-loads on first mount, GlassWarmUpMode.auto skips eager preloading on
    // native Android and skips unused multi-pass premium shaders on Web,
    // Windows, Linux, and non-Impeller backends.
    final bool shouldPreloadStandard = warmUpMode == GlassWarmUpMode.always ||
        (warmUpMode == GlassWarmUpMode.auto && !_shouldSkipAllPreload());
    final bool shouldPreloadPremium = warmUpMode == GlassWarmUpMode.always ||
        (warmUpMode == GlassWarmUpMode.auto && !_shouldSkipPremiumPreload());

    final precacheFutures = <Future<void>>[];
    if (glass_config.respectSystemAccessibility &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS) {
      precacheFutures.add(IosAccessibilityBridge.instance.ensureInitialized());
    }
    if (shouldPreloadStandard) {
      precacheFutures.addAll([
        LightweightLiquidGlass.preWarm(),
        GlassEffect.preWarm(),
        ProgressiveBlur.preload(),
      ]);
    }

    if (shouldPreloadPremium) {
      precacheFutures.add(
        MultiShaderBuilder.precacheShaders([
          ShaderKeys.blendedGeometry,
          ShaderKeys.liquidGlassRender,
        ]),
      );
      precacheFutures.add(LensContentWarp.preWarm());
    }

    if (precacheFutures.isNotEmpty) {
      await Future.wait(precacheFutures);
    }

    // 2. Register the debug performance monitor (no-op in release builds).
    if (enablePerformanceMonitor && !kReleaseMode) {
      GlassPerformanceMonitor.start();
    }

    debugPrint('[LiquidGlass] Initialization complete.');
  }

  /// Returns `true` when [GlassWarmUpMode.auto] should skip all eager shader
  /// preloading during startup and let widgets load shaders lazily on mount.
  static bool _shouldSkipAllPreload() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android;
  }

  /// Returns `true` if the current platform does not need multi-pass premium
  /// shaders preloaded during startup under [GlassWarmUpMode.auto].
  static bool _shouldSkipPremiumPreload() {
    if (_shouldSkipAllPreload()) return true;
    if (kIsWeb) return true;
    if (!ui.ImageFilter.isShaderFilterSupported) return true;
    if (defaultTargetPlatform == TargetPlatform.windows) return true;
    if (defaultTargetPlatform == TargetPlatform.linux) return true;
    return false;
  }

  // ── wrap() ─────────────────────────────────────────────────────────────────

  /// Wraps [child] in the Liquid Glass infrastructure scopes and applies all
  /// behavioral configuration.
  ///
  /// **Responsibility**: widget-tree composition and runtime behavior. All
  /// configuration that affects how glass widgets behave lives here — explicit,
  /// visible, and co-located with the widget tree entry point.
  ///
  /// **Optional** — provides app-wide theming and adaptive quality.
  /// `GlassBackdropScope` is no longer needed (each glass layer manages its own
  /// backdrop); `wrap()` is only required if you use `theme:` or
  /// `adaptiveQuality:`.
  ///
  /// ```dart
  /// // Zero-config (most apps):
  /// runApp(LiquidGlassWidgets.wrap(const MyApp()));
  ///
  /// // Recommended for Android / broad device support:
  /// runApp(LiquidGlassWidgets.wrap(
  ///   child: const MyApp(),
  ///   adaptiveQuality: true,
  ///   theme: GlassThemeData(...),
  /// ));
  ///
  /// // Game / experience — bypass accessibility, conservative quality start:
  /// runApp(LiquidGlassWidgets.wrap(
  ///   child: const MyApp(),
  ///   respectSystemAccessibility: false,
  ///   adaptiveQuality: true,
  ///   adaptiveConfig: GlassAdaptiveScopeConfig(
  ///     initialQuality: GlassQuality.standard,
  ///     allowStepUp: true,
  ///   ),
  /// ));
  /// ```
  ///
  /// ### Parameters
  ///
  /// **`respectSystemAccessibility`** (default `true`)\
  /// When `true`, system Reduce Motion and Reduce Transparency flags are
  /// respected automatically — no extra setup required. All glass widgets read
  /// `MediaQuery` directly and degrade gracefully. Set to `false` to ignore
  /// system accessibility flags globally (e.g. for a game where full glass
  /// fidelity is intentional regardless of OS settings). A
  /// [GlassAccessibilityScope] placed anywhere in the widget tree always takes
  /// precedence over this flag, allowing per-subtree overrides.
  ///
  /// **`adaptiveQuality`** (default `false`, **experimental**)\
  /// When `true`, inserts a root [GlassAdaptiveScope] that automatically
  /// benchmarks the device and adjusts the global glass quality ceiling in real
  /// time. Three phases:
  ///
  /// - **Phase 1** (synchronous): forces `minimal` where shaders are
  ///   unsupported; caps at `standard` on web.
  /// - **Phase 2** (~180 frames ≈ 3 s at 60 fps): measures real P75 raster
  ///   durations and sets the initial quality tier.
  /// - **Phase 3** (ongoing, near-zero overhead): degrades when P95 exceeds
  ///   1.5× the frame budget for 3 consecutive windows; recovers when P95
  ///   drops below 0.6× budget for 10 consecutive windows.
  ///
  /// **Experimental in 0.8.0** — Phase 2 thresholds (12 ms / 20 ms P75) are
  /// based on reasoning, not yet validated across the full Android device
  /// landscape. Enable this feature and report unexpected quality degradation
  /// or promotion to help us tune the thresholds.
  ///
  /// Acts as an app-wide *quality ceiling* — individual widgets with an
  /// explicit `quality:` parameter are still capped by it. When no
  /// [adaptiveConfig] is provided, the scope defaults to
  /// `const GlassAdaptiveScopeConfig()` (starting at `maxQuality` while
  /// Phase 2 benchmarks the device, or restoring the in-session verdict on
  /// remount).
  ///
  /// For per-screen control, use [GlassAdaptiveScope] directly in the tree.
  ///
  /// **`adaptiveConfig`** (optional)\
  /// Custom [GlassAdaptiveScopeConfig] for the root [GlassAdaptiveScope].
  /// Ignored when [adaptiveQuality] is `false`. Defaults to
  /// `const GlassAdaptiveScopeConfig()`.
  ///
  /// ### Scope nesting order (outermost → innermost → child)
  ///
  /// `GlassAdaptiveScope` (when enabled) → `GlassTheme` (when provided) → `child`
  static Widget wrap({
    required Widget child,
    GlassThemeData? theme,
    bool respectSystemAccessibility = true,
    bool adaptiveQuality = false,
    GlassAdaptiveScopeConfig? adaptiveConfig,

    /// Optional brightness resolver for MaterialApp integration.
    ///
    /// When using `MaterialApp`, pass `Theme.maybeBrightnessOf` here so glass
    /// widgets correctly honour `ThemeMode.light` / `.dark` / `.system` even
    /// when the device OS and the app theme disagree:
    ///
    /// ```dart
    /// runApp(LiquidGlassWidgets.wrap(
    ///   child: const MyApp(),
    ///   brightnessResolver: Theme.maybeBrightnessOf,
    /// ));
    /// ```
    ///
    /// This package has zero `flutter/material.dart` imports (required for the
    /// `cupertino_ui` split). The callback pattern lets you bridge Material's
    /// `ThemeMode` into the glass brightness cascade without coupling the
    /// package to Material. `CupertinoApp` users can omit this parameter.
    Brightness? Function(BuildContext)? brightnessResolver,
  }) {
    // Apply global accessibility preference.
    glass_config.respectSystemAccessibility = respectSystemAccessibility;

    // Register the optional Material brightness resolver.
    // This lets MaterialApp users pass Theme.maybeBrightnessOf without this
    // package needing to import flutter/material.dart.
    glassExternalBrightnessResolver = brightnessResolver;

    Widget result = child;

    if (theme != null) {
      result = GlassTheme(data: theme, child: result);
    }

    if (adaptiveQuality) {
      // Defaults to const GlassAdaptiveScopeConfig() (`initialQuality: null`),
      // starting at `maxQuality` (or the in-session cached verdict) while
      // Phase 2 benchmarks the device.
      final config = adaptiveConfig ?? const GlassAdaptiveScopeConfig();

      result = GlassAdaptiveScope(
        minQuality: config.minQuality,
        maxQuality: config.maxQuality,
        initialQuality: config.initialQuality,
        targetFrameMs: config.targetFrameMs,
        adaptToDisplayRefreshRate: config.adaptToDisplayRefreshRate,
        allowStepUp: config.allowStepUp,
        warmupPremiumThresholdMs: config.warmupPremiumThresholdMs,
        warmupStandardThresholdMs: config.warmupStandardThresholdMs,
        frostStep: config.frostStep,
        minimalOpacity: config.minimalOpacity,
        onQualityChanged: config.onQualityChanged,
        onDiagnostic: config.onDiagnostic,
        debugLogDiagnostics: config.debugLogDiagnostics,
        child: result,
      );
    }

    return result;
  }

  // ── Private helpers ────────────────────────────────────────────────────────
}

/// Controls shader preloading and warm-up behaviour during [LiquidGlassWidgets.initialize].
enum GlassWarmUpMode {
  /// Automatic selection:
  /// - **iOS / macOS (Impeller):** preloads all six shaders.
  /// - **Web, Windows, Linux (and Skia backends):** preloads only the
  ///   single-pass standard/effect shaders and skips unused multi-pass premium
  ///   shaders.
  /// - **Android:** defers all shader preloading until a glass widget mounts,
  ///   avoiding eager OpenGL ES shader compilation on Flutter 3.50+'s shared IO
  ///   context (see `flutter/flutter#185723` and `#193048`). Pass [always] if
  ///   you want eager upfront preloading on Android.
  auto,

  /// Force preloading of all six shaders on all platforms.
  always,

  /// Skip all eager shader preloading, loading each shader on demand when its
  /// widget first mounts.
  never,
}

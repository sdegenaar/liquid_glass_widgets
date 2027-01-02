import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import '../../src/utils/ios_accessibility_bridge.dart';
import '../../utils/accessibility_config.dart' as glass_config;

// ---------------------------------------------------------------------------
// GlassAccessibilityScope — IP1
//
// Propagates system accessibility preferences to all glass widgets in the
// subtree. Respects:
//
//   • Reduce Motion  — MediaQuery.disableAnimationsOf(context)
//     When true, jelly/spring animations collapse to instant snaps.
//     Affects: GlassSegmentedControl, GlassTabBar, GlassSwitch,
//              GlassSlider — every widget that uses GlassSpring internally.
//
//   • Reduce Transparency — On iOS, sourced directly from native
//     `UIAccessibility.isReduceTransparencyEnabled` via this package's iOS
//     plugin (with live updates on
//     `UIAccessibility.reduceTransparencyStatusDidChangeNotification`). On
//     other platforms (and in headless tests without a mocked channel), falls
//     back to `MediaQuery.highContrastOf(context)`.
//     When true, AdaptiveGlass replaces the glass shader with a solid frosted
//     surface (a plain BackdropFilter blur + opaque tinted panel), eliminating
//     all refraction, specular, and chromatic aberration.
//
// ## Default behaviour — no setup required
//
// GlassAccessibilityScope is NOT required for initial reads or
// [MediaQuery.disableAnimationsOf] / [MediaQuery.highContrastOf] updates:
// [GlassAccessibilityData.of] falls back to reading [MediaQuery] and
// `AccessibilityFeatures.reduceMotion` directly when no scope is in the tree.
// However, live rebuilds when iOS or macOS toggles
// `AccessibilityFeatures.reduceMotion` without also toggling
// [MediaQueryData.disableAnimations] require [GlassAccessibilityScope] in the
// widget tree so its [WidgetsBindingObserver] can notify descendants.
//
// ## Why add GlassAccessibilityScope at all?
//
// 1. Performance: a single InheritedWidget propagates the data once through
//    the subtree; without it every [GlassAccessibilityData.of] call does its
//    own [MediaQuery] lookup (cheap, but duplicated).
//
// 2. Overrides: useful in tests and showcase UIs to force a specific state
//    without changing the OS setting.
//
// ## Optional usage
//
// Place once near the root, inside MaterialApp.builder so that MediaQuery is
// available:
//
// ```dart
// MaterialApp(
//   builder: (context, child) => GlassAccessibilityScope(
//     child: GlassTheme(data: ..., child: child!),
//   ),
// )
// ```
//
// Access anywhere below:
// ```dart
// final scope = GlassAccessibilityData.of(context);
// if (scope.reduceMotion) { /* skip animation */ }
// ```
//
// ## Overriding
//
// Pass explicit values to override the system defaults — useful in tests or
// showcase UIs where you want to demo the fallback appearance:
//
// ```dart
// GlassAccessibilityScope(
//   reduceTransparency: true, // force frosted fallback
//   child: ...,
// )
// ```
// ---------------------------------------------------------------------------

bool _systemReduceMotion(BuildContext context) {
  final features = View.of(context).platformDispatcher.accessibilityFeatures;
  return MediaQuery.disableAnimationsOf(context) || features.reduceMotion;
}

bool _systemReduceTransparency(BuildContext context) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    IosAccessibilityBridge.instance.observe();
    final nativeValue = IosAccessibilityBridge.instance.value;
    if (nativeValue != null) return nativeValue;
  }
  return MediaQuery.highContrastOf(context);
}

/// Accessibility state for the liquid glass widget tree.
///
/// Obtain with [GlassAccessibilityData.of] or [GlassAccessibilityData.maybeOf].
@immutable
class GlassAccessibilityData {
  /// Creates a new [GlassAccessibilityData].
  const GlassAccessibilityData({
    required this.reduceMotion,
    required this.reduceTransparency,
  });

  /// When true, animated glass physics (jelly springs) should be disabled.
  ///
  /// Corresponds to iOS "Reduce Motion" / Android "Remove animations".
  /// Sourced from [MediaQuery.disableAnimationsOf].
  final bool reduceMotion;

  /// When true, the glass shader should degrade to a plain frosted surface.
  ///
  /// On iOS, sourced natively from `UIAccessibility.isReduceTransparencyEnabled`
  /// via the package's iOS plugin; falls back to [MediaQuery.highContrastOf] on
  /// other platforms and in environments where the native plugin is unavailable.
  final bool reduceTransparency;

  /// The no-accessibility-restriction default used when no scope is in tree.
  static const GlassAccessibilityData defaults = GlassAccessibilityData(
    reduceMotion: false,
    reduceTransparency: false,
  );

  /// Returns the nearest [GlassAccessibilityData] in the widget tree.
  ///
  /// Priority order:
  /// 1. An explicit [GlassAccessibilityScope] in the widget tree (always wins).
  /// 2. System `MediaQuery` and `AccessibilityFeatures.reduceMotion` flags,
  ///    **if** `LiquidGlassWidgets.respectSystemAccessibility` is `true`
  ///    (the default).
  /// 3. [GlassAccessibilityData.defaults] (no restrictions) when accessibility
  ///    is disabled globally via
  ///    `LiquidGlassWidgets.wrap(respectSystemAccessibility: false)`.
  ///
  /// Note: live rebuilds on iOS/macOS when `AccessibilityFeatures.reduceMotion`
  /// toggles without toggling [MediaQueryData.disableAnimations] require
  /// [GlassAccessibilityScope] in the widget tree.
  static GlassAccessibilityData of(BuildContext context) {
    // 1. Prefer an explicit scope — allows overrides and avoids duplicate
    // MediaQuery lookups in subtrees that do add the scope.
    final inherited = context
        .dependOnInheritedWidgetOfExactType<_InheritedGlassAccessibility>();
    if (inherited != null) return inherited.data;

    // 2. If the global flag is off, skip MediaQuery entirely.
    if (!glass_config.respectSystemAccessibility) {
      return GlassAccessibilityData.defaults;
    }

    // 3. Read system flags so accessibility is respected with no dev setup.
    return GlassAccessibilityData(
      reduceMotion: _systemReduceMotion(context),
      reduceTransparency: _systemReduceTransparency(context),
    );
  }

  /// Returns the nearest [GlassAccessibilityData], or null if not found.
  static GlassAccessibilityData? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_InheritedGlassAccessibility>()
        ?.data;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GlassAccessibilityData &&
          runtimeType == other.runtimeType &&
          reduceMotion == other.reduceMotion &&
          reduceTransparency == other.reduceTransparency;

  @override
  int get hashCode => Object.hash(reduceMotion, reduceTransparency);

  @override
  String toString() => 'GlassAccessibilityData(reduceMotion: $reduceMotion, '
      'reduceTransparency: $reduceTransparency)';
}

/// Reads system accessibility preferences and makes them available to all
/// glass widgets below it in the widget tree.
///
/// Live rebuilds on iOS/macOS `AccessibilityFeatures.reduceMotion`-only
/// toggles require [GlassAccessibilityScope] in the widget tree. See the
/// file-level documentation for full usage details.
class GlassAccessibilityScope extends StatefulWidget {
  /// Creates a [GlassAccessibilityScope].
  ///
  /// [reduceMotion] and [reduceTransparency] are optional overrides.
  /// When null (the default), the scope reads the values from [MediaQuery] and
  /// platform [AccessibilityFeatures].
  const GlassAccessibilityScope({
    required this.child,
    this.reduceMotion,
    this.reduceTransparency,
    super.key,
  });

  /// Override for the reduce-motion preference.
  ///
  /// When null, the value is sourced from [MediaQuery.disableAnimationsOf] and
  /// `platformDispatcher.accessibilityFeatures.reduceMotion`.
  final bool? reduceMotion;

  /// Override for the reduce-transparency preference.
  ///
  /// When null, reads native `UIAccessibility.isReduceTransparencyEnabled` on
  /// iOS (falling back to [MediaQuery.highContrastOf] elsewhere).
  final bool? reduceTransparency;

  /// The widget subtree that will have access to the glass accessibility data.
  final Widget child;

  @override
  State<GlassAccessibilityScope> createState() =>
      _GlassAccessibilityScopeState();
}

class _GlassAccessibilityScopeState extends State<GlassAccessibilityScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    IosAccessibilityBridge.instance.addListener(_onNativeAccessibilityChanged);
  }

  @override
  void dispose() {
    IosAccessibilityBridge.instance
        .removeListener(_onNativeAccessibilityChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onNativeAccessibilityChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = GlassAccessibilityData(
      reduceMotion: widget.reduceMotion ?? _systemReduceMotion(context),
      reduceTransparency:
          widget.reduceTransparency ?? _systemReduceTransparency(context),
    );

    return _InheritedGlassAccessibility(
      data: data,
      child: widget.child,
    );
  }
}

/// Internal InheritedWidget that carries [GlassAccessibilityData] down the tree.
class _InheritedGlassAccessibility extends InheritedWidget {
  const _InheritedGlassAccessibility({
    required this.data,
    required super.child,
  });

  final GlassAccessibilityData data;

  @override
  bool updateShouldNotify(_InheritedGlassAccessibility oldWidget) =>
      data != oldWidget.data;
}

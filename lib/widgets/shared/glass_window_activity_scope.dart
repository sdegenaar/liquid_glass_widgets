import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../../src/renderer/liquid_glass_renderer.dart';

/// Propagates window active focus state (`appearsActive`) to descendant glass
/// surfaces, mirroring SwiftUI's `@Environment(\.appearsActive)` on iPadOS 27
/// and macOS 27.
///
/// When an iPadOS or macOS window loses active focus (`appearsActive == false`),
/// native Liquid Glass chrome flattens and dims its specular highlights,
/// chromatic dispersion, and bevel refraction into a calmer frosted state while
/// keeping backdrop blur and layout untouched.
///
/// ## Usage
///
/// ### Automatic lifecycle tracking (macOS / Desktop / iPadOS multi-window)
/// Place near the root of a window to dim glass automatically when the app
/// moves to an inactive, hidden, or background lifecycle state:
///
/// ```dart
/// GlassWindowActivityScope(
///   child: CupertinoApp(...),
/// )
/// ```
///
/// ### Explicit override (multi-window hosts, split-pane focus, tests)
/// ```dart
/// GlassWindowActivityScope(
///   appearsActive: isKeyWindow,
///   child: MyWindowContent(),
/// )
/// ```
///
/// When no [GlassWindowActivityScope] is mounted in the widget tree,
/// [appearsActiveOf] returns `true` with zero runtime overhead.
class GlassWindowActivityScope extends StatefulWidget {
  /// Creates a [GlassWindowActivityScope].
  ///
  /// When [appearsActive] is non-null, its value always wins. When `null` and
  /// [trackAppLifecycle] is `true` (the default), tracks
  /// [WidgetsBindingObserver.didChangeAppLifecycleState] so inactive/background
  /// windows dim automatically.
  const GlassWindowActivityScope({
    required this.child,
    this.appearsActive,
    this.trackAppLifecycle = true,
    super.key,
  });

  /// Explicit override for whether this window appears active.
  ///
  /// When `null`, follows [AppLifecycleState] when [trackAppLifecycle] is
  /// `true` (defaulting to `true` when [trackAppLifecycle] is `false`).
  final bool? appearsActive;

  /// Whether to observe [WidgetsBindingObserver.didChangeAppLifecycleState]
  /// when [appearsActive] is `null`. Defaults to `true`.
  final bool trackAppLifecycle;

  /// The widget subtree that reads window activity state.
  final Widget child;

  /// Specular rim-light retention factor for inactive windows.
  static const double inactiveRimLightFactor = 0.35;

  /// Specular key-light retention factor for inactive windows.
  static const double inactiveLightIntensityFactor = 0.35;

  /// Bevel thickness (refraction) retention factor for inactive windows.
  static const double inactiveThicknessFactor = 0.45;

  /// Fraction by which saturation relaxes toward neutral (`1.0`) when inactive.
  static const double inactiveSaturationRelaxation = 0.55;

  /// Returns whether the nearest enclosing [GlassWindowActivityScope] appears
  /// active, defaulting to `true` when no scope is in the widget tree.
  static bool appearsActiveOf(BuildContext context) {
    return maybeAppearsActiveOf(context) ?? true;
  }

  /// Returns the nearest enclosing [GlassWindowActivityScope]'s active state,
  /// or `null` when no scope is present in the widget tree.
  static bool? maybeAppearsActiveOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_InheritedGlassWindowActivity>()
        ?.appearsActive;
  }

  /// Attenuates [settings] into the calmer frosted appearance Apple renders
  /// for inactive macOS / iPadOS windows (`appearsActive == false`).
  ///
  /// Preserves backdrop blur, frost cloud, base tint, shadows, and visibility
  /// while attenuating specular rim/key light, chromatic aberration, bevel
  /// refraction, and excess saturation with zero extra shader passes.
  static LiquidGlassSettings attenuateSettings(LiquidGlassSettings settings) {
    return settings.copyWith(
      rimLight: settings.rimLight * inactiveRimLightFactor,
      lightIntensity: settings.lightIntensity * inactiveLightIntensityFactor,
      chromaticAberration: 0.0,
      thickness: settings.thickness * inactiveThicknessFactor,
      saturation: lerpDouble(
        settings.saturation,
        1.0,
        inactiveSaturationRelaxation,
      )!,
    );
  }

  @override
  State<GlassWindowActivityScope> createState() =>
      _GlassWindowActivityScopeState();
}

class _GlassWindowActivityScopeState extends State<GlassWindowActivityScope>
    with WidgetsBindingObserver {
  bool _lifecycleActive = true;
  bool _observing = false;

  static bool _isActiveLifecycle(AppLifecycleState? state) =>
      state == null || state == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    _lifecycleActive =
        _isActiveLifecycle(WidgetsBinding.instance.lifecycleState);
    _syncObserver();
  }

  @override
  void didUpdateWidget(covariant GlassWindowActivityScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appearsActive != widget.appearsActive ||
        oldWidget.trackAppLifecycle != widget.trackAppLifecycle) {
      _syncObserver();
    }
  }

  void _syncObserver() {
    final shouldObserve =
        widget.appearsActive == null && widget.trackAppLifecycle;
    if (shouldObserve && !_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
      _lifecycleActive =
          _isActiveLifecycle(WidgetsBinding.instance.lifecycleState);
    } else if (!shouldObserve && _observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final nextActive = _isActiveLifecycle(state);
    if (nextActive != _lifecycleActive && mounted) {
      setState(() => _lifecycleActive = nextActive);
    }
  }

  @override
  void dispose() {
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.appearsActive ??
        (widget.trackAppLifecycle ? _lifecycleActive : true);
    return _InheritedGlassWindowActivity(
      appearsActive: active,
      child: widget.child,
    );
  }
}

class _InheritedGlassWindowActivity extends InheritedWidget {
  const _InheritedGlassWindowActivity({
    required this.appearsActive,
    required super.child,
  });

  final bool appearsActive;

  @override
  bool updateShouldNotify(_InheritedGlassWindowActivity oldWidget) =>
      appearsActive != oldWidget.appearsActive;
}

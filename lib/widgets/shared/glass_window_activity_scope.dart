import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../../src/renderer/liquid_glass_renderer.dart';

/// Propagates window active focus state (`appearsActive`) to descendant glass
/// surfaces, mirroring SwiftUI's `@Environment(\.appearsActive)` on iPadOS 27
/// and macOS 27.
///
/// Calibrated directly against live macOS 27.0.1 (`Build 26A434`)
/// `NSGlassEffectView` active vs. inactive captures in Light and Dark mode:
/// when a window loses focus (`appearsActive == false`), native Liquid Glass
/// collapses its specular rim highlights (`rimLight`), directional/Fresnel
/// specular terms, chromatic dispersion, and exterior drop shadow to `0`, and
/// relaxes its face veil and saturation into a calmer resting state while
/// keeping backdrop blur, edge refraction dome (`thickness`), and the outer
/// hairline border (`rimShade`) live.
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
  ///
  /// Live macOS 27.0.1 `NSGlassEffectView` captures show the top and bottom
  /// specular rim lift collapses completely (`+11..+29` Light / `+40..+42`
  /// Dark → `0.0` RGB delta) when a window becomes inactive.
  static const double inactiveRimLightFactor = 0.0;

  /// Specular key-light retention factor for inactive windows.
  static const double inactiveLightIntensityFactor = 0.0;

  /// Retention factor applied to [LiquidGlassSettings.glassColor] alpha when
  /// inactive, matching the calmer translucent face veil measured on live
  /// macOS 27.0.1 `NSGlassEffectView` while keeping CoreAnimation face tone
  /// (`resolveGlassFaceOptics`) smoothly active.
  static const double inactiveGlassColorAlphaFactor = 0.72;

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

  /// Attenuates [settings] into the calmer resting appearance Apple renders
  /// for inactive macOS 27 / iPadOS 27 windows (`appearsActive == false`).
  ///
  /// Collapses specular highlights (`rimLight`, `lightIntensity`,
  /// `fresnelStrength`, `ambientStrength`, `ambientRim`), chromatic aberration,
  /// and exterior drop shadows to `0`, and relaxes `glassColor` veil opacity
  /// and saturation toward neutral while keeping backdrop blur, frost cloud,
  /// outer hairline border (`rimShade`), and adaptive edge refraction
  /// (`thickness`) live with zero extra shader passes.
  static LiquidGlassSettings attenuateSettings(LiquidGlassSettings settings) {
    return settings.copyWith(
      rimLight: settings.rimLight * inactiveRimLightFactor,
      lightIntensity: settings.lightIntensity * inactiveLightIntensityFactor,
      fresnelStrength: 0.0,
      ambientStrength: 0.0,
      ambientRim: 0.0,
      chromaticAberration: 0.0,
      shadow: const <BoxShadow>[],
      shadowElevation: 0.0,
      glassColor: settings.glassColor.withValues(
        alpha: settings.glassColor.a * inactiveGlassColorAlphaFactor,
      ),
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

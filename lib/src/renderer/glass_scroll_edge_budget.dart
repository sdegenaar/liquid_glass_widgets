import 'package:flutter/widgets.dart';

/// Scope-local reference counter for mounted, visible
/// `GlassScrollEdgeStyle.blur` overlays.
///
/// Owned by a `GlassAdaptiveScope` state instance and passed down via
/// [GlassScrollEdgeBudget] so the scope's `GlassQualityAdapter` only spends a
/// degradation step shedding scroll-edge blur when at least one blur strip is
/// actually active in its subtree.
class GlassScrollEdgeBlurTracker {
  int _activeCount = 0;

  /// Number of active `GlassScrollEdgeStyle.blur` overlays currently mounted
  /// under this scope.
  int get activeCount => _activeCount;

  /// Whether at least one `GlassScrollEdgeStyle.blur` overlay is currently
  /// active under this scope.
  bool get hasActiveBlur => _activeCount > 0;

  /// Registers an active `GlassScrollEdgeStyle.blur` overlay.
  void register() {
    _activeCount++;
  }

  /// Unregisters a previously registered `GlassScrollEdgeStyle.blur` overlay.
  void unregister() {
    if (_activeCount > 0) _activeCount--;
  }
}

/// Tells `GlassScrollEdgeEffect` overlays in its subtree whether
/// `GlassScrollEdgeStyle.blur` may render `ProgressiveBlur`.
///
/// `GlassAdaptiveScope` publishes this as a dedicated [InheritedWidget]
/// (separate from `GlassAdaptiveScopeData` and `GlassFrostBudget`) so toggling
/// scroll-edge blur `blur ↔ soft` rebuilds only the edge overlays and zero
/// glass surfaces — and unrelated `GlassAdaptiveScopeData` changes (such as
/// `phase` or `frostEnabled`) do not wake `GlassScrollEdgeEffect`.
class GlassScrollEdgeBudget extends InheritedWidget {
  /// Allows or forbids `GlassScrollEdgeStyle.blur` for descendants of [child].
  const GlassScrollEdgeBudget({
    required this.blurEnabled,
    this.tracker,
    required super.child,
    super.key,
  });

  /// Whether `GlassScrollEdgeStyle.blur` may render `ProgressiveBlur`.
  ///
  /// `false` once the enclosing `GlassAdaptiveScope` sheds scroll-edge blur or
  /// steps down to `GlassQuality.minimal`, degrading `.blur` to `.soft`.
  final bool blurEnabled;

  /// Scope-local tracker that counts active `GlassScrollEdgeStyle.blur`
  /// overlays in this subtree.
  final GlassScrollEdgeBlurTracker? tracker;

  /// Whether the nearest [GlassScrollEdgeBudget] allows
  /// `GlassScrollEdgeStyle.blur`; `true` when no budget ancestor is present.
  static bool blurEnabledOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<GlassScrollEdgeBudget>()
          ?.blurEnabled ??
      true;

  /// Returns the nearest scope's [GlassScrollEdgeBlurTracker], if any, without
  /// registering a rebuild dependency.
  static GlassScrollEdgeBlurTracker? trackerOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<GlassScrollEdgeBudget>()?.tracker;

  @override
  bool updateShouldNotify(GlassScrollEdgeBudget oldWidget) =>
      blurEnabled != oldWidget.blurEnabled ||
      !identical(tracker, oldWidget.tracker);
}

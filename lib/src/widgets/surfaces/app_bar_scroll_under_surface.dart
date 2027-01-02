// ignore_for_file: public_member_api_docs
// Internal: iOS 27 scroll-under blurred surface and GlassScaffold coordination
// for [GlassAppBar] and [GlassAppBar.pinned].
//
// Calibrated against live iOS 27.0 and iOS 26.0 simulators (`UIKit`
// `UINavigationController` and `SwiftUI` `NavigationStack`):
//
// - On iOS 26.0, `.automatic` resolves to `.soft` (`_UIScrollPocket`, graduated
//   variable blur extending ~65 pt below the bar, no bottom border).
// - On iOS 27.0, `.automatic` resolves to `.hard` (`UIKit.ScrollEdgeEffectView`,
//   spanning exact status-bar + nav-bar bounds, `alpha = 0` at scroll offset 0,
//   full-width backdrop blur with a subtle airy frost veil that preserves vivid
//   wallpapers, and a 1-physical-pixel (`1 / devicePixelRatio`) hairline bottom
//   border at `#000000 @ 0.10` in light mode and `#FFFFFF @ 0.10` in dark mode).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, ValueListenable, defaultTargetPlatform, kIsWeb;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';

import '../../renderer/glass_backdrop_group.dart';
import '../../renderer/glass_backdrop_group_boundary.dart'
    show GlassBackdropHoistOptOut, GlassBackdropHoistSlot;
import '../../renderer/liquid_glass_renderer.dart' show GlassMaterializeScope;
import '../../utils/ios_accessibility_bridge.dart';
import '../../../theme/glass_theme.dart';
import '../../../theme/glass_theme_helpers.dart';
import '../../../types/glass_quality.dart';
import '../../../types/glass_style.dart';
import '../../../widgets/shared/glass_accessibility_scope.dart';
import '../../../widgets/shared/glass_adaptive_scope.dart';
import '../../../widgets/shared/glass_isolation_scope.dart';
import '../../../widgets/surfaces/glass_app_bar.dart'
    show GlassAppBarSurfaceStyle;
import '../../../widgets/surfaces/shared/glass_bar_minimize_behavior.dart';
import '../../../widgets/surfaces/shared/tab_bar_minimize_controller.dart'
    show GlassTabBarMinimizeController;

/// Height of the scroll-under surface below the status bar on iOS 27.
///
/// A `UINavigationBar` is 54 pt high: its 44 pt buttons sit at the top, and the
/// surface with its hairline ends 10 pt below them (iOS 27.0 and 27.3).
const double kGlassAppBarSurfaceHeight = 54.0;

/// How far the scroll-under surface reaches below a toolbar row of
/// [toolbarHeight], so a standard row gets a [kGlassAppBarSurfaceHeight]
/// surface without the bar itself growing or its content moving.
///
/// Zero for rows shorter than the standard 44 pt, which are compact on purpose,
/// for bars with a [hasBottom] widget, which ends the bar itself, and for a
/// surface that is [alwaysVisible], since it would cover the top of the content
/// at rest.
double resolveGlassAppBarSurfaceOverhang({
  required double toolbarHeight,
  required bool hasBottom,
  required bool alwaysVisible,
}) {
  if (hasBottom || alwaysVisible || toolbarHeight < 44.0) return 0.0;
  return math.max(0.0, kGlassAppBarSurfaceHeight - toolbarHeight);
}

/// Default scroll distance (in logical pixels) over which the scroll-under
/// surface fades from transparent to full strength, matching
/// `CupertinoNavigationBar.automaticBackgroundVisibility`.
const double kGlassAppBarSurfaceAppearanceExtent = 10.0;

/// Default Gaussian blur sigma (in logical pixels) for
/// [GlassAppBarSurfaceStyle.fullBlur] when fully scrolled under.
const double kGlassAppBarBackdropBlurSigma = 20.0;

/// Light-mode translucent frost tint for [GlassAppBarSurfaceStyle.fullBlur].
///
/// Airy enough to preserve vivid wallpapers (matching iOS 27's
/// `ScrollEdgeEffectView`) while producing crisp frosted separation over light
/// pages when paired with the Gaussian blur.
const Color kGlassAppBarBlurTintLight = Color(0x38FFFFFF);

/// Dark-mode translucent frost tint for [GlassAppBarSurfaceStyle.fullBlur].
const Color kGlassAppBarBlurTintDark = Color(0x4D1C1C1E);

/// High-opacity light fallback fill when Reduce Transparency is active.
const Color kGlassAppBarReduceTransparencyTintLight = Color(0xF5F8F8F8);

/// High-opacity dark fallback fill when Reduce Transparency is active.
const Color kGlassAppBarReduceTransparencyTintDark = Color(0xF51C1C1E);

/// Light-mode minimum translucent tint alpha when [GlassAdaptiveScope]
/// degrades to [GlassQuality.minimal] and skips the scroll-under
/// [BackdropFilter].
const double kGlassAppBarMinimalTintAlphaLight = 0.90;

/// Dark-mode minimum translucent tint alpha when [GlassAdaptiveScope]
/// degrades to [GlassQuality.minimal] and skips the scroll-under
/// [BackdropFilter].
const double kGlassAppBarMinimalTintAlphaDark = 0.88;

/// Light-mode hairline bottom border colour measured from iOS 27.0
/// `UIKit.ScrollEdgeEffectView` (`#000000 @ 0.10`).
const Color kGlassAppBarHairlineLight = Color(0x1A000000);

/// Dark-mode hairline bottom border colour measured from iOS 27.0
/// `UIKit.ScrollEdgeEffectView` (`#FFFFFF @ 0.10`).
const Color kGlassAppBarHairlineDark = Color(0x1AFFFFFF);

/// Higher-contrast light hairline colour used under Reduce Transparency.
const Color kGlassAppBarHairlineHighContrastLight = Color(0x40000000);

/// Higher-contrast dark hairline colour used under Reduce Transparency.
const Color kGlassAppBarHairlineHighContrastDark = Color(0x40FFFFFF);

/// Resolves whether a [GlassAppBar] should render the iOS 27 scroll-under
/// full-blur surface.
///
/// Shared between [GlassScaffold] (to suppress its default `.soft` top edge
/// fade and avoid double-edge artifacts) and [GlassAppBar] (to decide whether
/// to mount [GlassAppBarScrollUnderSurface]).
bool resolveGlassAppBarUsesFullBlur({
  required GlassAppBarSurfaceStyle surfaceStyle,
  required Color backgroundColor,
  required GlassStyle glassStyle,
  required bool inDuoStripOrStatusRow,
  required bool scaffoldExplicitTopEdge,
}) {
  if (inDuoStripOrStatusRow) return false;
  return switch (surfaceStyle) {
    GlassAppBarSurfaceStyle.transparent => false,
    GlassAppBarSurfaceStyle.fullBlur => true,
    GlassAppBarSurfaceStyle.automatic => backgroundColor.a == 0.0 &&
        glassStyle == GlassStyle.ios27 &&
        !scaffoldExplicitTopEdge,
  };
}

/// Internal scope published by [GlassScaffold] around its `appBar` slot so
/// [GlassAppBarSurfaceStyle.automatic] yields whenever the caller explicitly
/// customized [GlassScaffold]'s top scroll-edge effect or disabled
/// [GlassScaffold.extendBody] (so content never scrolls behind the bar).
class GlassScaffoldTopEdgePolicy extends InheritedWidget {
  const GlassScaffoldTopEdgePolicy({
    super.key,
    required this.suppressAutomaticFullBlur,
    required super.child,
  });

  final bool suppressAutomaticFullBlur;

  static bool suppressesAutomaticFullBlurOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<GlassScaffoldTopEdgePolicy>()
            ?.suppressAutomaticFullBlur ??
        false;
  }

  @override
  bool updateShouldNotify(GlassScaffoldTopEdgePolicy oldWidget) =>
      suppressAutomaticFullBlur != oldWidget.suppressAutomaticFullBlur;
}

Color _resolveColorForBrightness(
  Color color,
  BuildContext context, {
  required Brightness brightness,
}) {
  if (color is! CupertinoDynamicColor) return color;
  final cupertinoBrightness = CupertinoTheme.maybeBrightnessOf(context);
  if (cupertinoBrightness == brightness) {
    return CupertinoDynamicColor.resolve(color, context);
  }
  final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
  final elevated = CupertinoUserInterfaceLevel.maybeOf(context) ==
      CupertinoUserInterfaceLevelData.elevated;
  final isDark = brightness == Brightness.dark;
  return switch ((isDark, highContrast, elevated)) {
    (false, false, false) => color.color,
    (true, false, false) => color.darkColor,
    (false, true, false) => color.highContrastColor,
    (true, true, false) => color.darkHighContrastColor,
    (false, false, true) => color.elevatedColor,
    (true, false, true) => color.darkElevatedColor,
    (false, true, true) => color.highContrastElevatedColor,
    (true, true, true) => color.darkHighContrastElevatedColor,
  };
}

double _extentUnderBarFromMetrics(ScrollMetrics metrics) {
  if (metrics.axis != Axis.vertical) return 0.0;
  final double extent = switch (metrics.axisDirection) {
    AxisDirection.down => metrics.extentBefore,
    AxisDirection.up => metrics.extentAfter,
    AxisDirection.left || AxisDirection.right => 0.0,
  };
  return extent > 0.0 ? extent : 0.0;
}

double _extentUnderBarFromController(ScrollController controller) {
  if (!controller.hasClients) return 0.0;
  double maxExtent = 0.0;
  for (final ScrollPosition position in controller.positions) {
    if (!position.hasPixels || !position.hasContentDimensions) continue;
    final double extent = _extentUnderBarFromMetrics(position);
    if (extent > maxExtent) maxExtent = extent;
  }
  return maxExtent;
}

double _computeScrollUnderVisibility({
  required bool automaticVisibility,
  required double extentUnderBar,
  required double appearanceExtent,
}) {
  if (!automaticVisibility) return 1.0;
  if (appearanceExtent <= 0.0) return extentUnderBar > 0.0 ? 1.0 : 0.0;
  return (extentUnderBar / appearanceExtent).clamp(0.0, 1.0);
}

ScrollPosition? _positionForScrollNotification(
  ScrollNotification notification,
) {
  final BuildContext? ctx = notification.context;
  if (ctx == null || !ctx.mounted) return null;
  if (ctx is StatefulElement && ctx.state is ScrollableState) {
    return (ctx.state as ScrollableState).position;
  }
  return Scrollable.maybeOf(ctx)?.position;
}

bool _controllerOwnsNotification(
  ScrollController controller,
  ScrollNotification notification,
) {
  if (!controller.hasClients) return false;
  final ScrollPosition? position = _positionForScrollNotification(notification);
  if (position == null) return false;
  for (final ScrollPosition attached in controller.positions) {
    if (identical(attached, position)) return true;
  }
  return false;
}

/// Sibling background surface painted behind [GlassAppBar]'s content and glass
/// buttons when [GlassAppBarSurfaceStyle.fullBlur] is active.
///
/// When [scrollController] is provided, reads the live scroll extent directly
/// on mount, update, and scroll changes (and accepts only scroll-metrics
/// notifications owned by [scrollController]'s attached positions). Otherwise
/// subscribes to the enclosing [ScrollNotificationObserver] filtered by
/// [notificationPredicate]. Updates only its own [ValueListenableBuilder]
/// during the `0..appearanceExtent` scroll ramp — zero rebuilds on
/// [GlassAppBar] itself, zero `BackdropFilter` mounted at scroll offset 0,
/// and zero rebuilds once fully scrolled under.
class GlassAppBarScrollUnderSurface extends StatefulWidget {
  const GlassAppBarScrollUnderSurface({
    super.key,
    required this.automaticVisibility,
    required this.appearanceExtent,
    required this.blurSigma,
    required this.tint,
    required this.bottomBorder,
    required this.notificationPredicate,
    this.scrollController,
    this.onSurfaceActiveChanged,
  });

  final bool automaticVisibility;
  final double appearanceExtent;
  final double blurSigma;
  final Color? tint;
  final BorderSide? bottomBorder;
  final ScrollNotificationPredicate notificationPredicate;
  final ScrollController? scrollController;

  /// Fired strictly when the surface crosses `visibility == 0.0 ↔ > 0.0` so
  /// [GlassAppBarBackdropHost] can hoist bar chrome into the enclosing
  /// [GlassScaffold] at rest (scroll offset 0) and isolate it into a local
  /// hoisted [GlassBackdropGroup] above this surface while scrolled.
  final ValueChanged<bool>? onSurfaceActiveChanged;

  @override
  State<GlassAppBarScrollUnderSurface> createState() =>
      _GlassAppBarScrollUnderSurfaceState();
}

class _GlassAppBarScrollUnderSurfaceState
    extends State<GlassAppBarScrollUnderSurface> {
  ScrollNotificationObserverState? _scrollNotificationObserver;
  ScrollController? _attachedScrollController;
  late final ValueNotifier<double> _visibility;
  late bool _lastReportedActive;
  double _lastExtentUnderBar = 0.0;
  bool _postFrameSyncScheduled = false;
  bool _observingIosAccessibility = false;

  void _handleIosAccessibilityChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      IosAccessibilityBridge.instance
          .addListener(_handleIosAccessibilityChanged);
      _observingIosAccessibility = true;
    }
    final ScrollController? controller =
        widget.automaticVisibility ? widget.scrollController : null;
    _lastExtentUnderBar =
        controller != null ? _extentUnderBarFromController(controller) : 0.0;
    final double initialVisibility = _computeScrollUnderVisibility(
      automaticVisibility: widget.automaticVisibility,
      extentUnderBar: _lastExtentUnderBar,
      appearanceExtent: widget.appearanceExtent,
    );
    _visibility = ValueNotifier<double>(initialVisibility);
    _lastReportedActive = initialVisibility > 0.0;
    _syncScrollController();
    if (controller != null) {
      _schedulePostFrameControllerSync();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncScrollObserver();
  }

  @override
  void didUpdateWidget(GlassAppBarScrollUnderSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool automaticChanged =
        widget.automaticVisibility != oldWidget.automaticVisibility;
    final bool controllerChanged =
        !identical(widget.scrollController, oldWidget.scrollController);
    final bool extentChanged =
        widget.appearanceExtent != oldWidget.appearanceExtent;

    if (automaticChanged) {
      _syncScrollObserver();
    }
    if (automaticChanged || controllerChanged) {
      _syncScrollController();
    }
    if (controllerChanged ||
        (automaticChanged &&
            widget.automaticVisibility &&
            widget.scrollController != null)) {
      final ScrollController? controller =
          widget.automaticVisibility ? widget.scrollController : null;
      _lastExtentUnderBar =
          controller != null ? _extentUnderBarFromController(controller) : 0.0;
      if (controller != null) {
        _schedulePostFrameControllerSync();
      }
    }
    if (automaticChanged || controllerChanged || extentChanged) {
      _recomputeVisibility(notifyActive: false);
      _lastReportedActive = _visibility.value > 0.0;
    }
  }

  void _syncScrollObserver() {
    final ScrollNotificationObserverState? nextObserver =
        widget.automaticVisibility
            ? ScrollNotificationObserver.maybeOf(context)
            : null;
    if (nextObserver == _scrollNotificationObserver) return;
    _scrollNotificationObserver?.removeListener(_handleScrollNotification);
    _scrollNotificationObserver = nextObserver;
    _scrollNotificationObserver?.addListener(_handleScrollNotification);
  }

  void _syncScrollController() {
    final ScrollController? nextController =
        widget.automaticVisibility ? widget.scrollController : null;
    if (identical(nextController, _attachedScrollController)) return;
    _attachedScrollController?.removeListener(_handleScrollControllerChanged);
    _attachedScrollController = nextController;
    _attachedScrollController?.addListener(_handleScrollControllerChanged);
  }

  void _schedulePostFrameControllerSync() {
    if (_postFrameSyncScheduled) return;
    _postFrameSyncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _postFrameSyncScheduled = false;
      if (!mounted || !widget.automaticVisibility) return;
      if (widget.scrollController == null) return;
      _syncFromScrollController();
    });
  }

  void _handleScrollControllerChanged() {
    if (!mounted || !widget.automaticVisibility) return;
    _syncFromScrollController();
  }

  void _syncFromScrollController() {
    final ScrollController? controller = widget.scrollController;
    if (controller == null) return;
    _lastExtentUnderBar = _extentUnderBarFromController(controller);
    _recomputeVisibility();
  }

  void _handleScrollNotification(ScrollNotification notification) {
    if (!widget.automaticVisibility) return;
    if (notification is! ScrollUpdateNotification) return;
    final ScrollController? controller = widget.scrollController;
    if (controller != null) {
      // ScrollController's direct listener already handles every pixel change
      // in O(1); only inspect metrics-only updates (ScrollMetricsNotification
      // converted via asScrollUpdate() with scrollDelta == null) so 120 Hz
      // scrolling never walks the Element tree or recomputes twice.
      if (notification.scrollDelta != null) return;
      if (!_controllerOwnsNotification(controller, notification)) return;
      _syncFromScrollController();
      return;
    }
    if (!widget.notificationPredicate(notification)) return;
    final ScrollMetrics metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return;

    _lastExtentUnderBar = _extentUnderBarFromMetrics(metrics);
    _recomputeVisibility();
  }

  void _recomputeVisibility({bool notifyActive = true}) {
    final double next = _computeScrollUnderVisibility(
      automaticVisibility: widget.automaticVisibility,
      extentUnderBar: _lastExtentUnderBar,
      appearanceExtent: widget.appearanceExtent,
    );
    final double current = _visibility.value;
    if ((next - current).abs() > 1e-4 ||
        (next > 0.0) != (current > 0.0) ||
        (next == 1.0 && current != 1.0)) {
      _visibility.value = next;
    }
    if (!notifyActive) return;
    final bool nextActive = _visibility.value > 0.0;
    if (nextActive != _lastReportedActive) {
      _lastReportedActive = nextActive;
      final callback = widget.onSurfaceActiveChanged;
      if (callback != null) {
        if (SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
          SchedulerBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.onSurfaceActiveChanged?.call(_lastReportedActive);
            }
          });
        } else {
          callback(nextActive);
        }
      }
    }
  }

  @override
  void dispose() {
    if (_observingIosAccessibility) {
      IosAccessibilityBridge.instance
          .removeListener(_handleIosAccessibilityChanged);
      _observingIosAccessibility = false;
    }
    _attachedScrollController?.removeListener(_handleScrollControllerChanged);
    _attachedScrollController = null;
    _scrollNotificationObserver?.removeListener(_handleScrollNotification);
    _scrollNotificationObserver = null;
    _visibility.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Brightness brightness = GlassTheme.brightnessOf(context);
    final bool isDark = brightness == Brightness.dark;
    final bool reduceTransparency =
        GlassAccessibilityData.of(context).reduceTransparency;
    final GlassAdaptiveScopeData? adaptiveData =
        GlassAdaptiveScopeData.maybeOf(context);
    final bool adaptiveDropsBlur =
        adaptiveData?.effectiveQuality == GlassQuality.minimal &&
            widget.blurSigma > 0.0;
    final bool skipBackdropBlur = reduceTransparency || adaptiveDropsBlur;
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final double hairlineWidth = dpr > 0.0 ? 1.0 / dpr : 0.5;

    final Color? explicitTint = widget.tint == null
        ? null
        : _resolveColorForBrightness(
            widget.tint!,
            context,
            brightness: brightness,
          );
    final Color baseTint;
    if (reduceTransparency) {
      if (explicitTint != null) {
        baseTint = explicitTint.withValues(
          alpha: math.max(explicitTint.a, 0.96),
        );
      } else {
        baseTint = isDark
            ? kGlassAppBarReduceTransparencyTintDark
            : kGlassAppBarReduceTransparencyTintLight;
      }
    } else if (adaptiveDropsBlur) {
      final Color rawTint = explicitTint ??
          (isDark ? kGlassAppBarBlurTintDark : kGlassAppBarBlurTintLight);
      final double minAlpha = adaptiveData?.minimalOpacity ??
          (isDark
              ? kGlassAppBarMinimalTintAlphaDark
              : kGlassAppBarMinimalTintAlphaLight);
      baseTint = GlassThemeHelpers.applyMinimalOpacityFloor(
        rawTint,
        isDark: isDark,
        minAlpha: minAlpha,
      );
    } else {
      baseTint = explicitTint ??
          (isDark ? kGlassAppBarBlurTintDark : kGlassAppBarBlurTintLight);
    }

    final BorderSide? explicitBorder = widget.bottomBorder;
    final BorderSide resolvedBorderSide;
    if (explicitBorder != null && explicitBorder.style == BorderStyle.none) {
      resolvedBorderSide = BorderSide.none;
    } else if (explicitBorder != null) {
      resolvedBorderSide = explicitBorder.copyWith(
        color: _resolveColorForBrightness(
          explicitBorder.color,
          context,
          brightness: brightness,
        ),
        width:
            explicitBorder.width == 0.0 ? hairlineWidth : explicitBorder.width,
      );
    } else {
      final Color hairlineColor = reduceTransparency
          ? (isDark
              ? kGlassAppBarHairlineHighContrastDark
              : kGlassAppBarHairlineHighContrastLight)
          : (isDark ? kGlassAppBarHairlineDark : kGlassAppBarHairlineLight);
      resolvedBorderSide = BorderSide(
        color: hairlineColor,
        width: hairlineWidth,
      );
    }

    final double materializeGlass =
        GlassMaterializeScope.maybeOf(context)?.glassProgress ?? 1.0;

    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: _visibility,
        builder: (context, rawVisibility, _) {
          final double visibility =
              (rawVisibility * materializeGlass).clamp(0.0, 1.0);
          if (visibility <= 0.0) return const SizedBox.shrink();

          final Color effectiveTint = baseTint.withValues(
            alpha: baseTint.a * visibility,
          );
          final Border? effectiveBorder = resolvedBorderSide == BorderSide.none
              ? null
              : Border(
                  bottom: resolvedBorderSide.copyWith(
                    color: resolvedBorderSide.color.withValues(
                      alpha: resolvedBorderSide.color.a * visibility,
                    ),
                  ),
                );

          final Widget decorated = DecoratedBox(
            decoration: BoxDecoration(
              color: effectiveTint,
              border: effectiveBorder,
            ),
            child: const SizedBox.expand(),
          );

          final double sigma =
              skipBackdropBlur ? 0.0 : widget.blurSigma * visibility;
          if (sigma <= 0.0) {
            return decorated;
          }

          return ClipRect(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: sigma,
                sigmaY: sigma,
                tileMode: ui.TileMode.clamp,
              ),
              child: decorated,
            ),
          );
        },
      ),
    );
  }
}

/// Coordinates [GlassAppBar]'s optional scroll-under blur surface with its
/// [GlassBackdropGroup] and scoped Pass-1 hoisting without remounting
/// [content]:
///
/// - When the scroll-under surface is inactive (scroll offset 0 under
///   `automaticSurfaceVisibility: true`, or non-fullBlur styles) and an
///   enclosing [GlassBackdropGroup] exists (such as [GlassScaffold]), bar
///   buttons join the enclosing group and hoist into its slot — sharing 2
///   full-screen copies across both top and bottom chrome.
/// - While the scroll-under blur is visible (or when standalone with no
///   enclosing group), [GlassAppBar] starts its own local [GlassBackdropGroup]
///   with a local [GlassBackdropHoistSlot] positioned *above*
///   [GlassAppBarScrollUnderSurface] so all bar buttons sample the live
///   blurred surface AND still hoist Pass 1 + share Pass 2 `glassKey`.
class GlassAppBarBackdropHost extends StatefulWidget {
  const GlassAppBarBackdropHost({
    super.key,
    required this.usesFullBlur,
    this.surfaceOverhang = 0.0,
    required this.automaticSurfaceVisibility,
    required this.surfaceAppearanceExtent,
    required this.backdropBlurSigma,
    required this.backdropTint,
    required this.bottomBorder,
    required this.notificationPredicate,
    this.scrollController,
    required this.groupBackdrop,
    required this.hasOpaqueBackground,
    required this.content,
  });

  final bool usesFullBlur;

  /// How far the surface is painted below the bar's own bounds.
  final double surfaceOverhang;
  final bool automaticSurfaceVisibility;
  final double surfaceAppearanceExtent;
  final double backdropBlurSigma;
  final Color? backdropTint;
  final BorderSide? bottomBorder;
  final ScrollNotificationPredicate notificationPredicate;
  final ScrollController? scrollController;
  final bool groupBackdrop;
  final bool hasOpaqueBackground;
  final Widget content;

  @override
  State<GlassAppBarBackdropHost> createState() =>
      _GlassAppBarBackdropHostState();
}

class _GlassAppBarBackdropHostState extends State<GlassAppBarBackdropHost> {
  bool _scrolledUnder = false;

  bool _initialScrolledUnder() {
    if (!widget.usesFullBlur || !widget.automaticSurfaceVisibility) {
      return false;
    }
    final ScrollController? controller = widget.scrollController;
    if (controller == null) return false;
    return _computeScrollUnderVisibility(
          automaticVisibility: true,
          extentUnderBar: _extentUnderBarFromController(controller),
          appearanceExtent: widget.surfaceAppearanceExtent,
        ) >
        0.0;
  }

  @override
  void initState() {
    super.initState();
    _scrolledUnder = _initialScrolledUnder();
  }

  @override
  void didUpdateWidget(GlassAppBarBackdropHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.usesFullBlur) {
      _scrolledUnder = false;
    } else if (!identical(
            widget.scrollController, oldWidget.scrollController) ||
        (!oldWidget.usesFullBlur && widget.usesFullBlur) ||
        (widget.automaticSurfaceVisibility &&
            !oldWidget.automaticSurfaceVisibility)) {
      _scrolledUnder = _initialScrolledUnder();
    }
  }

  void _handleSurfaceActiveChanged(bool active) {
    if (!mounted || _scrolledUnder == active) return;
    setState(() => _scrolledUnder = active);
  }

  @override
  Widget build(BuildContext context) {
    final bool isolateForBlur = widget.usesFullBlur &&
        (!widget.automaticSurfaceVisibility || _scrolledUnder);
    final bool hasEnclosing = GlassBackdropGroup.keyOf(context) != null;
    final bool startsLocalGroup =
        widget.groupBackdrop && (isolateForBlur || !hasEnclosing);
    final bool hoistOptedOut = widget.hasOpaqueBackground;

    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        if (widget.usesFullBlur)
          Positioned(
            key: const ValueKey('glass_app_bar_scroll_under_surface'),
            top: 0,
            left: 0,
            right: 0,
            bottom: -widget.surfaceOverhang,
            child: GlassAppBarScrollUnderSurface(
              automaticVisibility: widget.automaticSurfaceVisibility,
              appearanceExtent: widget.surfaceAppearanceExtent,
              blurSigma: widget.backdropBlurSigma,
              tint: widget.backdropTint,
              bottomBorder: widget.bottomBorder,
              notificationPredicate: widget.notificationPredicate,
              scrollController: widget.scrollController,
              onSurfaceActiveChanged: _handleSurfaceActiveChanged,
            ),
          ),
        KeyedSubtree(
          key: const ValueKey('glass_app_bar_chrome'),
          child: GlassBackdropHoistOptOut(
            optedOut: hoistOptedOut,
            child: GlassIsolationScope(
              isolated: true,
              defaultQuality: GlassQuality.premium,
              child: GlassBackdropGroup(
                enabled: widget.groupBackdrop,
                joinEnclosing: !isolateForBlur,
                child: Stack(
                  fit: StackFit.passthrough,
                  clipBehavior: Clip.none,
                  children: [
                    if (startsLocalGroup && !hoistOptedOut)
                      const Positioned.fill(
                        key: ValueKey('glass_app_bar_backdrop_hoist'),
                        child: IgnorePointer(child: GlassBackdropHoistSlot()),
                      ),
                    KeyedSubtree(
                      key: const ValueKey('glass_app_bar_chrome_content'),
                      child: widget.content,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Drives iOS 27 `UIBarMinimization` / `.toolbarMinimizationBehavior(..., for:
/// .navigationBar)` for [GlassAppBar] and [GlassAppBar.pinned].
///
/// Observes either an explicit [scrollController] or the enclosing
/// [ScrollNotificationObserver] (filtered by [notificationPredicate]), applies
/// the same frame-rate-independent accumulated-distance scroll thresholds as
/// [GlassTabBarMinimizeController], honours
/// [GlassBarMinimizationRestoration.atScrollEdge] and Reduce Motion, and shares
/// its single [AnimationController] (`0.0` expanded → `1.0` minimized) with
/// both the in-route bar and hoisted [GlassNavPinnedHost] chrome.
class GlassAppBarMinimizationHost extends StatefulWidget {
  const GlassAppBarMinimizationHost({
    super.key,
    required this.behavior,
    required this.restoration,
    required this.notificationPredicate,
    required this.builder,
    this.scrollController,
    this.minimized,
    this.onMinimizedChanged,
  });

  final GlassBarMinimizeBehavior behavior;
  final GlassBarMinimizationRestoration restoration;
  final ScrollNotificationPredicate notificationPredicate;
  final ScrollController? scrollController;
  final bool? minimized;
  final ValueChanged<bool>? onMinimizedChanged;
  final Widget Function(
    BuildContext context,
    ValueListenable<double> minimizationProgress,
  ) builder;

  @override
  State<GlassAppBarMinimizationHost> createState() =>
      _GlassAppBarMinimizationHostState();
}

class _GlassAppBarMinimizationHostState
    extends State<GlassAppBarMinimizationHost>
    with SingleTickerProviderStateMixin {
  static const Duration _kMinimizeDuration = Duration(milliseconds: 260);

  late final AnimationController _anim;
  bool _minimized = false;
  bool _reduceMotion = false;
  double? _baseline;
  double _accumulated = 0.0;
  ScrollDirection _notificationDirection = ScrollDirection.idle;
  ScrollNotificationObserverState? _scrollObserver;

  GlassBarMinimizeBehavior get _resolvedBehavior =>
      widget.behavior == GlassBarMinimizeBehavior.automatic
          ? GlassBarMinimizeBehavior.never
          : widget.behavior;

  bool get _tracksScroll =>
      widget.minimized == null &&
      (_resolvedBehavior == GlassBarMinimizeBehavior.onScrollDown ||
          _resolvedBehavior == GlassBarMinimizeBehavior.onScrollUp);

  bool get _effectiveMinimized => widget.minimized ?? _minimized;

  @override
  void initState() {
    super.initState();
    _minimized = widget.minimized ?? false;
    _anim = AnimationController(
      vsync: this,
      duration: _kMinimizeDuration,
      value: _effectiveMinimized ? 1.0 : 0.0,
    );
    _attachScrollController(widget.scrollController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    _syncScrollObserver();
  }

  @override
  void didUpdateWidget(covariant GlassAppBarMinimizationHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scrollController, widget.scrollController)) {
      _detachScrollController(oldWidget.scrollController);
      _baseline = null;
      _accumulated = 0.0;
      _attachScrollController(widget.scrollController);
      _syncScrollObserver();
    }
    if (oldWidget.behavior != widget.behavior ||
        oldWidget.restoration != widget.restoration) {
      _baseline = null;
      _accumulated = 0.0;
      if (!_tracksScroll && widget.minimized == null) {
        _setMinimized(false, notifyCallback: false);
      }
      _syncScrollObserver();
    }
    if (oldWidget.minimized != widget.minimized) {
      if (widget.minimized != null) {
        _minimized = widget.minimized!;
        _animateTo(_minimized);
      } else if (!_tracksScroll) {
        _setMinimized(false, notifyCallback: false);
      }
      _syncScrollObserver();
    }
  }

  void _attachScrollController(ScrollController? controller) {
    controller?.addListener(_onControllerScroll);
  }

  void _detachScrollController(ScrollController? controller) {
    controller?.removeListener(_onControllerScroll);
  }

  void _syncScrollObserver() {
    final shouldObserve = _tracksScroll && widget.scrollController == null;
    final nextObserver =
        shouldObserve ? ScrollNotificationObserver.maybeOf(context) : null;
    if (identical(_scrollObserver, nextObserver)) return;
    _scrollObserver?.removeListener(_handleScrollNotification);
    _scrollObserver = nextObserver;
    _scrollObserver?.addListener(_handleScrollNotification);
  }

  void _onControllerScroll() {
    if (!mounted || !_tracksScroll) return;
    final controller = widget.scrollController;
    if (controller == null ||
        !controller.hasClients ||
        controller.positions.length != 1) {
      _baseline = null;
      _accumulated = 0.0;
      return;
    }
    final pos = controller.positions.single;
    if (!pos.hasContentDimensions || !pos.hasPixels) return;
    _handleSample(
      pixels: pos.pixels,
      minScrollExtent: pos.minScrollExtent,
      maxScrollExtent: pos.maxScrollExtent,
      viewportDimension: pos.viewportDimension,
      direction: pos.userScrollDirection,
      outOfRange: pos.outOfRange,
    );
  }

  void _handleScrollNotification(ScrollNotification notification) {
    if (!mounted || !_tracksScroll || widget.scrollController != null) return;
    if (!widget.notificationPredicate(notification)) return;
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return;
    if (notification is UserScrollNotification) {
      _notificationDirection = notification.direction;
      return;
    }
    if (notification is! ScrollUpdateNotification) return;
    _handleSample(
      pixels: metrics.pixels,
      minScrollExtent: metrics.minScrollExtent,
      maxScrollExtent: metrics.maxScrollExtent,
      viewportDimension: metrics.viewportDimension,
      direction: _notificationDirection,
      outOfRange: metrics.outOfRange,
    );
  }

  void _handleSample({
    required double pixels,
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
    required ScrollDirection direction,
    required bool outOfRange,
  }) {
    final previous = _baseline;
    _baseline = pixels;

    if (maxScrollExtent - minScrollExtent <
        GlassTabBarMinimizeController.kMinScrollableExtent) {
      _accumulated = 0.0;
      _setMinimized(false);
      return;
    }

    final bool atRestingEdge =
        _resolvedBehavior == GlassBarMinimizeBehavior.onScrollUp
            ? pixels >= maxScrollExtent
            : pixels <= minScrollExtent;
    if (atRestingEdge) {
      _accumulated = 0.0;
      _setMinimized(false);
      return;
    }

    if (previous == null) return;
    final delta = pixels - previous;
    if (direction == ScrollDirection.idle) {
      _accumulated = 0.0;
      return;
    }
    if (delta.abs() > viewportDimension * 0.5) {
      _accumulated = 0.0;
      return;
    }
    if (outOfRange) {
      _accumulated = 0.0;
      return;
    }

    final effective = _resolvedBehavior == GlassBarMinimizeBehavior.onScrollUp
        ? -delta
        : delta;
    if (effective == 0.0) return;
    if (effective.sign != _accumulated.sign) _accumulated = 0.0;
    _accumulated += effective;

    if (_accumulated >= GlassTabBarMinimizeController.kMinimizeThreshold) {
      _accumulated = 0.0;
      _setMinimized(true);
    } else if (_accumulated <=
        -GlassTabBarMinimizeController.kExpandThreshold) {
      _accumulated = 0.0;
      // UIBarMinimizationRestorationBehaviorAtScrollEdge is honoured alongside
      // onScrollDown: ignore reverse-scroll expansion and wait for scroll edge.
      final bool edgeOnlyRestore = _resolvedBehavior ==
              GlassBarMinimizeBehavior.onScrollDown &&
          widget.restoration == GlassBarMinimizationRestoration.atScrollEdge;
      if (!edgeOnlyRestore) {
        _setMinimized(false);
      }
    }
  }

  void _setMinimized(bool next, {bool notifyCallback = true}) {
    if (_minimized == next) return;
    _minimized = next;
    _animateTo(next);
    if (notifyCallback) {
      widget.onMinimizedChanged?.call(next);
    }
  }

  void _animateTo(bool minimized) {
    final target = minimized ? 1.0 : 0.0;
    if (_reduceMotion) {
      _anim.value = target;
    } else {
      _anim.animateTo(
        target,
        duration: _kMinimizeDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _detachScrollController(widget.scrollController);
    _scrollObserver?.removeListener(_handleScrollNotification);
    _scrollObserver = null;
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bar = widget.builder(context, _anim);
    final outer = GlassMaterializeScope.maybeOf(context);
    return ValueListenableBuilder<double>(
      valueListenable: _anim,
      child: bar,
      builder: (context, progress, child) {
        final clamped = progress.clamp(0.0, 1.0);
        final visible = (1.0 - clamped).clamp(0.0, 1.0);
        final hide = clamped > 0.5;
        // Keep the wrapper tree depth fixed across `0.0 ↔ 1.0` so toggling
        // minimization never remounts [child] (e.g. GlassPinnedBarChrome).
        // The scroll-under surface remains pinned at y = 0 and dissolves via
        // [GlassMaterializeScope.glassProgress], while toolbar content clips
        // and glides inside [GlassAppBar] strictly below the status bar.
        return ExcludeSemantics(
          excluding: hide,
          child: IgnorePointer(
            ignoring: hide,
            child: GlassMaterializeScope(
              glassProgress: visible * (outer?.glassProgress ?? 1.0),
              contentOpacity: visible * (outer?.contentOpacity ?? 1.0),
              contentSigma: outer?.contentSigma ?? 0.0,
              child: child!,
            ),
          ),
        );
      },
    );
  }
}

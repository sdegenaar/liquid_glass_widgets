import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../constants/glass_defaults.dart';
import '../../src/renderer/glass_backdrop_group.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/utils/glass_localizations.dart';
import '../../src/widgets/overlays/arrowed_popover_chrome.dart';
import '../../src/widgets/overlays/arrowed_popover_layout.dart';
import '../../src/widgets/overlays/overlay_escape_scope.dart';
import '../../src/widgets/overlays/overlay_scroll_boundary.dart';
import '../../src/widgets/overlays/overlay_semantics_host.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../../utils/glass_morph_controller.dart';
import '../containers/glass_container.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_focus_region.dart';
import '../shared/glass_interaction_state_mixin.dart';
import '../shared/glass_solid_surface.dart';
import 'glass_popover.dart' show GlassPopoverArrowEdge;

/// Controls whether touches outside a popover [GlassTip] pass through to
/// underlying controls or are blocked by a modal barrier.
///
/// Mirrors SwiftUI TipKit's `.tipBackgroundInteraction(_:)` modifier.
enum GlassTipBackgroundInteraction {
  /// Non-blocking hit-through: taps, drags, and scrolls outside the tip
  /// deliver immediately to underlying app controls and navigation chrome.
  ///
  /// When [GlassTip.dismissOnOutsideTap] is `true` (the default), tapping
  /// outside also dismisses the tip without swallowing the tap.
  enabled,

  /// Blocking modal barrier: touches outside the tip are intercepted by an
  /// invisible barrier (dismissing the tip when [GlassTip.dismissOnOutsideTap]
  /// is `true`, or absorbing them silently when `false`), matching standard
  /// `UIPopoverPresentationController` behavior.
  disabled,
}

/// An action button rendered inside a [GlassTip] or [GlassTip.inline].
///
/// Mirrors TipKit's `Tip.Action` rendered with iOS 27's Liquid Glass stadium
/// capsule button style (`50 pt` height).
@immutable
class GlassTipAction {
  /// Creates a [GlassTipAction].
  const GlassTipAction({
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
    this.isDestructive = false,
    this.dismissOnTap = true,
    this.semanticLabel,
  });

  /// Visible button label.
  final String label;

  /// Callback invoked when the user activates this action.
  final VoidCallback onPressed;

  /// Whether this action uses prominent accent-filled capsule styling.
  ///
  /// When a tip has a single action and [isPrimary] is not explicitly set, it
  /// automatically renders prominently. When a tip has two actions and neither
  /// sets [isPrimary], the trailing action renders prominently and the leading
  /// action renders as a secondary translucent capsule (matching live iOS 27
  /// TipKit).
  final bool isPrimary;

  /// Whether this action is destructive, tinted in
  /// [CupertinoColors.destructiveRed].
  final bool isDestructive;

  /// Whether tapping this action automatically dismisses the enclosing
  /// [GlassTip] after invoking [onPressed]. Defaults to `true`.
  final bool dismissOnTap;

  /// Optional screen-reader label announced in place of [label].
  final String? semanticLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GlassTipAction &&
          runtimeType == other.runtimeType &&
          label == other.label &&
          onPressed == other.onPressed &&
          isPrimary == other.isPrimary &&
          isDestructive == other.isDestructive &&
          dismissOnTap == other.dismissOnTap &&
          semanticLabel == other.semanticLabel;

  @override
  int get hashCode => Object.hash(
        label,
        onPressed,
        isPrimary,
        isDestructive,
        dismissOnTap,
        semanticLabel,
      );
}

/// Imperatively controls the visibility of a [GlassTip] or [GlassTip.inline].
///
/// One controller drives one mounted [GlassTip] at a time.
class GlassTipController {
  _GlassTipControllerHost? _host;

  void _attach(_GlassTipControllerHost host) => _host = host;

  void _detach(_GlassTipControllerHost host) {
    if (identical(_host, host)) _host = null;
  }

  /// Whether the tip is currently visible (shown or animating open).
  bool get isVisible => _host?.isControllerVisible ?? false;

  /// Shows the tip. Safe no-op if already visible or detached.
  void show() => _host?.controllerShow();

  /// Dismisses the tip and fires [GlassTip.onDismiss]. Safe no-op if already
  /// hidden or detached.
  void dismiss() => _host?.controllerDismiss();

  /// Toggles visibility between shown and dismissed.
  void toggle() => _host?.controllerToggle();
}

abstract interface class _GlassTipControllerHost {
  bool get isControllerVisible;
  void controllerShow();
  void controllerDismiss();
  void controllerToggle();
}

/// A contextual Liquid Glass tip mirroring Apple's TipKit
/// (`.popoverTip(_:arrowEdge:)` and inline `TipView`).
///
/// Calibrated against live iOS 27.0 TipKit on iPhone 18 Pro:
/// - **Popover mode (`GlassTip(...)`)**: Renders an arrowed Liquid Glass
///   platter (`32 pt` superellipse corners, integral `13 pt` SDF-filleted
///   glass pointer via [LiquidArrowedRoundedSuperellipse], `12 pt` frost cloud,
///   calibrated iOS 27 popover springs) anchored to [child]. Defaults to
///   [GlassTipBackgroundInteraction.enabled] (non-blocking hit-through) and
///   [useRootOverlay] `= true` so hints anchored inside nested pages float
///   cleanly above `GlassScaffold` navigation and tab bars without blocking
///   underlying controls.
/// - **Inline mode (`GlassTip.inline(...)`)**: Renders an embedded TipKit card
///   (`24 pt` superellipse corners, optional directional [arrowEdge], automatic
///   [InheritedGlassSurfaceStyle] inheritance) directly in layout flow.
///
/// ## Popover Tip Example
/// ```dart
/// GlassTip(
///   isVisible: _showFavoriteTip,
///   arrowEdge: GlassPopoverArrowEdge.bottom,
///   icon: const Icon(CupertinoIcons.star_fill),
///   title: 'Tap to Favorite',
///   message: 'Keep your most used items pinned at the top for quick access.',
///   actions: [
///     GlassTipAction(label: 'Customize', onPressed: _openCustomize),
///     GlassTipAction(
///       label: 'Learn More',
///       isPrimary: true,
///       onPressed: _openLearnMore,
///     ),
///   ],
///   onDismiss: () => setState(() => _showFavoriteTip = false),
///   child: GlassIconButton(
///     icon: const Icon(CupertinoIcons.star_fill),
///     onPressed: _toggleFavorite,
///   ),
/// )
/// ```
///
/// ## Inline Tip Example (`TipView`)
/// ```dart
/// GlassTip.inline(
///   isVisible: _showTagsTip,
///   icon: const Icon(CupertinoIcons.tag_fill),
///   title: 'Organize with Tags',
///   message: 'Group related items together using color tags in the toolbar.',
///   actions: [
///     GlassTipAction(label: 'Add Tag', onPressed: _addTag),
///   ],
///   onDismiss: () => setState(() => _showTagsTip = false),
/// )
/// ```
class GlassTip extends StatefulWidget {
  /// Creates an anchored popover tip mirroring TipKit's
  /// `.popoverTip(_:arrowEdge:)` with `.tipBackgroundInteraction(.enabled)`.
  const GlassTip({
    super.key,
    required this.child,
    required this.title,
    this.message,
    this.icon,
    this.content,
    this.actions = const <GlassTipAction>[],
    this.isVisible = false,
    this.controller,
    this.arrowEdge,
    this.autoAdjustToScreen = true,
    this.screenPadding = const EdgeInsets.all(10),
    this.maxWidth = kDefaultPopoverMaxWidth,
    double? borderRadius,
    this.backgroundInteraction = GlassTipBackgroundInteraction.enabled,
    this.dismissOnOutsideTap = true,
    this.showCloseButton = true,
    this.closeSemanticLabel,
    this.useRootOverlay = true,
    this.onDismiss,
    this.settings,
    this.quality,
    this.platformViewBackdrop = false,
    this.morphSpeed = MorphSpeed.normal,
    this.semanticLabel,
  })  : _isInline = false,
        borderRadius = borderRadius ?? kDefaultPopoverBorderRadius,
        arrowOffset = null,
        surfaceStyle = null,
        color = null;

  /// Creates an inline tip card mirroring SwiftUI TipKit's `TipView`.
  ///
  /// Embeds directly in layout flow (for example above a list or inside a
  /// column). Inherits [InheritedGlassSurfaceStyle] when [surfaceStyle] is
  /// `null`, and supports an optional directional [arrowEdge] (matching
  /// `TipView(_:arrowEdge:)`).
  const GlassTip.inline({
    super.key,
    required this.title,
    this.message,
    this.icon,
    this.content,
    this.actions = const <GlassTipAction>[],
    this.isVisible = true,
    this.controller,
    this.arrowEdge,
    this.arrowOffset,
    this.surfaceStyle,
    this.color,
    double? borderRadius,
    this.showCloseButton = true,
    this.closeSemanticLabel,
    this.onDismiss,
    this.settings,
    this.quality,
    this.platformViewBackdrop = false,
    this.semanticLabel,
  })  : _isInline = true,
        child = null,
        autoAdjustToScreen = false,
        screenPadding = EdgeInsets.zero,
        maxWidth = double.infinity,
        borderRadius = borderRadius ?? kDefaultInlineBorderRadius,
        backgroundInteraction = GlassTipBackgroundInteraction.enabled,
        dismissOnOutsideTap = false,
        useRootOverlay = false,
        morphSpeed = MorphSpeed.normal;

  /// Default popover tip maximum body width calibrated against live iOS 27.0
  /// TipKit (`382 pt` on `402 pt` iPhone 18 Pro with `10 pt` safe margins).
  static const double kDefaultPopoverMaxWidth = 382.0;

  /// Default popover tip body corner radius (`32.0 pt`, matching live iOS 27.0
  /// `GlassPopoverView`).
  static const double kDefaultPopoverBorderRadius = 32.0;

  /// Default inline tip card corner radius (`24.0 pt`, matching live iOS 27.0
  /// `TipView`).
  static const double kDefaultInlineBorderRadius = 24.0;

  final bool _isInline;

  /// Anchor widget for popover tips (`null` for [GlassTip.inline]).
  final Widget? child;

  /// Primary bold tip title.
  final String title;

  /// Optional descriptive body message displayed below [title].
  final String? message;

  /// Optional leading icon or badge widget displayed beside the text block.
  ///
  /// Styled with `CupertinoTheme.of(context).primaryColor` and `34 pt` default
  /// icon size when an [Icon] is supplied.
  final Widget? icon;

  /// Optional custom body widget inserted below [message] and above [actions].
  final Widget? content;

  /// Optional capsule action buttons displayed below the tip copy.
  final List<GlassTipAction> actions;

  /// Declarative visibility flag.
  ///
  /// Defaults to `false` for popover tips and `true` for [GlassTip.inline].
  /// Can be combined with or superseded by [controller].
  final bool isVisible;

  /// Optional imperative controller for showing, dismissing, or toggling this
  /// tip.
  final GlassTipController? controller;

  /// Preferred edge carrying the directional glass arrow.
  ///
  /// For popover tips, `null` auto-places in `above → below → right → left`
  /// priority order. For [GlassTip.inline], `null` renders a plain rounded
  /// card without an arrow.
  final GlassPopoverArrowEdge? arrowEdge;

  /// Optional offset of the directional arrow center along [arrowEdge] for
  /// [GlassTip.inline], in logical pixels from the leading/top edge of the
  /// card. Defaults to the midpoint of the edge when `null`.
  final double? arrowOffset;

  /// Whether popover tips automatically flip and clamp within safe screen
  /// bounds. Defaults to `true`.
  final bool autoAdjustToScreen;

  /// Safe margin between a popover tip and viewport edges when
  /// [autoAdjustToScreen] is `true`. Defaults to `EdgeInsets.all(10)`.
  final EdgeInsets screenPadding;

  /// Maximum body width for popover tips. Clamped to available safe viewport
  /// width when [autoAdjustToScreen] is `true`. Defaults to `382.0`.
  final double maxWidth;

  /// Corner radius of the tip body (`32.0` for popover tips, `24.0` for
  /// [GlassTip.inline]).
  final double borderRadius;

  /// Whether outside taps pass through to underlying UI
  /// ([GlassTipBackgroundInteraction.enabled], default) or are intercepted by a
  /// blocking modal barrier ([GlassTipBackgroundInteraction.disabled]).
  final GlassTipBackgroundInteraction backgroundInteraction;

  /// Whether tapping outside a popover tip dismisses it. Defaults to `true`.
  final bool dismissOnOutsideTap;

  /// Whether to render the top-trailing circular `×` close button.
  /// Defaults to `true`.
  final bool showCloseButton;

  /// Custom accessibility label for the close button.
  ///
  /// Defaults to the active `CupertinoLocalizations.modalBarrierDismissLabel`.
  final String? closeSemanticLabel;

  /// Whether popover tips render in the root [Overlay] so tips anchored inside
  /// nested navigators or tab bodies float above outer `GlassScaffold` chrome.
  /// Defaults to `true`.
  final bool useRootOverlay;

  /// Surface style for [GlassTip.inline] (`null` inherits
  /// [InheritedGlassSurfaceStyle], defaulting to [GlassSurfaceStyle.glass]).
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit fill color override for [GlassTip.inline] in
  /// [GlassSurfaceStyle.solid] mode.
  final Color? color;

  /// Called whenever the tip is dismissed by the user (close button, outside
  /// tap, `Escape` key, action with `dismissOnTap: true`) or via
  /// [GlassTipController.dismiss].
  final VoidCallback? onDismiss;

  /// Custom glass settings overriding the ambient theme.
  final LiquidGlassSettings? settings;

  /// Rendering quality tier (`null` resolves from theme / native style).
  final GlassQuality? quality;

  /// Set `true` when the tip floats over a platform view (e.g. map/video) so
  /// it routes through the live [BackdropFilter] path.
  final bool platformViewBackdrop;

  /// Speed profile for popover tip open/dismiss springs.
  final MorphSpeed morphSpeed;

  /// Optional screen-reader label for the tip container.
  final String? semanticLabel;

  @override
  State<GlassTip> createState() => _GlassTipState();
}

class _GlassTipState extends State<GlassTip>
    with TickerProviderStateMixin, WidgetsBindingObserver
    implements _GlassTipControllerHost {
  // ── Popover overlay state ──────────────────────────────────────────────────
  final OverlayPortalController _overlayController = OverlayPortalController();
  late final AnimationController _animController;
  final GlobalKey _contentKey = GlobalKey();
  final GlobalKey _tipPlatterKey = GlobalKey();
  final ArrowedPathCache _pathCache = ArrowedPathCache();

  bool _closing = false;
  bool _contentMeasured = false;
  double? _measuredContentHeight;
  double _measuredContentWidth = GlassTip.kDefaultPopoverMaxWidth;
  Size? _anchorSize;
  Offset _anchorGlobalPosition = Offset.zero;
  Offset _anchorOverlayPosition = Offset.zero;
  ArrowedPopoverLayout? _arrowLayout;
  bool _reanchorScheduled = false;
  bool _remeasureScheduled = false;
  bool _pointerRouteRegistered = false;
  bool _reduceMotion = false;

  // ── Inline state ───────────────────────────────────────────────────────────
  late bool _inlineVisible;

  // ── Route & scroll listeners ───────────────────────────────────────────────
  List<ModalRoute<dynamic>> _routes = const <ModalRoute<dynamic>>[];
  ScrollPosition? _scrollPosition;

  @override
  bool get isControllerVisible => widget._isInline
      ? _inlineVisible
      : (_overlayController.isShowing && !_closing);

  @override
  void controllerShow() {
    if (widget._isInline) {
      if (!_inlineVisible) setState(() => _inlineVisible = true);
    } else {
      _showPopover();
    }
  }

  @override
  void controllerDismiss() {
    if (widget._isInline) {
      _dismissInline(notifyCallback: true);
    } else {
      _dismissPopover(notifyCallback: true);
    }
  }

  @override
  void controllerToggle() {
    if (isControllerVisible) {
      controllerDismiss();
    } else {
      controllerShow();
    }
  }

  @override
  void initState() {
    super.initState();
    _inlineVisible = widget.isVisible;
    _animController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    )..addStatusListener(_handleAnimationStatus);
    WidgetsBinding.instance.addObserver(this);
    widget.controller?._attach(this);

    if (!widget._isInline && widget.isVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isVisible && !_overlayController.isShowing) {
          _showPopover();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    if (!widget._isInline) {
      _updateRouteListener();
      _syncScrollListener();
    }
  }

  @override
  void didUpdateWidget(GlassTip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.controller, oldWidget.controller)) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }

    if (widget._isInline) {
      if (widget.isVisible != oldWidget.isVisible) {
        _inlineVisible = widget.isVisible;
      }
      return;
    }

    if (widget.isVisible != oldWidget.isVisible) {
      if (widget.isVisible) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.isVisible) {
            _showPopover();
          }
        });
      } else if (_overlayController.isShowing && !_closing) {
        _dismissPopover(notifyCallback: false);
      }
    }

    if (_overlayController.isShowing && !_closing) {
      _syncGlobalPointerRoute();
      if (_contentMeasured &&
          (oldWidget.arrowEdge != widget.arrowEdge ||
              oldWidget.maxWidth != widget.maxWidth ||
              oldWidget.borderRadius != widget.borderRadius ||
              oldWidget.screenPadding != widget.screenPadding ||
              oldWidget.autoAdjustToScreen != widget.autoAdjustToScreen ||
              oldWidget.title != widget.title ||
              oldWidget.message != widget.message ||
              oldWidget.actions.length != widget.actions.length)) {
        _scheduleReanchor();
      }
    }
  }

  @override
  void dispose() {
    _removeGlobalPointerRoute();
    _detachScrollListener();
    _removeRouteListeners();
    _routes = const <ModalRoute<dynamic>>[];
    WidgetsBinding.instance.removeObserver(this);
    widget.controller?._detach(this);
    _animController
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  // ── Global pointer route (non-blocking hit-through) ────────────────────────

  void _syncGlobalPointerRoute() {
    final shouldListen = !widget._isInline &&
        _overlayController.isShowing &&
        !_closing &&
        widget.backgroundInteraction == GlassTipBackgroundInteraction.enabled &&
        widget.dismissOnOutsideTap;
    if (shouldListen && !_pointerRouteRegistered) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(
        _handleGlobalPointerEvent,
      );
      _pointerRouteRegistered = true;
    } else if (!shouldListen && _pointerRouteRegistered) {
      _removeGlobalPointerRoute();
    }
  }

  void _removeGlobalPointerRoute() {
    if (!_pointerRouteRegistered) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _handleGlobalPointerEvent,
    );
    _pointerRouteRegistered = false;
  }

  void _handleGlobalPointerEvent(PointerEvent event) {
    if (!mounted || !_overlayController.isShowing || _closing) return;
    if (event is! PointerDownEvent) return;

    final platterBox =
        _tipPlatterKey.currentContext?.findRenderObject() as RenderBox?;
    if (platterBox != null && platterBox.attached && platterBox.hasSize) {
      final local = platterBox.globalToLocal(event.position);
      if ((Offset.zero & platterBox.size).contains(local)) {
        return;
      }
    }
    _dismissPopover(notifyCallback: true);
  }

  // ── Route & Scrollable listeners ───────────────────────────────────────────

  List<ModalRoute<dynamic>> _findAncestorRoutes() {
    final routes = <ModalRoute<dynamic>>[];
    final visited = <ModalRoute<dynamic>>{};
    ModalRoute<dynamic>? route = ModalRoute.of(context);
    while (route != null && visited.add(route)) {
      routes.add(route);
      final nav = route.navigator;
      if (nav == null || !nav.mounted) break;
      route = ModalRoute.of(nav.context);
    }
    return routes;
  }

  void _updateRouteListener() {
    final current = _findAncestorRoutes();
    if (_routes.length != current.length ||
        !List<int>.generate(current.length, (i) => i)
            .every((i) => identical(_routes[i], current[i]))) {
      _removeRouteListeners();
      _routes = current;
      for (final route in _routes) {
        route.secondaryAnimation
            ?.addStatusListener(_handleSecondaryAnimationStatus);
        route.animation?.addStatusListener(_handlePrimaryAnimationStatus);
      }
    }
  }

  void _removeRouteListeners() {
    for (final route in _routes) {
      route.secondaryAnimation
          ?.removeStatusListener(_handleSecondaryAnimationStatus);
      route.animation?.removeStatusListener(_handlePrimaryAnimationStatus);
    }
  }

  void _handleSecondaryAnimationStatus(AnimationStatus status) {
    if (_overlayController.isShowing && status == AnimationStatus.forward) {
      _dismissImmediately();
    }
  }

  void _handlePrimaryAnimationStatus(AnimationStatus status) {
    if (_overlayController.isShowing && status == AnimationStatus.reverse) {
      _dismissImmediately();
    }
  }

  void _syncScrollListener() {
    final shouldListen =
        !widget._isInline && _overlayController.isShowing && !_closing;
    final position =
        shouldListen ? Scrollable.maybeOf(context)?.position : null;
    if (identical(position, _scrollPosition)) return;
    _detachScrollListener();
    if (position != null) {
      _scrollPosition = position;
      _scrollPosition!.addListener(_onScrollPositionChanged);
    }
  }

  void _detachScrollListener() {
    _scrollPosition?.removeListener(_onScrollPositionChanged);
    _scrollPosition = null;
  }

  void _onScrollPositionChanged() {
    if (!mounted || !_overlayController.isShowing || _closing) return;
    _scheduleReanchor();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!widget._isInline &&
        _overlayController.isShowing &&
        _contentMeasured &&
        !_closing) {
      _scheduleReanchor();
    }
  }

  void _scheduleReanchor() {
    if (_reanchorScheduled) return;
    _reanchorScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reanchorScheduled = false;
      if (!mounted ||
          !_overlayController.isShowing ||
          !_contentMeasured ||
          _closing) {
        return;
      }
      final prevLayout = _arrowLayout;
      final prevGlobal = _anchorGlobalPosition;
      final prevOverlay = _anchorOverlayPosition;
      if (!_captureAnchorGeometry()) return;
      _computeLayout();
      if (_arrowLayout != prevLayout ||
          _anchorGlobalPosition != prevGlobal ||
          _anchorOverlayPosition != prevOverlay) {
        setState(() {});
      }
    });
  }

  void _scheduleRemeasure() {
    if (_remeasureScheduled || !_contentMeasured) return;
    _remeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _remeasureScheduled = false;
      if (!mounted || !_contentMeasured || _closing) return;
      final box = _contentKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final newHeight = box.size.height;
      final newWidth = box.size.width;
      if (_measuredContentHeight != newHeight ||
          _measuredContentWidth != newWidth) {
        setState(() {
          _measuredContentHeight = newHeight;
          _measuredContentWidth = newWidth;
          _computeLayout();
        });
      }
    });
  }

  // ── Viewport & anchor geometry ─────────────────────────────────────────────

  Size _viewportSize() {
    if (widget.useRootOverlay) {
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      final size = overlay?.context
          .getInheritedWidgetOfExactType<MediaQuery>()
          ?.data
          .size;
      if (size != null) return size;
    }
    return MediaQuery.maybeSizeOf(context) ?? const Size(402, 874);
  }

  EdgeInsets _viewportSafeInsets() {
    if (widget.useRootOverlay) {
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      final mq =
          overlay?.context.getInheritedWidgetOfExactType<MediaQuery>()?.data;
      if (mq != null) {
        return mq.padding + EdgeInsets.only(bottom: mq.viewInsets.bottom);
      }
    }
    final flutterView = View.maybeOf(context);
    if (flutterView != null) {
      return EdgeInsets.fromViewPadding(
            flutterView.padding,
            flutterView.devicePixelRatio,
          ) +
          EdgeInsets.only(
            bottom:
                flutterView.viewInsets.bottom / flutterView.devicePixelRatio,
          );
    }
    return MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
  }

  double _resolveTargetBodyWidth() {
    final screenSize = _viewportSize();
    final safeInsets = _viewportSafeInsets() + widget.screenPadding;
    if (!widget.autoAdjustToScreen || !screenSize.width.isFinite) {
      return widget.maxWidth;
    }
    final available = math.max(
      120.0,
      screenSize.width - safeInsets.horizontal,
    );
    return math.min(widget.maxWidth, available);
  }

  bool _captureAnchorGeometry() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.attached || !renderBox.hasSize) {
      return false;
    }
    _anchorSize = renderBox.size;
    _anchorGlobalPosition = renderBox.localToGlobal(Offset.zero);
    final overlay = Overlay.maybeOf(
      context,
      rootOverlay: widget.useRootOverlay,
    );
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    _anchorOverlayPosition = overlayBox != null
        ? renderBox.localToGlobal(Offset.zero, ancestor: overlayBox)
        : _anchorGlobalPosition;
    return true;
  }

  void _computeLayout() {
    if (_anchorSize == null) return;
    final screenSize = _viewportSize();
    final safeInsets = _viewportSafeInsets() + widget.screenPadding;
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final bodyWidth = _measuredContentWidth > 0
        ? math.min(_measuredContentWidth, _resolveTargetBodyWidth())
        : _resolveTargetBodyWidth();
    final maxBodyHeight = screenSize.height.isFinite
        ? math.max(
            44.0,
            screenSize.height -
                safeInsets.vertical -
                LiquidArrowedRoundedSuperellipse.defaultArrowHeight,
          )
        : 800.0;
    final bodyHeight = math.min(
      math.max(1.0, _measuredContentHeight ?? 1.0),
      maxBodyHeight,
    );

    _arrowLayout = computeArrowedPopoverLayout(
      anchorRect: _anchorGlobalPosition & _anchorSize!,
      bodySize: Size(bodyWidth, bodyHeight),
      screenSize: screenSize,
      safeAreaInsets: safeInsets,
      textDirection: textDirection,
      preferredEdge: widget.arrowEdge,
      autoAdjustToScreen: widget.autoAdjustToScreen,
      cornerRadius: widget.borderRadius,
    );
  }

  // ── Show / Dismiss lifecycle ───────────────────────────────────────────────

  void _showPopover() {
    if (!mounted || (_overlayController.isShowing && !_closing)) return;
    _updateRouteListener();
    if (!_captureAnchorGeometry()) return;

    final bool wasMidClose =
        _overlayController.isShowing && _closing && _contentMeasured;
    _closing = false;

    if (!wasMidClose) {
      _contentMeasured = false;
      _measuredContentHeight = null;
      _measuredContentWidth = _resolveTargetBodyWidth();
    }

    setState(() {
      if (_contentMeasured) {
        _computeLayout();
      }
      if (!_overlayController.isShowing) {
        _overlayController.show();
      }
    });

    _syncGlobalPointerRoute();
    _syncScrollListener();

    if (_contentMeasured) {
      _startOpenAnimation();
    }
  }

  void _startOpenAnimation() {
    _closing = false;
    if (_reduceMotion || widget.morphSpeed == MorphSpeed.instant) {
      _animController.stop();
      _animController.value = 1.0;
      return;
    }
    final simulation = SpringSimulation(
      arrowedPopoverSpring(closing: false, speed: widget.morphSpeed),
      _animController.value,
      1.0,
      _animController.velocity,
    );
    _animController.animateWith(simulation);
  }

  void _dismissPopover({required bool notifyCallback}) {
    if (!mounted || !_overlayController.isShowing || _closing) return;
    _removeGlobalPointerRoute();
    _detachScrollListener();

    if (!_contentMeasured) {
      _overlayController.hide();
      _animController.stop();
      _animController.value = 0.0;
      _closing = false;
      _arrowLayout = null;
      _measuredContentHeight = null;
      if (notifyCallback) widget.onDismiss?.call();
      if (mounted) setState(() {});
      return;
    }

    _closing = true;
    if (notifyCallback) widget.onDismiss?.call();
    if (!mounted) return;

    if (_reduceMotion || widget.morphSpeed == MorphSpeed.instant) {
      _finishClose();
    } else {
      final simulation = SpringSimulation(
        arrowedPopoverSpring(closing: true, speed: widget.morphSpeed),
        _animController.value,
        0.0,
        _animController.velocity,
      );
      _animController.animateWith(simulation);
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (widget._isInline || !_closing || !_overlayController.isShowing) return;
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _finishClose();
    }
  }

  void _finishClose() {
    if (!mounted || !_overlayController.isShowing) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _closing && _overlayController.isShowing) {
          _finishClose();
        }
      });
      return;
    }
    _removeGlobalPointerRoute();
    _detachScrollListener();
    _overlayController.hide();
    _animController.stop();
    _animController.value = 0.0;
    _closing = false;
    _arrowLayout = null;
    _measuredContentHeight = null;
    _contentMeasured = false;
    setState(() {});
  }

  void _dismissImmediately() {
    if (!_overlayController.isShowing && _animController.value == 0.0) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _dismissImmediately();
      });
      return;
    }
    final wasClosing = _closing;
    _removeGlobalPointerRoute();
    _detachScrollListener();
    if (_overlayController.isShowing) {
      _overlayController.hide();
    }
    _animController.stop();
    _animController.value = 0.0;
    _closing = false;
    _arrowLayout = null;
    _measuredContentHeight = null;
    _contentMeasured = false;
    if (!wasClosing) widget.onDismiss?.call();
    if (mounted) setState(() {});
  }

  void _dismissInline({required bool notifyCallback}) {
    if (!_inlineVisible) return;
    setState(() => _inlineVisible = false);
    if (notifyCallback) widget.onDismiss?.call();
  }

  void _handleActionTap(GlassTipAction action) {
    action.onPressed();
    if (action.dismissOnTap) {
      if (widget._isInline) {
        _dismissInline(notifyCallback: true);
      } else {
        _dismissPopover(notifyCallback: true);
      }
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (widget._isInline) {
      return _buildInline(context);
    }

    return OverlayPortal(
      controller: _overlayController,
      overlayLocation: widget.useRootOverlay
          ? OverlayChildLocation.rootOverlay
          : OverlayChildLocation.nearestOverlay,
      overlayChildBuilder: _buildBoundedPopoverOverlay,
      child: widget.child!,
    );
  }

  // ── Inline TipView build ───────────────────────────────────────────────────

  Widget _buildInline(BuildContext context) {
    final effectiveSurfaceStyle = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final isSolid = effectiveSurfaceStyle == GlassSurfaceStyle.solid;
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;

    final Widget content = _GlassTipCardContent(
      title: widget.title,
      message: widget.message,
      icon: widget.icon,
      customContent: widget.content,
      actions: widget.actions,
      showCloseButton: widget.showCloseButton,
      closeSemanticLabel: widget.closeSemanticLabel,
      isSolidSurface: isSolid,
      onClose: () => _dismissInline(notifyCallback: true),
      onActionTap: _handleActionTap,
    );

    Widget buildCardForWidth(double width) {
      final arrowEdge = widget.arrowEdge;
      final LiquidShape shape;
      final EdgeInsets contentPadding;
      if (arrowEdge != null) {
        final dir = resolvePopoverArrowDirection(arrowEdge, textDirection);
        const arrowH = LiquidArrowedRoundedSuperellipse.defaultArrowHeight;
        final isVertical = dir == AxisDirection.up || dir == AxisDirection.down;
        final defaultCenter = isVertical ? width * 0.5 : 44.0;
        shape = LiquidArrowedRoundedSuperellipse(
          borderRadius: widget.borderRadius,
          arrowDirection: dir,
          arrowCenter: widget.arrowOffset ?? defaultCenter,
        );
        contentPadding = switch (dir) {
          AxisDirection.up => const EdgeInsets.only(top: arrowH),
          AxisDirection.down => const EdgeInsets.only(bottom: arrowH),
          AxisDirection.left => const EdgeInsets.only(left: arrowH),
          AxisDirection.right => const EdgeInsets.only(right: arrowH),
        };
      } else {
        shape = LiquidRoundedSuperellipse(borderRadius: widget.borderRadius);
        contentPadding = EdgeInsets.zero;
      }

      final paddedContent = Padding(padding: contentPadding, child: content);

      if (isSolid) {
        final fill = widget.color ??
            (isDark
                ? resolveGlassSolidSurfaceColor(context)
                : const Color(0xFFF2F2F7));
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: fill,
            shape: shape.toOutlinedBorder(),
          ),
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: shape.toOutlinedBorder()),
            child: paddedContent,
          ),
        );
      }

      final effectiveQuality = GlassThemeHelpers.resolveQuality(
        context,
        widgetQuality: widget.quality,
        fallback: GlassThemeHelpers.nativeStyleQuality(context),
      );
      final optics = resolveArrowedPopoverOptics(
        context,
        explicitSettings: widget.settings,
        effectiveQuality: effectiveQuality,
        platformViewBackdrop: widget.platformViewBackdrop,
      );

      Widget glass = GlassContainer(
        useOwnLayer: true,
        settings: optics.settings,
        quality: effectiveQuality,
        platformViewBackdrop: widget.platformViewBackdrop,
        allowElevation: false,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: paddedContent,
      );

      if (arrowEdge != null &&
          optics.usesLightweightGlass &&
          shape is LiquidArrowedRoundedSuperellipse) {
        final clipper = ShapeBorderClipper(shape: shape);
        glass = Stack(
          fit: StackFit.passthrough,
          children: [
            glass,
            Positioned.fill(
              child: IgnorePointer(
                child: ClipPath(
                  clipper: clipper,
                  child: CustomPaint(
                    painter: ArrowedContourRimPainter(
                      shape: shape,
                      pathCache: _pathCache,
                      isDark: isDark,
                      opacity: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      }

      return glass;
    }

    final Widget card = widget.arrowEdge != null
        ? LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : GlassTip.kDefaultPopoverMaxWidth;
              return buildCardForWidth(width);
            },
          )
        : buildCardForWidth(GlassTip.kDefaultPopoverMaxWidth);

    final Widget semanticCard = Semantics(
      container: true,
      label: widget.semanticLabel,
      child: card,
    );

    if (_reduceMotion) {
      return _inlineVisible ? semanticCard : const SizedBox.shrink();
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _inlineVisible ? semanticCard : const SizedBox.shrink(),
    );
  }

  // ── Popover Tip overlay build ──────────────────────────────────────────────

  Widget _buildBoundedPopoverOverlay(BuildContext context) {
    return OverlayScrollNotificationBoundary(
      child: _buildPopoverOverlay(context),
    );
  }

  Widget _buildPopoverOverlay(BuildContext context) {
    if (_anchorSize == null) return const SizedBox.shrink();

    final targetWidth = _resolveTargetBodyWidth();
    final tipContent = _GlassTipCardContent(
      title: widget.title,
      message: widget.message,
      icon: widget.icon,
      customContent: widget.content,
      actions: widget.actions,
      showCloseButton: widget.showCloseButton,
      closeSemanticLabel: widget.closeSemanticLabel,
      isSolidSurface: false,
      onClose: () => _dismissPopover(notifyCallback: true),
      onActionTap: _handleActionTap,
    );

    if (!_contentMeasured) {
      return GlassBackdropGroup(
        enabled: false,
        child: Offstage(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: 0,
            maxWidth: targetWidth,
            minHeight: 0,
            maxHeight: double.infinity,
            child: Builder(
              builder: (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted ||
                      !_overlayController.isShowing ||
                      _contentMeasured ||
                      _closing) {
                    return;
                  }
                  final box = _contentKey.currentContext?.findRenderObject()
                      as RenderBox?;
                  if (box != null && box.hasSize) {
                    setState(() {
                      _measuredContentWidth = box.size.width;
                      _measuredContentHeight = box.size.height;
                      _contentMeasured = true;
                      _computeLayout();
                    });
                    _startOpenAnimation();
                  }
                });
                return SizedBox(
                  key: _contentKey,
                  width: targetWidth,
                  child: tipContent,
                );
              },
            ),
          ),
        ),
      );
    }

    final layout = _arrowLayout;
    if (layout == null) return const SizedBox.shrink();

    final effectiveQuality = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: widget.quality,
      fallback: GlassThemeHelpers.nativeStyleQuality(context),
    );
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final optics = resolveArrowedPopoverOptics(
      context,
      explicitSettings: widget.settings,
      effectiveQuality: effectiveQuality,
      platformViewBackdrop: widget.platformViewBackdrop,
    );

    final overlayOrigin = _anchorGlobalPosition - _anchorOverlayPosition;
    final double overlayLeft = layout.outerRect.left - overlayOrigin.dx;
    final double overlayTop = layout.outerRect.top - overlayOrigin.dy;

    final arrowedShape = LiquidArrowedRoundedSuperellipse(
      borderRadius: widget.borderRadius,
      arrowDirection: layout.arrowDirection,
      arrowCenter: layout.arrowCenter,
    );
    final arrowedClipper = ShapeBorderClipper(shape: arrowedShape);

    final Widget bodyContent =
        NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleRemeasure();
        return true;
      },
      child: SizeChangedLayoutNotifier(
        child: SizedBox(
          key: _contentKey,
          width: layout.bodyRect.width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: layout.bodyRect.height),
            child: tipContent,
          ),
        ),
      ),
    );

    final Widget paddedContent = Padding(
      padding: layout.contentPadding,
      child: bodyContent,
    );

    final outerScope = GlassMaterializeScope.maybeOf(context);
    final isBlocking =
        widget.backgroundInteraction == GlassTipBackgroundInteraction.disabled;

    final Widget overlay = AnimatedBuilder(
      animation: _animController,
      child: paddedContent,
      builder: (context, child) {
        final rawT = _animController.value;
        final visibility = rawT.clamp(0.0, 1.0);
        final scale = lerpDouble(0.01, 1.0, rawT)!.clamp(0.01, 1.15);

        Widget glassBody = GlassContainer(
          key: _tipPlatterKey,
          useOwnLayer: true,
          settings: optics.settings,
          quality: effectiveQuality,
          platformViewBackdrop: widget.platformViewBackdrop,
          allowElevation: false,
          width: layout.outerRect.width,
          height: layout.outerRect.height,
          shape: arrowedShape,
          clipBehavior: Clip.antiAlias,
          clipExpansion: kArrowPopoverClipExpansion,
          child: child,
        );

        if (optics.usesLightweightGlass && visibility > 0.01) {
          glassBody = Stack(
            fit: StackFit.passthrough,
            children: [
              glassBody,
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipPath(
                    clipper: arrowedClipper,
                    child: CustomPaint(
                      painter: ArrowedContourRimPainter(
                        shape: arrowedShape,
                        pathCache: _pathCache,
                        isDark: isDark,
                        opacity: visibility,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final bool showBlockingBarrier =
            isBlocking && !_closing && visibility > 0.3;

        final Widget positionedTip = Positioned(
          left: overlayLeft,
          top: overlayTop,
          width: layout.outerRect.width,
          height: layout.outerRect.height,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: widget.semanticLabel,
            child: IgnorePointer(
              ignoring: visibility < 0.8 || _closing,
              child: LiquidGlassSelfScaleScope(
                selfScaled: LiquidGlassSelfScaleScope.of(context) ||
                    scale < LiquidGlassSelfScaleScope.freezeScaleThreshold,
                child: Transform.scale(
                  scale: scale,
                  alignment: layout.arrowTipAlignment,
                  child: GlassMaterializeScope(
                    glassProgress:
                        visibility * (outerScope?.glassProgress ?? 1.0),
                    contentOpacity:
                        visibility * (outerScope?.contentOpacity ?? 1.0),
                    contentSigma: outerScope?.contentSigma ?? 0.0,
                    child: glassBody,
                  ),
                ),
              ),
            ),
          ),
        );

        return Stack(
          children: [
            if (showBlockingBarrier && widget.dismissOnOutsideTap)
              Positioned.fill(
                child: BlockSemantics(
                  child: Semantics(
                    container: true,
                    label: glassCupertinoLocalizationsOf(context)
                        .modalBarrierDismissLabel,
                    onDismiss: () => _dismissPopover(notifyCallback: true),
                    onTap: () => _dismissPopover(notifyCallback: true),
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      excludeFromSemantics: true,
                      onTap: () => _dismissPopover(notifyCallback: true),
                      child: const ColoredBox(color: Color(0x00000000)),
                    ),
                  ),
                ),
              ),
            if (showBlockingBarrier && !widget.dismissOnOutsideTap)
              const Positioned.fill(
                child: BlockSemantics(child: AbsorbPointer()),
              ),
            positionedTip,
          ],
        );
      },
    );

    final Widget wrapped = OverlayEscapeScope(
      active: !_closing,
      onDismiss: () => _dismissPopover(notifyCallback: true),
      child: Semantics(
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        child: GlassBackdropGroup(
          enabled: false,
          child: overlay,
        ),
      ),
    );

    // Only trap screen-reader traversal in OverlaySemanticsHost for blocking
    // modal tips; non-blocking tips keep underlying controls accessible.
    if (isBlocking) {
      return OverlaySemanticsHost(child: wrapped);
    }
    return wrapped;
  }
}

// -----------------------------------------------------------------------------
// Live iOS 27.0 TipKit body layout (icon + title/message + close × + capsules)
// -----------------------------------------------------------------------------

class _GlassTipCardContent extends StatelessWidget {
  const _GlassTipCardContent({
    required this.title,
    required this.message,
    required this.icon,
    required this.customContent,
    required this.actions,
    required this.showCloseButton,
    required this.closeSemanticLabel,
    required this.isSolidSurface,
    required this.onClose,
    required this.onActionTap,
  });

  final String title;
  final String? message;
  final Widget? icon;
  final Widget? customContent;
  final List<GlassTipAction> actions;
  final bool showCloseButton;
  final String? closeSemanticLabel;
  final bool isSolidSurface;
  final VoidCallback onClose;
  final ValueChanged<GlassTipAction> onActionTap;

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final theme = CupertinoTheme.of(context);
    final resolvedPrimary = CupertinoDynamicColor.resolve(
      theme.primaryColor,
      context,
    );
    // In Dark Mode, iOS 27 TipKit renders systemBlue with vibrant dark-glass
    // luminance (#1A91FF) so both the primary capsule and secondary label pop
    // cleanly over translucent dark glass.
    final primaryColor = isDark &&
            (resolvedPrimary.toARGB32() == 0xFF007AFF ||
                resolvedPrimary.toARGB32() == 0xFF0A84FF)
        ? const Color(0xFF1A91FF)
        : resolvedPrimary;
    final labelColor = CupertinoDynamicColor.resolve(
      CupertinoColors.label,
      context,
    );
    final secondaryColor = CupertinoDynamicColor.resolve(
      CupertinoColors.secondaryLabel,
      context,
    );

    final Widget headerRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 4,
              top: 2,
              end: 14,
            ),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(
                    color: primaryColor,
                    size: 34,
                  ),
                  child: icon!,
                ),
              ),
            ),
          ),
        ],
        Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              top: 2,
              // Clear the top-trailing 26 pt close badge positioned at (top: 6, end: 6).
              end: showCloseButton ? 36 : 0,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    height: 1.25,
                    decoration: TextDecoration.none,
                  ),
                ),
                if (message != null && message!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    message!,
                    style: TextStyle(
                      color: secondaryColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.15,
                      height: 1.32,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
                if (customContent != null) ...[
                  const SizedBox(height: 8),
                  customContent!,
                ],
              ],
            ),
          ),
        ),
      ],
    );

    final Widget body = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerRow,
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildActions(context, primaryColor, isDark),
          ],
        ],
      ),
    );

    if (!showCloseButton) return body;

    return Stack(
      children: [
        body,
        PositionedDirectional(
          top: 6,
          end: 6,
          child: _GlassTipCloseButton(
            isDark: isDark,
            semanticLabel: closeSemanticLabel ??
                glassCupertinoLocalizationsOf(context).modalBarrierDismissLabel,
            onPressed: onClose,
          ),
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context, Color primaryColor, bool isDark) {
    final bool hasExplicitPrimary = actions.any((a) => a.isPrimary);

    bool isProminentAt(int index) {
      final action = actions[index];
      if (action.isPrimary) return true;
      if (hasExplicitPrimary) return false;
      if (actions.length == 1) return true;
      if (actions.length == 2) return index == 1;
      return false;
    }

    if (actions.length == 2) {
      return Row(
        children: [
          Expanded(
            child: _GlassTipCapsuleButton(
              action: actions[0],
              prominent: isProminentAt(0),
              primaryColor: primaryColor,
              isDark: isDark,
              isSolidSurface: isSolidSurface,
              onPressed: () => onActionTap(actions[0]),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _GlassTipCapsuleButton(
              action: actions[1],
              prominent: isProminentAt(1),
              primaryColor: primaryColor,
              isDark: isDark,
              isSolidSurface: isSolidSurface,
              onPressed: () => onActionTap(actions[1]),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _GlassTipCapsuleButton(
            action: actions[i],
            prominent: isProminentAt(i),
            primaryColor: primaryColor,
            isDark: isDark,
            isSolidSurface: isSolidSurface,
            onPressed: () => onActionTap(actions[i]),
          ),
        ],
      ],
    );
  }
}

/// Top-trailing circular `×` dismiss button calibrated to live iOS 27.0 TipKit
/// (`26 pt` visual circle in `tertiarySystemFill`, `44 × 44 pt` semantics hit
/// area).
class _GlassTipCloseButton extends StatefulWidget {
  const _GlassTipCloseButton({
    required this.isDark,
    required this.semanticLabel,
    required this.onPressed,
  });

  final bool isDark;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  State<_GlassTipCloseButton> createState() => _GlassTipCloseButtonState();
}

class _GlassTipCloseButtonState extends State<_GlassTipCloseButton>
    with GlassInteractionStateMixin {
  void _activate() {
    HapticFeedback.selectionClick();
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor =
        widget.isDark ? const Color(0x3D9E9EA8) : const Color(0x1F767680);
    final iconColor =
        widget.isDark ? const Color(0xCCFFFFFF) : const Color(0x9E3C3C43);

    return GlassFocusRegion(
      enabled: true,
      isButton: true,
      semanticLabel: widget.semanticLabel,
      isFocusedNotifier: isFocused,
      isHoveredNotifier: isHovered,
      onKeyboardActivate: _activate,
      semanticOnTap: _activate,
      shape: const CircleBorder(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => isPressed.value = true,
        onTapUp: (_) => isPressed.value = false,
        onTapCancel: () => isPressed.value = false,
        onTap: _activate,
        child: ListenableBuilder(
          listenable: isPressed,
          builder: (context, child) {
            return AnimatedScale(
              scale: isPressed.value ? 0.90 : 1.0,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              child: child,
            );
          },
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: Center(
                    child: CustomPaint(
                      size: const Size.square(10.0),
                      painter: _GlassTipCloseXMarkPainter(color: iconColor),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp `1.8 pt` rounded-cap semibold `×` glyph matching iOS 27.0 TipKit's
/// SF Symbol `xmark` weight without font-weight variance across platforms.
class _GlassTipCloseXMarkPainter extends CustomPainter {
  const _GlassTipCloseXMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round;
    const inset = 0.75;
    canvas.drawLine(
      const Offset(inset, inset),
      Offset(size.width - inset, size.height - inset),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - inset, inset),
      Offset(inset, size.height - inset),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _GlassTipCloseXMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Stadium capsule action button (`50 pt` tall) calibrated to live iOS 27.0
/// TipKit actions — pure vector fill with zero extra `BackdropFilter` passes.
class _GlassTipCapsuleButton extends StatefulWidget {
  const _GlassTipCapsuleButton({
    required this.action,
    required this.prominent,
    required this.primaryColor,
    required this.isDark,
    required this.isSolidSurface,
    required this.onPressed,
  });

  final GlassTipAction action;
  final bool prominent;
  final Color primaryColor;
  final bool isDark;
  final bool isSolidSurface;
  final VoidCallback onPressed;

  @override
  State<_GlassTipCapsuleButton> createState() => _GlassTipCapsuleButtonState();
}

class _GlassTipCapsuleButtonState extends State<_GlassTipCapsuleButton>
    with GlassInteractionStateMixin {
  void _activate() {
    HapticFeedback.selectionClick();
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.action.isDestructive
        ? CupertinoDynamicColor.resolve(
            CupertinoColors.destructiveRed,
            context,
          )
        : widget.primaryColor;

    final Color fillColor;
    final Color foregroundColor;
    if (widget.prominent) {
      fillColor = accent;
      foregroundColor = accent.computeLuminance() > 0.55
          ? CupertinoColors.black
          : CupertinoColors.white;
    } else if (widget.isSolidSurface) {
      fillColor = resolveGlassSolidWellColor(context);
      foregroundColor = accent;
    } else {
      // Live iOS 27.0 TipKit secondary pill on translucent glass platter.
      fillColor =
          widget.isDark ? const Color(0x9E141418) : const Color(0xBDFFFFFF);
      foregroundColor = accent;
    }

    const shape = RoundedSuperellipseBorder(
      borderRadius:
          BorderRadius.all(Radius.circular(GlassDefaults.capsuleRadius)),
    );

    return GlassFocusRegion(
      enabled: true,
      isButton: true,
      semanticLabel: widget.action.semanticLabel ?? widget.action.label,
      isFocusedNotifier: isFocused,
      isHoveredNotifier: isHovered,
      onKeyboardActivate: _activate,
      semanticOnTap: _activate,
      shape: shape,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => isPressed.value = true,
        onTapUp: (_) => isPressed.value = false,
        onTapCancel: () => isPressed.value = false,
        onTap: _activate,
        child: ListenableBuilder(
          listenable: isPressed,
          builder: (context, _) {
            final pressed = isPressed.value;
            final activeFill = pressed
                ? fillColor.withValues(
                    alpha: (fillColor.a * 0.80).clamp(0.0, 1.0))
                : fillColor;
            final activeFg = pressed
                ? foregroundColor.withValues(
                    alpha: (foregroundColor.a * 0.82).clamp(0.0, 1.0),
                  )
                : foregroundColor;
            return AnimatedScale(
              scale: pressed ? 0.97 : 1.0,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: activeFill,
                  shape: shape,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Center(
                      child: Text(
                        widget.action.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: activeFg,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.35,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

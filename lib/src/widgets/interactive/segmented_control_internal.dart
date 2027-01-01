// ignore_for_file: public_member_api_docs
// Internal state widget for [GlassSegmentedControl].
//
// Mirrors the [tab_bar_internal.dart] pattern:
//   — keeps [GlassSegmentedControl] as a pure public-API widget file
//   — houses all gesture, animation, and layout state here
//
// NOT part of the public API — do not export from liquid_glass_widgets.dart.
//
// Architecture note: This widget deliberately does NOT use [TabDragGestureMixin]
// because its gesture architecture differs in two key ways:
//   1. Tap handling uses per-segment GestureDetectors (correct for equal-width
//      segments) rather than a single global-position→index mapping.
//   2. Drag-end snapping uses DraggableIndicatorPhysics.computeTargetIndex
//      (floor-based bin selection, consistent with tab_bar_internal.dart),
//      whereas the mixin uses a round-based formula tuned for GlassTabBar.
// Both the tab bar and segmented control already share the right abstractions:
// DraggableIndicatorPhysics, AnimatedGlassIndicator, and GlassSpring.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

import '../../../constants/glass_defaults.dart';
import '../../renderer/liquid_glass_renderer.dart';
import '../../types/glass_interaction_behavior.dart';
import '../../utils/scroll_touch_delay.dart';
import '../../../theme/glass_theme.dart';
import '../../../types/glass_quality.dart';
import '../../../types/glass_style.dart';
import '../../../utils/draggable_indicator_physics.dart';
import '../../../utils/glass_spring.dart';
import '../../../utils/indicator_jelly.dart';
import '../../../utils/indicator_lens.dart';
import '../../../widgets/shared/animated_glass_indicator.dart';
import '../../../widgets/surfaces/glass_tab_bar.dart' show GlassSegment;
import '../../../widgets/surfaces/shared/tab_bar_types.dart' show JellyClipper;
import '../../../widgets/shared/glass_focus_region.dart';
import '../surfaces/lens_content_warp.dart';

// =============================================================================
// Widget
// =============================================================================

/// Internal content widget for [GlassSegmentedControl].
///
/// Manages all gesture handling, spring animations, and indicator rendering.
/// Separated to keep [GlassSegmentedControl] a clean public-API-only file.
class SegmentedControlContent extends StatefulWidget {
  const SegmentedControlContent({
    required this.segments,
    required this.selectedIndex,
    required this.onSegmentSelected,
    required this.selectedTextStyle,
    required this.unselectedTextStyle,
    required this.indicatorColor,
    required this.borderRadius,
    this.activeSelectedColor,
    this.selectedIconColor,
    this.unselectedIconColor,
    this.indicatorBorderRadius,
    required this.quality,
    this.direction = Axis.horizontal,
    this.indicatorSettings,
    this.indicatorPinchStrength = 0.4,
    this.indicatorJelly,
    this.indicatorLens,
    this.indicatorExpansion =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.backgroundKey,
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.glowColor,
    this.glowRadius = 1.5,
    this.enabled = true,
    super.key,
  });

  /// List of segments to display. Each [GlassSegment] may have a label, an icon,
  /// or both. Minimum 2 segments required.
  final List<GlassSegment> segments;
  final int selectedIndex;
  final ValueChanged<int> onSegmentSelected;
  final TextStyle? selectedTextStyle;
  final TextStyle? unselectedTextStyle;
  final Color? activeSelectedColor;
  final Color? selectedIconColor;
  final Color? unselectedIconColor;
  final Color? indicatorColor;
  final LiquidGlassSettings? indicatorSettings;

  /// Maximum concave lens pinch strength. Forwarded to [AnimatedGlassIndicator].
  final double indicatorPinchStrength;

  /// Physics of the native iOS jelly that stretches the indicator while it
  /// travels and squishes it when it lands.
  ///
  /// Defaults to [IndicatorJellyPhysics.native], measured from UIKit. Change
  /// single values with [IndicatorJellyPhysics.copyWith], or pass
  /// [IndicatorJellyPhysics.disabled] for the classic velocity squash.
  final IndicatorJellyPhysics? indicatorJelly;

  /// Optics of the lifted native lens. Runs when [supportsNativeLens] holds
  /// and [IndicatorLensOptics.enabled] is true.
  final IndicatorLensOptics? indicatorLens;

  /// Test override for [ui.ImageFilter.isShaderFilterSupported].
  @visibleForTesting
  static bool? debugNativeLensSupported;

  /// Whether the two-layer native lens can run for [quality].
  static bool supportsNativeLens({required GlassQuality quality}) {
    if (quality != GlassQuality.premium) return false;
    return debugNativeLensSupported ?? ui.ImageFilter.isShaderFilterSupported;
  }

  /// Expansion padding applied to the pill during drag — mirrors [GlassTabBar.bottom].
  final EdgeInsetsGeometry indicatorExpansion;
  final double borderRadius;
  final double? indicatorBorderRadius;
  final GlassQuality quality;
  final Axis direction;
  final GlobalKey? backgroundKey;
  final GlassInteractionBehavior interactionBehavior;
  final Color? glowColor;
  final double glowRadius;
  final bool enabled;

  @override
  State<SegmentedControlContent> createState() =>
      SegmentedControlContentState();
}

// =============================================================================
// State
// =============================================================================

class SegmentedControlContentState extends State<SegmentedControlContent> {
  // Colours are resolved dynamically in build() based on CupertinoTheme

  // ── Gesture state ─────────────────────────────────────────────────────────
  bool _isDown = false;
  bool _isDragging = false;
  int? _tapDownSelectedIndex;

  /// Monotonic counter bumped when transitioning between unselected and
  /// selected states so [VelocitySpringBuilder] and [IndicatorJellyBuilder]
  /// snap directly onto the newly selected segment instead of flying in from
  /// a stale alignment.
  int _indicatorEpoch = 0;

  bool get _hasSelection =>
      widget.selectedIndex >= 0 &&
      widget.selectedIndex < widget.segments.length;

  /// Whether the current touch may still scroll the page around the control.
  /// The control then reacts in [_onHoldStart] instead of on touch down.
  bool _isTouchDelayed = false;

  /// Whether [ScrollTouchDelayRecognizer] has claimed the current touch.
  bool _isHeld = false;

  /// Whether the active hold started on an unselected enabled segment and
  /// therefore tracks hover-to-select instead of dragging the selected pill.
  bool _holdTracksSelection = false;

  /// Unselected segment under a held touch: dimmed now, selected on release.
  int? _pressedSegment;

  /// Current main-axis alignment of the indicator in the range [-1, 1].
  late double _mainAlign =
      _hasSelection ? _computeAlignmentForSegment(widget.selectedIndex) : 0.0;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void didUpdateWidget(covariant SegmentedControlContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hadSelection = oldWidget.selectedIndex >= 0 &&
        oldWidget.selectedIndex < oldWidget.segments.length;
    final hasSelection = _hasSelection;

    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.segments.length != widget.segments.length) {
      setState(() {
        _pressedSegment = null;
        _isHeld = false;
        _holdTracksSelection = false;
        if (!hasSelection ||
            oldWidget.segments.length != widget.segments.length) {
          _tapDownSelectedIndex = null;
        }
        if (!hasSelection) {
          _isDown = false;
          _isDragging = false;
          if (hadSelection) {
            _indicatorEpoch++;
          }
        } else {
          if (!hadSelection) {
            _indicatorEpoch++;
          }
          _mainAlign = _computeAlignmentForSegment(widget.selectedIndex);
        }
      });
    }
    if (oldWidget.enabled && !widget.enabled) {
      _isDown = false;
      _isDragging = false;
      _pressedSegment = null;
      _isHeld = false;
      _holdTracksSelection = false;
      _tapDownSelectedIndex = null;
      if (hasSelection) {
        _mainAlign = _computeAlignmentForSegment(widget.selectedIndex);
      }
    }
  }

  /// Settles the indicator back onto the host's [widget.selectedIndex] when
  /// the host declines a dragged selection (e.g. a paywall-gated or locked
  /// segment), matching [TabDragGestureMixin.reconcileWithHost].
  void _reconcileWithHost(int target) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDragging || widget.selectedIndex == target) return;
      if (widget.selectedIndex < 0 ||
          widget.selectedIndex >= widget.segments.length) {
        return;
      }
      final expected = _computeAlignmentForSegment(widget.selectedIndex);
      if (_mainAlign == expected) return;
      setState(() => _mainAlign = expected);
    });
  }

  // ── Coordinate helpers ────────────────────────────────────────────────────

  /// Converts a segment index to main-axis alignment (-1 to 1).
  double _computeAlignmentForSegment(int segmentIndex) {
    return DraggableIndicatorPhysics.computeAlignment(
      segmentIndex,
      widget.segments.length,
    );
  }

  /// Converts a global drag position to horizontal alignment (-1 to 1).
  double _getAlignmentFromGlobalPosition(Offset globalPosition) {
    return DraggableIndicatorPhysics.getAlignmentFromGlobalPosition(
      globalPosition,
      context,
      widget.segments.length,
      direction: widget.direction,
    );
  }

  /// The segment index under [globalPosition] within [_kReleaseReach], or
  /// `null` if the control is disabled, unlaid out, or out of reach.
  int? _segmentIndexAt(Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final position = box.globalToLocal(globalPosition);
    final reach = (Offset.zero & box.size).inflate(_kReleaseReach);
    if (!widget.enabled || !reach.contains(position)) return null;

    final isHorizontal = widget.direction == Axis.horizontal;
    final extent = isHorizontal ? box.size.width : box.size.height;
    if (extent <= 0) return null;
    var fraction = isHorizontal
        ? position.dx / box.size.width
        : position.dy / box.size.height;
    if (isHorizontal && Directionality.of(context) == TextDirection.rtl) {
      fraction = 1 - fraction;
    }
    final count = widget.segments.length;
    return (fraction * count).floor().clamp(0, count - 1);
  }

  /// The segment a held touch would select if released at [globalPosition].
  int? _selectableSegmentAt(Offset globalPosition) {
    final index = _segmentIndexAt(globalPosition);
    if (index == null) return null;
    final canSelect =
        index != widget.selectedIndex && widget.segments[index].enabled;
    return canSelect ? index : null;
  }

  // ── Gesture handlers ──────────────────────────────────────────────────────

  void _onPointerDown(PointerDownEvent event) {
    if (!mounted) return;
    _isTouchDelayed = delaysTouchForScroll(context, event);
    if (!_isTouchDelayed && _hasSelection) setState(() => _isDown = true);
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (!mounted) return;
    if (_isHeld && _isDragging) {
      // A claimed long press reports no cancel of its own.
      _onDragCancel();
    } else if (!_isDragging) {
      setState(() {
        _isDown = false;
        _pressedSegment = null;
      });
    }
    _isHeld = false;
    _holdTracksSelection = false;
  }

  void _onHoldStart(LongPressStartDetails details) {
    _isHeld = true;
    final index = _segmentIndexAt(details.globalPosition);
    final holdingSelected = _hasSelection && index == widget.selectedIndex;
    final pressedSegment =
        !holdingSelected && index != null && widget.segments[index].enabled
            ? index
            : null;
    _holdTracksSelection = pressedSegment != null;
    setState(() {
      _pressedSegment = pressedSegment;
      _isDown = holdingSelected;
    });
  }

  void _onHoldMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!_hasSelection || !_isDown) {
      if (!_holdTracksSelection) return;
      // The touch began on an unselected segment, so the pill stays put.
      final segment = _selectableSegmentAt(details.globalPosition);
      if (segment != _pressedSegment) setState(() => _pressedSegment = segment);
      return;
    }
    final offset = details.offsetFromOrigin;
    final distance =
        widget.direction == Axis.horizontal ? offset.dx : offset.dy;
    // Same slop as the drag recognizer, so a resting finger doesn't pull the
    // pill off its segment.
    if (!_isDragging && distance.abs() < kTouchSlop) return;
    _onDragUpdate(DragUpdateDetails(globalPosition: details.globalPosition));
  }

  void _onHoldEnd(LongPressEndDetails details) {
    _isHeld = false;
    final wasTrackingSelection = _holdTracksSelection;
    _holdTracksSelection = false;
    if (_isDragging) _onDragEnd(DragEndDetails(velocity: details.velocity));
    if (_pressedSegment != null) {
      setState(() => _pressedSegment = null);
    }
    if (!wasTrackingSelection) return;
    final segment = _selectableSegmentAt(details.globalPosition);
    if (segment != null) _onSegmentTap(segment);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!widget.enabled || !_hasSelection) return;
    final nextAlignment =
        _getAlignmentFromGlobalPosition(details.globalPosition);
    setState(() {
      _isDown = true;
      _isDragging = true;
      _mainAlign = nextAlignment;
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (!widget.enabled || !_hasSelection) {
      if (_isDragging || _isDown) {
        setState(() {
          _isDragging = false;
          _isDown = false;
        });
      }
      return;
    }
    final box = context.findRenderObject()! as RenderBox;
    final currentRelative = (_mainAlign + 1) / 2;
    final segmentWidth = 1.0 / widget.segments.length;
    final indicatorWidth = 1.0 / widget.segments.length;
    final draggableRange = 1.0 - indicatorWidth;
    final rawMainVelocity = widget.direction == Axis.horizontal
        ? details.velocity.pixelsPerSecond.dx
        : details.velocity.pixelsPerSecond.dy;
    final isRtlHorizontal = widget.direction == Axis.horizontal &&
        Directionality.of(context) == TextDirection.rtl;
    final mainVelocity = isRtlHorizontal ? -rawMainVelocity : rawMainVelocity;
    final mainExtent =
        widget.direction == Axis.horizontal ? box.size.width : box.size.height;
    final velocityX = (mainVelocity / mainExtent) / draggableRange;

    final targetSegmentIndex = DraggableIndicatorPhysics.computeTargetIndex(
      currentRelativeX: currentRelative,
      velocityX: velocityX,
      itemWidth: segmentWidth,
      itemCount: widget.segments.length,
    );

    final canSelect = widget.segments[targetSegmentIndex].enabled;
    final resolvedIndex = canSelect ? targetSegmentIndex : widget.selectedIndex;

    setState(() {
      _isDragging = false;
      _isDown = false;
      _mainAlign = _computeAlignmentForSegment(resolvedIndex);
    });

    if (canSelect && targetSegmentIndex != widget.selectedIndex) {
      try {
        widget.onSegmentSelected(targetSegmentIndex);
      } finally {
        _reconcileWithHost(targetSegmentIndex);
      }
    }
  }

  void _onDragCancel() {
    if (!widget.enabled || !_hasSelection) {
      if (_isDragging || _isDown) {
        setState(() {
          _isDragging = false;
          _isDown = false;
        });
      }
      return;
    }
    if (_isDragging) {
      final currentRelative = (_mainAlign + 1) / 2;
      final targetSegmentIndex = DraggableIndicatorPhysics.computeTargetIndex(
        currentRelativeX: currentRelative,
        velocityX: 0,
        itemWidth: 1.0 / widget.segments.length,
        itemCount: widget.segments.length,
      );
      final canSelect = widget.segments[targetSegmentIndex].enabled;
      final resolvedIndex =
          canSelect ? targetSegmentIndex : widget.selectedIndex;
      setState(() {
        _isDragging = false;
        _isDown = false;
        _mainAlign = _computeAlignmentForSegment(resolvedIndex);
      });
      if (canSelect && targetSegmentIndex != widget.selectedIndex) {
        try {
          widget.onSegmentSelected(targetSegmentIndex);
        } finally {
          _reconcileWithHost(targetSegmentIndex);
        }
      }
    } else {
      setState(() {
        _isDown = false;
        _mainAlign = _computeAlignmentForSegment(widget.selectedIndex);
      });
    }
  }

  void _onSegmentTap(int index) {
    if (!widget.enabled || !widget.segments[index].enabled) return;
    if (index != widget.selectedIndex) {
      widget.onSegmentSelected(index);
    }
  }

  void _onSegmentTapDown(int index) {
    if (_isTouchDelayed) return;
    if (!widget.enabled || !widget.segments[index].enabled) return;
    if (index != widget.selectedIndex) {
      _tapDownSelectedIndex = index;
      widget.onSegmentSelected(index);
    }
  }

  void _onSegmentGestureTap(int index) {
    final alreadyReported = _tapDownSelectedIndex == index;
    _tapDownSelectedIndex = null;
    if (alreadyReported) return;
    _onSegmentTap(index);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  static const double _kMinLensBleed = 24.0;

  /// How far outside the control a held touch may lift and still select.
  static const double _kReleaseReach = 70.0;

  static const _defaultDarkIndicatorColor =
      Color(0x4DEBEBF5); // rgba(235, 235, 245, 0.30)
  static const _defaultLightIndicatorShadow = [
    BoxShadow(
      color: Color(0x1F000000),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isLight = GlassTheme.brightnessOf(context) == Brightness.light;
    final themeStyle = GlassTheme.maybeOf(context)?.data.style;
    final isNativeTheme =
        themeStyle == GlassStyle.ios27 || themeStyle == GlassStyle.ios26;
    final rawIndicatorColor = widget.indicatorColor ??
        (isLight ? CupertinoColors.white : _defaultDarkIndicatorColor);
    final indicatorColor =
        CupertinoDynamicColor.resolve(rawIndicatorColor, context);
    final effectiveIndicatorColor = widget.enabled
        ? indicatorColor
        : indicatorColor.withValues(alpha: indicatorColor.a * 0.5);
    final restingShadows = (!isNativeTheme &&
            isLight &&
            widget.indicatorColor == null &&
            !_isDragging &&
            !_isDown)
        ? _defaultLightIndicatorShadow
        : null;
    final effectiveRestingShadows = widget.enabled
        ? restingShadows
        : restingShadows
            ?.map(
              (s) => s.copyWith(
                color: s.color.withValues(alpha: s.color.a * 0.5),
              ),
            )
            .toList(growable: false);
    final contentOpacity = widget.enabled ? 1.0 : 0.5;
    final hasSelection = _hasSelection;
    final canDrag = widget.enabled && hasSelection;
    final targetAlignment = hasSelection
        ? _computeAlignmentForSegment(widget.selectedIndex)
        : _mainAlign;

    // Indicator is slightly less rounded than the container to account for
    // the inset padding (2 px), unless explicitly overridden.
    // If the outer container is a perfect capsule (e.g. 9999.0), the indicator
    // is also a perfect capsule.
    final indicatorRadius = widget.indicatorBorderRadius ??
        (widget.borderRadius >= GlassDefaults.capsuleRadius
            ? GlassDefaults.capsuleRadius
            : (widget.borderRadius - 2.0)
                .clamp(0.0, GlassDefaults.capsuleRadius));

    final dynamicLabelColor = CupertinoDynamicColor.resolve(
      CupertinoTheme.of(context).textTheme.textStyle.color ??
          CupertinoColors.label,
      context,
    );

    final baseSelectedTextStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: dynamicLabelColor,
    ).merge(widget.selectedTextStyle);
    final restingSelectedTextColor = CupertinoDynamicColor.resolve(
      baseSelectedTextStyle.color ?? dynamicLabelColor,
      context,
    );
    final selectedTextStyle =
        baseSelectedTextStyle.copyWith(color: restingSelectedTextColor);

    final defaultUnselectedColor = isNativeTheme
        ? dynamicLabelColor
        : dynamicLabelColor.withValues(alpha: 0.6);
    final unselectedTextStyle = TextStyle(
      fontSize: 13,
      fontWeight: isNativeTheme ? FontWeight.w400 : FontWeight.w500,
      color: defaultUnselectedColor,
    ).merge(widget.unselectedTextStyle);
    final restingUnselectedTextColor = CupertinoDynamicColor.resolve(
      unselectedTextStyle.color ?? defaultUnselectedColor,
      context,
    );

    final restingSelectedIconColor = CupertinoDynamicColor.resolve(
      widget.selectedIconColor ?? restingSelectedTextColor,
      context,
    );
    final unselectedIconColor = CupertinoDynamicColor.resolve(
      widget.unselectedIconColor ?? restingUnselectedTextColor,
      context,
    );

    // Active-lens foreground contrast: as the solid resting pill dissolves into
    // the clear refractive glass lens (thickness: 0.0 → 0.15), an opaque
    // luminance-inverted pill (dark pill in Light Mode or light pill in Dark
    // Mode) automatically interpolates the selected text/icon color to
    // dynamicLabelColor unless overridden via activeSelectedColor.
    final isIndicatorInverted = widget.indicatorColor != null &&
        indicatorColor.a >= 0.5 &&
        (isLight
            ? indicatorColor.computeLuminance() < 0.5
            : indicatorColor.computeLuminance() > 0.5);
    final isTextColorInverted = isLight
        ? restingSelectedTextColor.computeLuminance() > 0.5
        : restingSelectedTextColor.computeLuminance() < 0.5;
    final isIconColorInverted = isLight
        ? restingSelectedIconColor.computeLuminance() > 0.5
        : restingSelectedIconColor.computeLuminance() < 0.5;
    final resolvedActiveSelectedColor = widget.activeSelectedColor != null
        ? CupertinoDynamicColor.resolve(widget.activeSelectedColor!, context)
        : null;
    final lensSelectedTextColor = resolvedActiveSelectedColor ??
        (isIndicatorInverted && isTextColorInverted
            ? dynamicLabelColor
            : restingSelectedTextColor);
    final lensSelectedIconColor = resolvedActiveSelectedColor ??
        (isIndicatorInverted && isIconColorInverted
            ? dynamicLabelColor
            : restingSelectedIconColor);
    final needsLensColorShift =
        lensSelectedTextColor != restingSelectedTextColor ||
            lensSelectedIconColor != restingSelectedIconColor;

    final configuredLens =
        widget.indicatorLens ?? IndicatorLensOptics.segmentedControl;
    final IndicatorLensOptics? nativeLens = configuredLens.enabled &&
            SegmentedControlContent.supportsNativeLens(quality: widget.quality)
        ? configuredLens
        : null;

    final Widget? unselectedVisuals = nativeLens != null
        ? IgnorePointer(
            child: ExcludeFocus(
              child: ExcludeSemantics(
                child: GlassControlledOpacity(
                  opacity: contentOpacity,
                  child: _buildVisualSegmentsFlex(
                    style: unselectedTextStyle,
                    iconColor: unselectedIconColor,
                  ),
                ),
              ),
            ),
          )
        : null;
    final Widget? restingSelectedVisuals = hasSelection && nativeLens != null
        ? GlassControlledOpacity(
            opacity: contentOpacity,
            child: _buildVisualSegmentsFlex(
              style: selectedTextStyle,
              iconColor: restingSelectedIconColor,
            ),
          )
        : null;

    final control = Listener(
      behavior: HitTestBehavior.opaque,
      // Raw pointer events fire BEFORE gesture recognizers and never compete
      // in the gesture arena, so _isDown is always set on the very first event,
      // unless the touch may still scroll the page.
      onPointerDown: widget.enabled ? _onPointerDown : null,
      // On finger/button lift, clear _isDown if not mid-drag.
      onPointerUp: widget.enabled
          ? (_) {
              if (mounted && !_isDragging && _isDown) {
                setState(() => _isDown = false);
              }
            }
          : null,
      onPointerCancel: widget.enabled ? _onPointerCancel : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragUpdate: canDrag && widget.direction == Axis.horizontal
            ? _onDragUpdate
            : null,
        onHorizontalDragEnd:
            canDrag && widget.direction == Axis.horizontal ? _onDragEnd : null,
        onHorizontalDragCancel: canDrag && widget.direction == Axis.horizontal
            ? _onDragCancel
            : null,
        onVerticalDragUpdate:
            canDrag && widget.direction == Axis.vertical ? _onDragUpdate : null,
        onVerticalDragEnd:
            canDrag && widget.direction == Axis.vertical ? _onDragEnd : null,
        onVerticalDragCancel:
            canDrag && widget.direction == Axis.vertical ? _onDragCancel : null,
        child: VelocitySpringBuilder(
          value: _mainAlign,
          teleportEpoch: _indicatorEpoch,
          springWhenActive: GlassSpring.interactive(),
          springWhenReleased: GlassSpring.snappy(
            duration: const Duration(milliseconds: 350),
          ),
          active: _isDragging,
          builder: (context, value, velocity, _) {
            final alignment = widget.direction == Axis.horizontal
                ? AlignmentDirectional(value, 0)
                : Alignment(0, value);
            final alignmentDelta = value - targetAlignment;
            final isMoving = hasSelection && alignmentDelta.abs() > 0.05;

            // Native iOS jelly (see IndicatorJellyPhysics). Horizontal only;
            // the lead/trail values are directional, so mirror in RTL.
            final jellyPhysics =
                widget.indicatorJelly ?? IndicatorJellyPhysics.native;
            return IndicatorJellyBuilder(
              target: _mainAlign,
              lead: value,
              itemCount: widget.segments.length,
              dragging: _isDragging,
              teleportEpoch: _indicatorEpoch,
              usePointVelocity: widget.direction == Axis.horizontal,
              physics: jellyPhysics,
              child: nativeLens != null
                  ? _buildSegmentsInteractionFlex()
                  : GlassControlledOpacity(
                      opacity: contentOpacity,
                      child: _buildSegmentsFlex(
                        selectedStyle: selectedTextStyle,
                        unselectedStyle: unselectedTextStyle,
                        selectedIconColor: restingSelectedIconColor,
                        unselectedIconColor: unselectedIconColor,
                        animateSelectedTextStyle: true,
                      ),
                    ),
              builder: (context, nativeJelly, segmentsChild) {
                final IndicatorJelly? jelly =
                    jellyPhysics.enabled && widget.direction == Axis.horizontal
                        ? (Directionality.of(context) == TextDirection.rtl
                            ? nativeJelly.mirrored
                            : nativeJelly)
                        : null;
                return SpringBuilder(
                  spring: GlassSpring.snappy(
                    duration: const Duration(milliseconds: 300),
                  ),
                  // Show glass bloom when: pressed, dragging, OR indicator is still
                  // settling toward its target. Threshold 0.05 matches
                  // tab_bar_internal.dart for consistent cross-component behaviour.
                  value: hasSelection && (_isDown || isMoving) ? 1.0 : 0.0,
                  builder: (context, thickness, child) {
                    final isPremiumQuality =
                        widget.quality == GlassQuality.premium;
                    // While the indicator is in transit to a newly selected segment
                    // (isMoving), the resting pill is not underneath selectedIndex
                    // yet even on the first frame before thickness ramps to 0.15.
                    final glassPhase =
                        isMoving ? 1.0 : (thickness / 0.15).clamp(0.0, 1.0);

                    if (nativeLens != null) {
                      if (!hasSelection) {
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            unselectedVisuals!,
                            KeyedSubtree(
                              key: const ValueKey<String>(
                                  'segments_interaction'),
                              child: child!,
                            ),
                          ],
                        );
                      }

                      final isResting =
                          !_isDown && !isMoving && thickness <= 0.001;
                      final clipBehavior = isResting
                          ? Clip.antiAlias
                          : Clip.antiAliasWithSaveLayer;
                      final textDirection = Directionality.of(context);
                      final resolvedAlignment =
                          alignment.resolve(textDirection);
                      final resolvedExpansion =
                          widget.indicatorExpansion.resolve(textDirection);
                      final maxExpansion = math.max(
                        math.max(
                            resolvedExpansion.left, resolvedExpansion.right),
                        math.max(
                            resolvedExpansion.top, resolvedExpansion.bottom),
                      );
                      final lensBleed =
                          math.max(_kMinLensBleed, maxExpansion + 12.0);
                      final classicTransform =
                          DraggableIndicatorPhysics.buildJellyTransform(
                        velocity: widget.direction == Axis.horizontal
                            ? Offset(velocity, 0)
                            : Offset(0, velocity),
                        maxDistortion: 0.8,
                        velocityScale: 10,
                      );
                      final selectedClipper = JellyClipper(
                        itemCount: widget.segments.length,
                        alignment: resolvedAlignment,
                        direction: widget.direction,
                        thickness: thickness,
                        expansion: resolvedExpansion,
                        transform: classicTransform,
                        jelly: jelly,
                        borderRadius: indicatorRadius,
                        indicatorPadding: EdgeInsets.zero,
                      );
                      final inverseClipper = JellyClipper(
                        itemCount: widget.segments.length,
                        alignment: resolvedAlignment,
                        direction: widget.direction,
                        thickness: thickness,
                        expansion: resolvedExpansion,
                        transform: classicTransform,
                        jelly: jelly,
                        borderRadius: indicatorRadius,
                        indicatorPadding: EdgeInsets.zero,
                        inverse: true,
                      );
                      final Widget selectedOverlayChild =
                          (needsLensColorShift && glassPhase > 0.0)
                              ? GlassControlledOpacity(
                                  opacity: contentOpacity,
                                  child: _buildVisualSegmentsFlex(
                                    style: selectedTextStyle.copyWith(
                                      color: Color.lerp(
                                        restingSelectedTextColor,
                                        lensSelectedTextColor,
                                        glassPhase,
                                      ),
                                    ),
                                    iconColor: Color.lerp(
                                      restingSelectedIconColor,
                                      lensSelectedIconColor,
                                      glassPhase,
                                    )!,
                                  ),
                                )
                              : restingSelectedVisuals!;

                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Pass 1 — solid resting pill below labels.
                          AnimatedGlassIndicator(
                            velocity: velocity,
                            jelly: jelly,
                            itemCount: widget.segments.length,
                            alignment: alignment,
                            direction: widget.direction,
                            thickness: thickness,
                            quality: widget.quality,
                            indicatorColor: effectiveIndicatorColor,
                            isBackgroundIndicator: false,
                            allowDefaultTabSelection: false,
                            borderRadius: indicatorRadius,
                            paintBackground: true,
                            paintGlass: false,
                            shadows: effectiveRestingShadows,
                            settings: widget.indicatorSettings,
                            pinchStrength: widget.indicatorPinchStrength,
                            expansion: widget.indicatorExpansion,
                            backgroundKey: widget.backgroundKey,
                          ),
                          // Pass 2 — unselected visuals outside the lens
                          // (inverse-clipped, non-interactive so the selected
                          // segment's hit-testing and focus ring are never
                          // punched out by the inverse clip).
                          ClipPath(
                            clipBehavior: Clip.antiAlias,
                            clipper: inverseClipper,
                            child: unselectedVisuals!,
                          ),
                          // Pass 2.5 — unclipped interactive hit-test, keyboard
                          // focus, and semantics layer across all segments.
                          KeyedSubtree(
                            key: const ValueKey<String>('segments_interaction'),
                            child: child!,
                          ),
                          // Pass 3 — glass lens with native backdrop warp
                          // (inner shadow painted above warped content below).
                          AnimatedGlassIndicator(
                            velocity: velocity,
                            jelly: jelly,
                            itemCount: widget.segments.length,
                            alignment: alignment,
                            direction: widget.direction,
                            thickness: thickness,
                            quality: widget.quality,
                            indicatorColor: indicatorColor,
                            isBackgroundIndicator: false,
                            allowDefaultTabSelection: false,
                            borderRadius: indicatorRadius,
                            paintBackground: false,
                            paintGlass: true,
                            paintInnerShadow: false,
                            lensOptics: nativeLens,
                            settings: widget.indicatorSettings,
                            pinchStrength: widget.indicatorPinchStrength,
                            expansion: widget.indicatorExpansion,
                            backgroundKey: widget.backgroundKey,
                          ),
                          // Pass 4 — selected-style segments warped through
                          // lens_content_warp.frag above the glass.
                          Positioned(
                            left: -lensBleed,
                            top: -lensBleed,
                            right: -lensBleed,
                            bottom: -lensBleed,
                            child: IgnorePointer(
                              child: ExcludeFocus(
                                child: ExcludeSemantics(
                                  child: LensContentWarp(
                                    optics: nativeLens,
                                    lift: thickness,
                                    clipBehavior: clipBehavior,
                                    backdrop: isLight
                                        ? const Color(0xFFF5F5F7)
                                        : const Color(0xFF2A2A2C),
                                    lensGeometry: (size) {
                                      final lens = selectedClipper.lensGeometry(
                                        Size(
                                          size.width - 2 * lensBleed,
                                          size.height - 2 * lensBleed,
                                        ),
                                      );
                                      return (
                                        rrect: lens.rrect.shift(
                                          Offset(lensBleed, lensBleed),
                                        ),
                                        transform: Matrix4.translationValues(
                                          lensBleed,
                                          lensBleed,
                                          0,
                                        )
                                          ..multiply(lens.transform)
                                          ..translateByDouble(
                                            -lensBleed,
                                            -lensBleed,
                                            0,
                                            1,
                                          ),
                                      );
                                    },
                                    child: Padding(
                                      padding: EdgeInsets.all(lensBleed),
                                      child: selectedOverlayChild,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Pass 5 — lens inner shadow on top of warped content
                          // (only mounted while lifted for zero idle overhead).
                          if (thickness > 0.05)
                            AnimatedGlassIndicator(
                              velocity: velocity,
                              jelly: jelly,
                              itemCount: widget.segments.length,
                              alignment: alignment,
                              direction: widget.direction,
                              thickness: thickness,
                              quality: widget.quality,
                              indicatorColor: indicatorColor,
                              isBackgroundIndicator: false,
                              allowDefaultTabSelection: false,
                              borderRadius: indicatorRadius,
                              paintBackground: false,
                              paintGlass: false,
                              paintInnerShadow: true,
                              settings: widget.indicatorSettings,
                              pinchStrength: widget.indicatorPinchStrength,
                              expansion: widget.indicatorExpansion,
                              backgroundKey: widget.backgroundKey,
                            ),
                        ],
                      );
                    }

                    final effectiveSegmentsChild =
                        (needsLensColorShift && glassPhase > 0.0)
                            ? GlassControlledOpacity(
                                opacity: contentOpacity,
                                child: _buildSegmentsFlex(
                                  selectedStyle: selectedTextStyle.copyWith(
                                    color: Color.lerp(
                                      restingSelectedTextColor,
                                      lensSelectedTextColor,
                                      glassPhase,
                                    ),
                                  ),
                                  unselectedStyle: unselectedTextStyle,
                                  selectedIconColor: Color.lerp(
                                    restingSelectedIconColor,
                                    lensSelectedIconColor,
                                    glassPhase,
                                  )!,
                                  unselectedIconColor: unselectedIconColor,
                                  animateSelectedTextStyle: false,
                                ),
                              )
                            : child!;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Pass 1 — solid background pill, always below labels.
                        // For non-premium quality the glass effect is also included
                        // here (single-pass, cheaper path).
                        if (hasSelection)
                          AnimatedGlassIndicator(
                            velocity: velocity,
                            jelly: jelly,
                            itemCount: widget.segments.length,
                            alignment: alignment,
                            direction: widget.direction,
                            thickness: thickness,
                            quality: widget.quality,
                            indicatorColor: effectiveIndicatorColor,
                            isBackgroundIndicator: false,
                            allowDefaultTabSelection: false,
                            borderRadius: indicatorRadius,
                            paintBackground: true,
                            paintGlass: !isPremiumQuality,
                            shadows: effectiveRestingShadows,
                            settings: widget.indicatorSettings,
                            pinchStrength: widget.indicatorPinchStrength,
                            expansion: widget.indicatorExpansion,
                            backgroundKey: widget.backgroundKey,
                          ),
                        // Segment labels paint between the two indicator passes so
                        // the premium glass layer above can refract them.
                        KeyedSubtree(
                          key: const ValueKey<String>('segments_content'),
                          child: effectiveSegmentsChild,
                        ),
                        // Pass 2 (premium only) — glass-only pass rendered ABOVE
                        // the labels so the shader samples and refracts them,
                        // matching the iOS 26 refraction seen in GlassTabBar.
                        if (hasSelection && isPremiumQuality)
                          AnimatedGlassIndicator(
                            velocity: velocity,
                            jelly: jelly,
                            itemCount: widget.segments.length,
                            alignment: alignment,
                            direction: widget.direction,
                            thickness: thickness,
                            quality: widget.quality,
                            indicatorColor: indicatorColor,
                            isBackgroundIndicator: false,
                            allowDefaultTabSelection: false,
                            borderRadius: indicatorRadius,
                            paintBackground: false,
                            paintGlass: true,
                            settings: widget.indicatorSettings,
                            pinchStrength: widget.indicatorPinchStrength,
                            expansion: widget.indicatorExpansion,
                            backgroundKey: widget.backgroundKey,
                          ),
                      ],
                    );
                  },
                  child: segmentsChild,
                );
              }, // IndicatorJellyBuilder builder
            ); // IndicatorJellyBuilder
          },
        ),
      ),
    );

    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        if (widget.enabled)
          ScrollTouchDelayRecognizer:
              GestureRecognizerFactoryWithHandlers<ScrollTouchDelayRecognizer>(
            () =>
                ScrollTouchDelayRecognizer(context: context, debugOwner: this),
            (instance) => instance
              ..onLongPressStart = _onHoldStart
              ..onLongPressMoveUpdate = _onHoldMoveUpdate
              ..onLongPressEnd = _onHoldEnd,
          ),
      },
      child: control,
    );
  }

  // ── Segment content builder ───────────────────────────────────────────────

  Widget _buildSegmentsFlex({
    required TextStyle selectedStyle,
    required TextStyle unselectedStyle,
    required Color selectedIconColor,
    required Color unselectedIconColor,
    required bool animateSelectedTextStyle,
  }) {
    final canDrag = widget.enabled && _hasSelection;
    return Flex(
      direction: widget.direction,
      children: [
        for (var i = 0; i < widget.segments.length; i++)
          Expanded(
            child: RepaintBoundary(
              child: GestureDetector(
                excludeFromSemantics: true,
                onTap: widget.enabled ? () => _onSegmentGestureTap(i) : null,
                onTapDown: canDrag ? (_) => _onSegmentTapDown(i) : null,
                onTapCancel:
                    canDrag ? () => _tapDownSelectedIndex = null : null,
                behavior: HitTestBehavior.opaque,
                child: GlassFocusRegion(
                  enabled: widget.enabled && widget.segments[i].enabled,
                  isButton: true,
                  tracksSelection: true,
                  isSelected: widget.selectedIndex == i,
                  semanticLabel: widget.segments[i].semanticLabel ??
                      widget.segments[i].label,
                  onKeyboardActivate:
                      widget.enabled && widget.segments[i].enabled
                          ? () => _onSegmentTap(i)
                          : null,
                  semanticOnTap: widget.enabled && widget.segments[i].enabled
                      ? () => _onSegmentTap(i)
                      : null,
                  shape: const LiquidRoundedRectangle(borderRadius: 8.0),
                  child: Center(
                    child: IgnorePointer(
                      ignoring: !widget.segments[i].enabled,
                      child: Opacity(
                        opacity: widget.segments[i].enabled ? 1.0 : 0.38,
                        child: _dimWhilePressed(
                          i,
                          child: _buildSegmentContent(
                            widget.segments[i],
                            isSelected: widget.selectedIndex == i,
                            selectedStyle: selectedStyle,
                            unselectedStyle: unselectedStyle,
                            selectedIconColor: selectedIconColor,
                            unselectedIconColor: unselectedIconColor,
                            animateStyle: !(widget.selectedIndex == i &&
                                !animateSelectedTextStyle),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Unclipped interactive hit-test, focus, and semantics layer used when
  /// two-layer [LensContentWarp] paints the segment visuals separately.
  ///
  /// Keeping hit-testing and [GlassFocusRegion] outside the inverse [ClipPath]
  /// ensures pressing directly on the selected segment still triggers pointer
  /// events, drags, hover highlights, focus rings, and VoiceOver hit-testing.
  Widget _buildSegmentsInteractionFlex() {
    final canDrag = widget.enabled && _hasSelection;
    return Flex(
      direction: widget.direction,
      children: [
        for (var i = 0; i < widget.segments.length; i++)
          Expanded(
            child: GestureDetector(
              excludeFromSemantics: true,
              onTap: widget.enabled ? () => _onSegmentGestureTap(i) : null,
              onTapDown: canDrag ? (_) => _onSegmentTapDown(i) : null,
              onTapCancel: canDrag ? () => _tapDownSelectedIndex = null : null,
              behavior: HitTestBehavior.opaque,
              child: GlassFocusRegion(
                enabled: widget.enabled && widget.segments[i].enabled,
                isButton: true,
                tracksSelection: true,
                isSelected: widget.selectedIndex == i,
                semanticLabel: widget.segments[i].semanticLabel ??
                    widget.segments[i].label,
                onKeyboardActivate: widget.enabled && widget.segments[i].enabled
                    ? () => _onSegmentTap(i)
                    : null,
                semanticOnTap: widget.enabled && widget.segments[i].enabled
                    ? () => _onSegmentTap(i)
                    : null,
                shape: const LiquidRoundedRectangle(borderRadius: 8.0),
                child: const SizedBox.expand(),
              ),
            ),
          ),
      ],
    );
  }

  /// Builds a pure visual (non-interactive, non-semantic) segment strip used
  /// for both the inverse-clipped unselected layer and the [LensContentWarp]
  /// selected overlay.
  Widget _buildVisualSegmentsFlex({
    required TextStyle style,
    required Color iconColor,
  }) {
    return Flex(
      direction: widget.direction,
      children: [
        for (var i = 0; i < widget.segments.length; i++)
          Expanded(
            child: Center(
              child: Opacity(
                opacity: widget.segments[i].enabled ? 1.0 : 0.38,
                child: _dimWhilePressed(
                  i,
                  child: _buildSegmentContent(
                    widget.segments[i],
                    isSelected: true,
                    selectedStyle: style,
                    unselectedStyle: style,
                    selectedIconColor: iconColor,
                    unselectedIconColor: iconColor,
                    animateStyle: false,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Fades the label under a held touch, with the timing of the native control.
  Widget _dimWhilePressed(int index, {required Widget child}) {
    return AnimatedOpacity(
      opacity: _pressedSegment == index ? 0.2 : 1.0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      child: child,
    );
  }

  /// Builds the content for a single segment — label only, icon only, or both.
  Widget _buildSegmentContent(
    GlassSegment tab, {
    required bool isSelected,
    required TextStyle selectedStyle,
    required TextStyle unselectedStyle,
    required Color selectedIconColor,
    required Color unselectedIconColor,
    required bool animateStyle,
  }) {
    final style = isSelected ? selectedStyle : unselectedStyle;
    final iconColor = isSelected ? selectedIconColor : unselectedIconColor;
    final styleDuration =
        animateStyle ? const Duration(milliseconds: 200) : Duration.zero;
    final hasLabel = tab.label != null && tab.label!.isNotEmpty;
    final hasIcon = tab.icon != null;

    if (hasIcon && hasLabel) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTheme(
            data: IconThemeData(
              color: iconColor,
              size: 16,
            ),
            child: tab.icon!,
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: styleDuration,
            style: style,
            child: Text(
              tab.label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    if (hasIcon) {
      return IconTheme(
        data: IconThemeData(color: iconColor, size: 20),
        child: tab.icon!,
      );
    }

    return AnimatedDefaultTextStyle(
      duration: styleDuration,
      style: style,
      child: Text(
        tab.label ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

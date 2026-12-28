import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../../src/renderer/liquid_glass_renderer.dart';

import '../../constants/glass_defaults.dart';
import '../../src/types/glass_interaction_behavior.dart';
import '../../src/widgets/shared/lens_inner_shadow_painter.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_style.dart';
import '../../utils/draggable_indicator_physics.dart';
import '../../utils/glass_spring.dart';
import '../shared/glass_effect.dart';
import '../shared/glass_focus_region.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';

/// A glass morphism slider following Apple's iOS 26 design patterns.
///
/// [GlassSlider] provides a sophisticated slider with glass track, draggable
/// thumb with jelly physics, and smooth animations. It matches iOS's UISlider
/// appearance and behavior with glass morphism effects.
///
/// ## Key Features
///
/// - **Glass Track**: Background track with glass effect
/// - **Active Track**: Colored portion showing current value
/// - **Jelly Thumb**: Draggable thumb with organic squash/stretch physics
/// - **Haptic Feedback**: Subtle feedback when reaching discrete values
/// - **Continuous or Discrete**: Support for continuous values or divisions
/// - **Customizable**: Full control over colors, sizes, and shapes
///
/// ## Usage
///
/// ### Basic Usage (Continuous)
/// ```dart
/// double volume = 0.5;
///
/// GlassSlider(
///   value: volume,
///   onChanged: (value) {
///     setState(() => volume = value);
///   },
/// )
/// ```
///
/// ### Discrete Values
/// ```dart
/// double brightness = 3.0;
///
/// GlassSlider(
///   value: brightness,
///   min: 0.0,
///   max: 5.0,
///   divisions: 5,
///   onChanged: (value) {
///     setState(() => brightness = value);
///   },
/// )
/// ```
///
/// ### Within LiquidGlassLayer (Grouped Mode)
/// ```dart
/// AdaptiveLiquidGlassLayer(
///   settings: LiquidGlassSettings(
///     thickness: 30,
///     blur: 3,
///     refractiveIndex: 1.59,
///   ),
///   child: Column(
///     children: [
///       GlassSlider(
///         value: volume,
///         onChanged: (value) => setVolume(value),
///         label: 'Volume',
///       ),
///     ],
///   ),
/// )
/// ```
///
/// ### Standalone Mode
/// ```dart
/// GlassSlider(
///   value: brightness,
///   onChanged: (value) => setBrightness(value),
///   useOwnLayer: true,
///   settings: LiquidGlassSettings(
///     thickness: 30,
///     blur: 3,
///   ),
/// )
/// ```
///
/// ### Custom Styling
/// ```dart
/// GlassSlider(
///   value: temperature,
///   min: 0,
///   max: 100,
///   onChanged: (value) => setTemperature(value),
///   activeColor: Colors.red,
///   thumbColor: Colors.red,
///   trackHeight: 6,
///   thumbRadius: 16,
/// )
/// ```
class GlassSlider extends StatefulWidget {
  /// Creates a glass slider.
  const GlassSlider({
    required this.value,
    required this.onChanged,
    super.key,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.label,
    this.activeColor,
    this.inactiveColor,
    this.thumbColor = CupertinoColors.white,
    this.thumbShadow,
    this.trackHeight = 6.0,
    this.thumbRadius = 15.0,
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    // ── iOS 26 interaction ──────────────────────────────────────────────────────
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.glowColor,
    this.glowRadius = 1.5,
    this.focusNode,
    this.autofocus = false,
    this.semanticFormatterCallback,
  });

  // ===========================================================================
  // Slider Properties
  // ===========================================================================

  /// The current value of the slider.
  ///
  /// Must be between [min] and [max].
  final double value;

  /// Called when the user is selecting a new value.
  final ValueChanged<double>? onChanged;

  /// Called when the user starts dragging the slider.
  final ValueChanged<double>? onChangeStart;

  /// Called when the user finishes dragging the slider.
  final ValueChanged<double>? onChangeEnd;

  /// The minimum value of the slider.
  ///
  /// Defaults to 0.0.
  final double min;

  /// The maximum value of the slider.
  ///
  /// Defaults to 1.0.
  final double max;

  /// The number of discrete divisions.
  ///
  /// If null, the slider is continuous. If provided, the slider will snap
  /// to discrete values.
  final int? divisions;

  /// What screen readers call the slider, such as "Speed".
  ///
  /// Without it the slider has no name of its own, as a `UISlider` or a
  /// SwiftUI `Slider` without a label: VoiceOver reads its value and its
  /// role ("33%, adjustable"), or the name of a parent that merges it.
  final String? label;

  /// Formats the value a screen reader announces, and the values an
  /// increment or decrement reaches, as Material's
  /// `Slider.semanticFormatterCallback` does (for example
  /// `(v) => '${v.toStringAsFixed(1)}x'` for a speed).
  ///
  /// It receives the value in [min]..[max]. If null, the value is announced
  /// as a percentage of the range.
  ///
  /// It runs three times on every build of the slider (the value and the two
  /// values an adjustment reaches), every frame of a drag included, so keep
  /// it cheap and pure, as Material's must be in practice: no side effects,
  /// and the same string for the same value.
  final String Function(double value)? semanticFormatterCallback;

  // ===========================================================================
  // Style Properties
  // ===========================================================================

  /// Color of the active track (left of thumb).
  ///
  /// If null, defaults to white with 80% opacity.
  final Color? activeColor;

  /// Color of the inactive track (right of thumb).
  ///
  /// If null, defaults to white with 20% opacity.
  final Color? inactiveColor;

  /// Color of the thumb.
  ///
  /// Defaults to white.
  final Color thumbColor;

  /// Shadows cast by the resting thumb, painted outside the glass clip.
  ///
  /// When null, uses a soft black shadow at 15% opacity with an 8 logical-pixel
  /// blur and a 2 logical-pixel downward offset. An empty list disables it.
  /// Each shadow's color alpha is multiplied by the interaction/material fade;
  /// its blur, spread and offset remain unchanged while pressing and releasing.
  /// This controls the thumb only, independently of glass surface elevation.
  ///
  /// To restore the stronger default used before this option was introduced:
  /// ```dart
  /// thumbShadow: const [
  ///   BoxShadow(
  ///     color: Color.from(alpha: 0.25, red: 0, green: 0, blue: 0),
  ///     blurRadius: 8,
  ///     offset: Offset(0, 2),
  ///   ),
  /// ],
  /// ```
  final List<BoxShadow>? thumbShadow;

  /// Height of the track.
  ///
  /// Defaults to 6.0 (matching native iOS 26 & 27 `UISlider`).
  final double trackHeight;

  /// Radius of the thumb.
  ///
  /// Defaults to 14.0 (iOS standard).
  final double thumbRadius;

  // ===========================================================================
  // Glass Effect Properties
  // ===========================================================================

  /// Glass effect settings (only used when [useOwnLayer] is true).
  final LiquidGlassSettings? settings;

  /// Whether to create its own layer or use grouped glass.
  ///
  /// Defaults to false (grouped mode).
  final bool useOwnLayer;

  /// Rendering quality for the lifted liquid lens during press and drag.
  ///
  /// Defaults to [GlassQuality.premium] on [GlassStyle.ios27] / [GlassStyle.ios26]
  /// ([GlassStyle.classic] keeps [GlassQuality.standard]), which renders the
  /// calibrated 3D paraxial liquid lens when the thumb is pressed or dragged and
  /// mounts zero shader layers at rest. Falls back to [GlassQuality.standard]
  /// automatically on Skia/Web or when capped by [GlassAdaptiveScope].
  final GlassQuality? quality;

  // ── iOS 26 interaction ────────────────────────────────────────────────────

  /// Controls which iOS 26 interaction effects are active on the thumb.
  ///
  /// | Value | Glow on drag |
  /// |---|---|
  /// | `none` | ✗ |
  /// | `glowOnly` | ✓ |
  /// | `scaleOnly` | ✗ |
  /// | `full` *(default)* | ✓ |
  ///
  /// Set to [GlassInteractionBehavior.none] to suppress the drag glow entirely.
  final GlassInteractionBehavior interactionBehavior;

  /// Colour of the drag glow on the thumb.
  ///
  /// Only active when [interactionBehavior] includes glow. Defaults to a
  /// soft white (~12% opacity) — same as [GlassTextField].
  final Color? glowColor;

  /// Spread radius of the drag glow relative to the thumb’s shorter dimension.
  ///
  /// Defaults to `1.5` (150% of thumb height), matching [GlassTextField].
  final double glowRadius;

  /// Externally provided focus node.
  final FocusNode? focusNode;

  /// Whether to request focus immediately.
  final bool autofocus;

  @override
  State<GlassSlider> createState() => _GlassSliderState();
}

class _GlassSliderState extends State<GlassSlider>
    with TickerProviderStateMixin {
  static const _defaultThumbShadow = [
    BoxShadow(
      color: Color.from(alpha: 0.15, red: 0, green: 0, blue: 0),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  double? _dragValue;
  bool _isDragging = false;
  bool _hasStartedDrag = false;
  int _dragGeneration = 0;
  // Scale (squash/stretch) and jelly controller
  late AnimationController _scaleController;
  late CurvedAnimation _scaleCurve;
  late Animation<double> _scaleAnimation;
  late SingleSpringController _jellyController;

  final ValueNotifier<bool> _isHovered = ValueNotifier(false);
  final ValueNotifier<bool> _isFocused = ValueNotifier(false);

  late AnimationController _thicknessController;
  late CurvedAnimation _thicknessCurve;
  late Animation<double> _thicknessAnimation;

  @override
  void initState() {
    super.initState();

    // Scale controller for thumb size change when dragging
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    // iOS 26 & 27 (_UISliderGlassVisualElement): defaultExpansionFactor = 1.55
    // (37.0 × 24.0 pt resting thumb expands to 57.35 × 37.20 pt when lifted).
    _scaleCurve = CurvedAnimation(
      parent: _scaleController,
      curve: Curves.easeOutBack, // Slight overshoot for organic feel
      reverseCurve: Curves.easeInCubic,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.55,
    ).animate(_scaleCurve);

    // Simple 0→1 hold: fades the white pill out on press-down and
    // keeps it clear for the entire drag. Reverses back on release.
    _thicknessController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _thicknessCurve = CurvedAnimation(
      parent: _thicknessController,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    _thicknessAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_thicknessCurve);

    // Jelly spring: snappy with slight bounce for organic squash/stretch.
    // The controller drives a normalised position; its VELOCITY is what
    // feeds buildJellyTransform for the squash/stretch matrix.
    _jellyController = SingleSpringController(
      vsync: this,
      spring: GlassSpring.snappy(
        duration: const Duration(milliseconds: 350),
      ),
      initialValue: 0.0,
    );
    _thumbListenable = Listenable.merge([
      _scaleController,
      _thicknessController,
      _jellyController,
    ]);
  }

  late final Listenable _thumbListenable;

  static bool _hasValidRangeFor(GlassSlider slider) =>
      slider.min.isFinite &&
      slider.max.isFinite &&
      slider.max > slider.min &&
      (slider.max - slider.min).isFinite;

  static bool _isInteractive(GlassSlider slider) =>
      slider.onChanged != null && _hasValidRangeFor(slider);

  bool get _hasValidRange => _hasValidRangeFor(widget);

  bool get _effectiveEnabled => _isInteractive(widget);

  double get _fallbackValue => widget.min.isFinite ? widget.min : 0.0;

  int? get _effectiveDivisions {
    final divisions = widget.divisions;
    return (divisions != null && divisions > 0) ? divisions : null;
  }

  double _sanitizeValue(double value) {
    if (!_hasValidRange || value.isNaN) {
      return _fallbackValue;
    }
    return value.clamp(widget.min, widget.max);
  }

  double _normalizeValue(double value) {
    if (!_hasValidRange || value.isNaN) {
      return 0.0;
    }
    final clamped = value.clamp(widget.min, widget.max);
    final normalized = (clamped - widget.min) / (widget.max - widget.min);
    if (!normalized.isFinite) {
      return 0.0;
    }
    return normalized.clamp(0.0, 1.0);
  }

  @override
  void didUpdateWidget(covariant GlassSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasInteractive = _isInteractive(oldWidget);
    final isInteractive = _isInteractive(widget);
    if (wasInteractive && !isInteractive) {
      // Disabled mid-drag (or range collapsed to max <= min / non-finite):
      // RawGestureDetector removes the drag recognizer without firing
      // onCancel/onEnd, so clear lifted state & GPU shader hold now and
      // deliver onChangeEnd after the frame so callers can safely setState.
      final hadStartedDrag = _hasStartedDrag;
      final dragValue = _dragValue;
      final endValue = dragValue != null && dragValue.isFinite
          ? (_hasValidRange ? _sanitizeValue(dragValue) : dragValue)
          : _sanitizeValue(widget.value);
      final onEnd = widget.onChangeEnd ?? oldWidget.onChangeEnd;
      final gen = ++_dragGeneration;
      _isDragging = false;
      _hasStartedDrag = false;
      _dragValue = null;
      _scaleController.value = 0.0;
      _thicknessController.value = 0.0;
      _jellyController.setValue(_jellyController.value);
      _isHovered.value = false;
      _isFocused.value = false;
      if (hadStartedDrag && onEnd != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _dragGeneration == gen) {
            onEnd(endValue);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _scaleCurve.dispose();
    _thicknessCurve.dispose();
    _scaleController.dispose();
    _thicknessController.dispose();
    _jellyController.dispose();
    _isHovered.dispose();
    _isFocused.dispose();
    super.dispose();
  }

  double _normalizedToValue(double normalized) {
    if (!_hasValidRange) return _fallbackValue;
    return widget.min + (normalized * (widget.max - widget.min));
  }

  /// The [value] a screen reader announces: the app's format, else the
  /// percentage of the range ([normalized]).
  String _semanticValue(double value, double normalized) =>
      widget.semanticFormatterCallback?.call(value) ??
      '${(normalized * 100).round()}%';

  void _handleDragDown(DragDownDetails details) {
    // Instant visual response on touch down (iOS 26)
    if (_isDragging || !_effectiveEnabled) return;

    setState(() {
      _isDragging = true;
    });
    unawaited(_scaleController.forward());
    // Fade the white pill out; stays clear for the whole drag
    unawaited(_thicknessController.forward());
  }

  void _handleDragStart(DragStartDetails details) {
    if (!_effectiveEnabled || !_isDragging) return;
    _hasStartedDrag = true;
    _dragGeneration++;
    // Only call onChangeStart once per interaction
    widget.onChangeStart?.call(_sanitizeValue(widget.value));
  }

  void _handleDragUpdate(
      DragUpdateDetails details, BoxConstraints constraints) {
    if (!_effectiveEnabled || !_isDragging) return;
    final box = context.findRenderObject()! as RenderBox;
    final localPosition = box.globalToLocal(details.globalPosition);

    // Calculate normalized position (0-1)
    final trackWidth = constraints.maxWidth - (widget.thumbRadius * 2);
    if (trackWidth <= 0 || !trackWidth.isFinite) return;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final rawNormalizedX =
        ((localPosition.dx - widget.thumbRadius) / trackWidth).clamp(0.0, 1.0);
    final normalizedX = isRtl ? 1.0 - rawNormalizedX : rawNormalizedX;

    // Feed the spring controller with the new normalised position.
    // Its velocity property produces smooth, spring-based values that
    // buildJellyTransform can use for organic squash/stretch.
    _jellyController.animateTo(normalizedX);

    // Convert to value
    var newValue = _normalizedToValue(normalizedX);

    // Snap to divisions if provided and positive
    final divisions = _effectiveDivisions;
    if (divisions != null) {
      final stepSize = (widget.max - widget.min) / divisions;
      if (stepSize > 0 && stepSize.isFinite) {
        newValue = ((newValue - widget.min) / stepSize).round() * stepSize +
            widget.min;
        newValue = newValue.clamp(widget.min, widget.max);

        // Haptic feedback on division change
        if (_dragValue != null && newValue != _dragValue) {
          unawaited(HapticFeedback.selectionClick());
        }
      }
    }

    setState(() {
      _dragValue = newValue;
    });

    widget.onChanged?.call(newValue);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    final hadStartedDrag = _hasStartedDrag;
    // The value the drag last reported, which the slider may not have been
    // rebuilt with yet: the last move and the lift can arrive in one frame.
    final endValue = _sanitizeValue(_dragValue ?? widget.value);
    _cleanupDrag();
    if (hadStartedDrag) {
      widget.onChangeEnd?.call(endValue);
    }
  }

  void _handleDragCancel() {
    _cleanupDrag();
  }

  void _cleanupDrag() {
    if (!_isDragging) return;
    _dragGeneration++;

    setState(() {
      _isDragging = false;
      _hasStartedDrag = false;
      _dragValue = null;
    });

    // Scale down thumb when ending drag
    unawaited(_scaleController.reverse());

    // Fade the white pill back in on release
    unawaited(_thicknessController.reverse());

    // Let the spring settle — this produces the elastic bounce-back jelly
    // animation as the velocity decays through the spring curve.
    // (No need to reset; the spring naturally settles to its current target.)
  }

  /// Moves the slider to [newValue] in one step, reporting the start, the
  /// change and the end, as Flutter's Slider does for a screen-reader or
  /// keyboard adjustment.
  void _adjustTo(double newValue) {
    if (!_effectiveEnabled) return;
    final clamped = _sanitizeValue(newValue);
    widget.onChangeStart?.call(_sanitizeValue(widget.value));
    widget.onChanged?.call(clamped);
    widget.onChangeEnd?.call(clamped);
  }

  // Cache effectiveQuality at state level to make it accessible in _buildThumbGlass
  GlassQuality? _effectiveQuality;

  @override
  Widget build(BuildContext context) {
    // Inherit quality from parent layer or theme if not explicitly set
    _effectiveQuality = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: widget.quality,
      fallback: GlassThemeHelpers.nativeStyleQuality(context),
    );

    final hasValidRange = _hasValidRange;
    final effectiveEnabled = _effectiveEnabled;
    final isDisabled = !effectiveEnabled;

    final effectiveValue = _sanitizeValue(_dragValue ?? widget.value);
    final normalizedValue = _normalizeValue(effectiveValue);

    // Performance: Cache color calculations - these allocate on every build
    final brightness = GlassTheme.brightnessOf(context);
    final isDark = brightness == Brightness.dark;
    final activeColor =
        widget.activeColor ?? CupertinoColors.systemBlue.resolveFrom(context);
    final inactiveColor = widget.inactiveColor ??
        (brightness == Brightness.light
            ? CupertinoColors.black.withValues(alpha: 0.10)
            : CupertinoColors.white.withValues(alpha: 0.10));

    return LayoutBuilder(
      builder: (context, constraints) {
        final isRtl = Directionality.of(context) == TextDirection.rtl;
        final trackWidth = constraints.maxWidth - (widget.thumbRadius * 2);
        final thumbPosition = widget.thumbRadius +
            (trackWidth * (isRtl ? 1.0 - normalizedValue : normalizedValue));

        final baseValue = _sanitizeValue(widget.value);
        final step = hasValidRange
            ? (widget.max - widget.min) / (_effectiveDivisions ?? 10)
            : 0.0;
        final increasedValue =
            hasValidRange ? _sanitizeValue(baseValue + step) : _fallbackValue;
        final decreasedValue =
            hasValidRange ? _sanitizeValue(baseValue - step) : _fallbackValue;

        final normalizedIncreased = _normalizeValue(increasedValue);
        final normalizedDecreased = _normalizeValue(decreasedValue);

        final thumbHeight = widget.thumbRadius * 1.6;
        final thumbWidth = thumbHeight * (37.0 / 24.0);

        return GlassFocusRegion(
          enabled: effectiveEnabled,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          semanticLabel: widget.label,
          isSlider: true,
          semanticValue: _semanticValue(effectiveValue, normalizedValue),
          semanticIncreasedValue:
              _semanticValue(increasedValue, normalizedIncreased),
          semanticDecreasedValue:
              _semanticValue(decreasedValue, normalizedDecreased),
          semanticOnIncrease:
              effectiveEnabled ? () => _adjustTo(increasedValue) : null,
          semanticOnDecrease:
              effectiveEnabled ? () => _adjustTo(decreasedValue) : null,
          shape: const StadiumBorder(),
          isFocusedNotifier: _isFocused,
          isHoveredNotifier: _isHovered,
          // Sliders are adjusted with arrow keys, Space/Enter don't activate them natively
          onKeyboardActivate: null,
          // One step per arrow key, reported as one adjustment.
          onKeyboardIncrease:
              effectiveEnabled ? () => _adjustTo(increasedValue) : null,
          onKeyboardDecrease:
              effectiveEnabled ? () => _adjustTo(decreasedValue) : null,
          child: RepaintBoundary(
            child: Opacity(
              opacity: isDisabled ? 0.5 : 1.0,
              child: RawGestureDetector(
                gestures: isDisabled
                    ? const <Type, GestureRecognizerFactory>{}
                    : <Type, GestureRecognizerFactory>{
                        HorizontalDragGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                                HorizontalDragGestureRecognizer>(
                          () =>
                              HorizontalDragGestureRecognizer(debugOwner: this),
                          (HorizontalDragGestureRecognizer instance) {
                            instance
                              ..gestureSettings =
                                  const DeviceGestureSettings(touchSlop: 4.0)
                              ..onDown = _handleDragDown
                              ..onStart = _handleDragStart
                              ..onUpdate = (details) {
                                _handleDragUpdate(details, constraints);
                              }
                              ..onEnd = _handleDragEnd
                              ..onCancel = _handleDragCancel;
                          },
                        ),
                      },
                child: SizedBox(
                  height: widget.thumbRadius * 2 + 16,
                  width: constraints.maxWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Track (centered vertically)
                      Positioned.fill(
                        child: Center(
                          child: SizedBox(
                            height: widget.trackHeight,
                            child: Stack(
                              children: [
                                // Full inactive track (iOS 26 & 27 style)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: inactiveColor,
                                      borderRadius: BorderRadius.circular(
                                        widget.trackHeight / 2,
                                      ),
                                    ),
                                  ),
                                ),

                                // Active track (terminates at thumbPosition with
                                // rounded cap r = trackHeight / 2, matching native
                                // _UISliderGlassVisualElement when seen through the
                                // clear lifted lens).
                                if (normalizedValue > 0)
                                  Positioned(
                                    left: isRtl
                                        ? (normalizedValue >= 1.0
                                            ? 0.0
                                            : thumbPosition)
                                        : 0.0,
                                    right: isRtl
                                        ? 0.0
                                        : (normalizedValue >= 1.0
                                            ? 0.0
                                            : (constraints.maxWidth -
                                                thumbPosition)),
                                    top: 0,
                                    bottom: 0,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: activeColor,
                                        borderRadius: BorderRadius.circular(
                                          widget.trackHeight / 2,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Thumb (iOS 26 & 27: symmetric 1.55x expansion around thumbPosition)
                      AnimatedBuilder(
                        animation: _thumbListenable,
                        builder: (context, child) {
                          final scale = _scaleAnimation.value;

                          // Calculate actual thumb size after scaling for symmetric centering
                          final scaledThumbWidth = thumbWidth * scale;
                          final scaledThumbHeight = thumbHeight * scale;
                          final leftPosition =
                              thumbPosition - (scaledThumbWidth / 2);
                          final topPosition = (widget.thumbRadius * 2 +
                                  16 -
                                  scaledThumbHeight) /
                              2;

                          // Spring-based jelly: velocity from the spring controller
                          // produces smooth squash/stretch with natural deceleration
                          // and elastic bounce-back — matching tab bar/bottom bar.
                          final jellyVelocity = _jellyController.velocity;
                          final jellyTransform =
                              DraggableIndicatorPhysics.buildJellyTransform(
                            velocity: Offset(jellyVelocity, 0),
                            maxDistortion: 0.6,
                            // Slider spring tracks 0→1 normalised position,
                            // producing velocities of ~1-3 units/sec (vs tab bar's
                            // 10-20+). Scale down so these smaller velocities
                            // produce visible squash/stretch.
                            velocityScale: 2,
                          );

                          return Positioned(
                            left: leftPosition,
                            top: topPosition,
                            child: Transform(
                              alignment: Alignment.center,
                              transform: jellyTransform,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  _buildThumbGlass(scale, isDark),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildThumbGlass(double scale, bool isDark) {
    final thumbHeight = widget.thumbRadius * 1.6;
    final thumbWidth = thumbHeight * (37.0 / 24.0);
    final borderRadius = thumbHeight / 2;

    // Calculate transition value (0 = at rest, 1 = fully dragging)
    final transition = _thicknessAnimation.value;

    // Standard: same rim/light math as AnimatedGlassIndicator pill.
    //   Dampeners in GlassEffect.build(): rimThickness×0.35, lightIntensity×0.6.
    // Premium: original values preserved exactly — no change to Premium rendering.
    final isStdPath =
        (_effectiveQuality ?? GlassQuality.standard) == GlassQuality.standard;

    // iOS 26: Dynamic size matching GlassSwitch pattern
    // The glass shell grows with the scale animation
    final totalWidth = thumbWidth * scale;
    final totalHeight = thumbHeight * scale;

    // iOS 26: Material content wrapped in Opacity (matches GlassSwitch pattern).
    // Using Opacity widget (not color alpha) is critical for Impeller: it
    // properly removes the child from the compositing tree, allowing the
    // native LiquidGlass refraction to show through when the material fades.
    final materialOpacity = (1.0 - transition * 1.35).clamp(0.0, 1.0);
    final thumbShadow = widget.thumbShadow ?? _defaultThumbShadow;
    final shadowOpacity = (1.0 - transition) * materialOpacity;
    final materialContent = Opacity(
      opacity: materialOpacity,
      child: Container(
        width: totalWidth,
        height: totalHeight,
        decoration: BoxDecoration(
          color: widget.thumbColor.withValues(alpha: 1.0),
          borderRadius: BorderRadius.circular(totalHeight / 2),
        ),
      ),
    );

    // Use exact stadium SDF for the thumb — eliminates squircle drift.
    final thumbShape = LiquidRoundedRectangle(
      borderRadius: totalHeight / 2,
    );

    final theme = GlassTheme.maybeOf(context)?.data;
    final style = theme?.style ?? GlassStyle.ios27;
    final thumbTint = isDark
        ? const Color.from(alpha: 0.08, red: 1, green: 1, blue: 1)
        : const Color.from(alpha: 0.12, red: 0.88, green: 0.88, blue: 0.90);
    final eraBase = switch (style) {
      GlassStyle.classic => LiquidGlassSettings(
          glassColor: thumbTint,
          refractiveIndex: isDark ? 1.3 : 1.4,
          thickness: isDark ? 13 : 17,
          lightIntensity: isStdPath
              ? 0.0
              : 1.8, // no specular on synthetic path; premium unchanged
          blur: 0,
          lightAngle: GlassDefaults.lightAngle,
        ),
      GlassStyle.ios26 => LiquidGlassSettings.ios26Indicator.copyWith(
          refractiveIndex: 1.07,
          rimShade: 1.0,
          rimShadeEnds: 0.56,
          rimLight: 1.0,
        ),
      GlassStyle.ios27 => LiquidGlassSettings.ios27Indicator.copyWith(
          refractiveIndex: 1.07,
        ),
    };
    final themedThumbSettings =
        theme?.indicatorSettingsFor(context)?.applyTo(eraBase) ?? eraBase;
    final rawThumbSettings = widget.settings ?? themedThumbSettings;
    final hasNativeRim =
        rawThumbSettings.rimLight > 0 || rawThumbSettings.rimShade > 0;
    final resolvedThumbSettings = rawThumbSettings.copyWith(
      blur: 0,
      frost: 0,
      glassColor: isStdPath &&
              rawThumbSettings.glassColor.a == 0 &&
              (isDark || !hasNativeRim)
          ? thumbTint
          : null,
    );
    final useIos27Lens =
        resolvedThumbSettings.lensModel == GlassLensModel.paraxial;

    // CRITICAL: Outer SizedBox with dynamic size ensures proper premium rendering
    return SizedBox(
      width: totalWidth,
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Paint outside GlassEffect's shape clip, in the same thumb transform.
          // Fold the material fade into each shadow's alpha to avoid an
          // extra opacity layer around the blurred shadow on Impeller. Keep
          // slot 0 occupied with SizedBox.shrink() once fully faded so
          // GlassEffect never shifts index mid-drag and zero-alpha blurs skip.
          if (thumbShadow.isNotEmpty)
            shadowOpacity > 0.0
                ? Positioned.fill(
                    child: Center(
                      child: SizedBox(
                        width: thumbWidth,
                        height: thumbHeight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(borderRadius),
                            boxShadow: [
                              for (final shadow in thumbShadow)
                                shadow.copyWith(
                                  color: shadow.color.withValues(
                                    alpha: shadow.color.a * shadowOpacity,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          GlassEffect(
            shape: thumbShape,
            settings: resolvedThumbSettings,
            rimThickness: isStdPath
                ? (isDark ? 0.5 : 0.7)
                : 0.5, // slightly thicker rim in light mode
            ambientRim: isStdPath
                ? (isDark ? 0.08 : 0.15)
                : 0.1, // stronger ambient ring in light mode
            baseAlphaMultiplier: isStdPath
                ? (isDark ? 0.0 : 0.04)
                : 0.08, // near-clear body — refraction provides visibility
            edgeAlphaMultiplier: isStdPath
                ? (isDark ? 0.15 : 0.28)
                : 0, // stronger edge contrast in light mode
            quality: _effectiveQuality ?? GlassQuality.standard,
            interactionIntensity: transition,
            child: SizedBox(
              width: totalWidth,
              height: totalHeight,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Glass shell footprint (crucial for proper shader rendering)
                  Positioned.fill(
                      child: Container(color: const Color(0x00000000))),

                  // Physical material content (centered, original size)
                  materialContent,

                  // Additive thumb drag glow — driven directly by [transition]
                  // rather than a lazily-mounted GlassGlow (whose Listener
                  // would miss the gesture's initial PointerDownEvent) and
                  // painted inline with 0 extra Tickers, 0 Opacity saveLayers,
                  // and 0 MaskFilter.blur passes.
                  if (transition > 0.05 &&
                      widget.interactionBehavior.hasGlow &&
                      widget.glowRadius > 0.0)
                    Builder(
                      builder: (context) {
                        final baseColor = widget.glowColor ??
                            (useIos27Lens
                                ? const Color(0x00000000)
                                : const Color(0x1FFFFFFF));
                        if (baseColor.a <= 0.0) return const SizedBox.shrink();
                        return IgnorePointer(
                          child: CustomPaint(
                            size: Size(thumbWidth, thumbHeight),
                            painter: _SliderThumbGlowPainter(
                              color: baseColor.withValues(
                                alpha:
                                    (baseColor.a * transition).clamp(0.0, 1.0),
                              ),
                              radiusMultiplier: widget.glowRadius,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          if (transition > 0.05)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: LensInnerShadowPainter(
                    borderRadius: totalHeight / 2,
                    opacity: transition,
                    shadowOpacity: resolvedThumbSettings.rimShade > 0.0
                        ? LensInnerShadowPainter.defaultShadowOpacity
                        : LensInnerShadowPainter.classicShadowOpacity,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SliderThumbGlowPainter extends CustomPainter {
  const _SliderThumbGlowPainter({
    required this.color,
    required this.radiusMultiplier,
  });

  final Color color;
  final double radiusMultiplier;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a <= 0.0 || radiusMultiplier <= 0.0 || size.isEmpty) return;
    final shortSide = size.shortestSide;
    final radius = radiusMultiplier * shortSide;
    if (!radius.isFinite || radius <= 0.0) return;

    final bounds = Offset.zero & size;
    final center = bounds.center;
    final rrect = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(size.height / 2),
    );
    final circleBounds = Rect.fromCircle(center: center, radius: radius);
    final drawBounds = circleBounds.intersect(bounds);
    if (drawBounds.width <= 0.0 || drawBounds.height <= 0.0) return;

    final paint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[color, color.withValues(alpha: 0.0)],
        stops: const <double>[0.0, 1.0],
      ).createShader(circleBounds)
      ..blendMode = BlendMode.plus;

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(drawBounds, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SliderThumbGlowPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radiusMultiplier != radiusMultiplier;
}

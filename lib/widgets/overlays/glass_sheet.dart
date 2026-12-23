// ignore_for_file: deprecated_member_use_from_same_package

import 'dart:ui';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../types/interaction_notification.dart';

import '../../types/glass_quality.dart';
import '../../types/glass_style.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_interaction_silence.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../theme/glass_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter/cupertino.dart';
import '../../src/widgets/overlays/glass_sheet_defaults.dart';
import '../../src/widgets/overlays/modal_theme_capture.dart';
import '../../constants/glass_defaults.dart';

export '../shared/glass_interaction_silence.dart';

/// A glass morphism bottom sheet following Apple's iOS 26 design patterns.
///
/// > **Deprecated:** use `GlassModalSheet` (`GlassModalSheet.show` with
/// > `GlassSheetMode.dismissible` or `GlassSheetMode.persistent`) instead.
/// > `GlassSheet` will be removed in 2.0.0.
///
/// [GlassSheet] provides a modal bottom sheet with liquid glass effect,
/// drag indicator, and iOS-style dismiss behavior.
///
/// ## Key Features
///
/// - Liquid glass backdrop with blur effect
/// - Draggable dismissal
/// - Rounded top corners
/// - iOS-style drag indicator (pill)
/// - Safe area handling
/// - Customizable height and snap points
/// - Interaction suppression for child widgets (Smart Silence)
///
/// ## Usage
///
/// ### Basic Usage
/// ```dart
/// GlassSheet.show(
///   context: context,
///   builder: (context) => const Column(
///     mainAxisSize: MainAxisSize.min,
///     children: [
///       Text('Bottom Sheet Title'),
///       Text('Content goes here'),
///     ],
///   ),
/// );
/// ```
///
/// ### Smart Interaction (New)
/// To prevent the sheet from scaling when tapping internal buttons:
/// ```dart
/// GlassSheet.show(
///   context: context,
///   suppressInteractionOnChildren: true,
///   builder: (context) => Column(
///     children: [
///       GlassInteractionSilence(
///         child: GlassButton(
///           onTap: () => print('Button tapped without sheet scale!'),
///           child: Text('Silent Button'),
///         ),
///       ),
///     ],
///   ),
/// );
/// ```
///
/// ### Advanced Interactivity & Styling
/// Customise the look and feel with glow effects, scaling, and specific glass settings:
/// ```dart
/// GlassSheet.show(
///   context: context,
///   borderRadius: 40,
///   margin: const EdgeInsets.all(12),
///   interactionScale: 1.05,
///   enableInteractionGlow: true, // Glint follows finger
///   enableSaturationGlow: true,  // Pulsation on touch
///   settings: const LiquidGlassSettings(
///     blur: 20,
///     saturation: 1.8,
///   ),
///   builder: (context) => const Column(
///     children: [
///       Text('High Fidelity Glass'),
///     ],
///   ),
/// );
/// ```
///
/// ### Solid Color Mode
/// Customize barrier and glass effect:
/// ```dart
/// GlassSheet.show(
///   context: context,
///   settings: const LiquidGlassSettings(blur: 20, thickness: 40),
///   barrierColor: Colors.black87,
///   builder: (context) => const Text('Custom Glass'),
/// );
/// ```

@Deprecated(
  'Use GlassModalSheet (GlassModalSheet.show / GlassSheetMode.dismissible '
  'or GlassSheetMode.persistent) instead. Will be removed in 2.0.0.',
)
class GlassSheet extends StatefulWidget {
  /// Creates a glass sheet widget.
  ///
  /// Typically not instantiated directly - use [GlassSheet.show] instead.
  const GlassSheet({
    super.key,
    required this.child,
    this.settings,
    this.quality,
    this.showDragIndicator = true,
    this.dragIndicatorColor,
    this.topBorderRadius = 38.0,
    this.bottomBorderRadius,
    this.padding,
    this.margin = const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    this.isScrollable = true,
    this.interactionScale = 1.01,
    this.stretch = 0.5,
    this.resistance = 0.08,
    this.stretchAxis = Axis.vertical,
    this.allowPositiveStretch = false,
    this.allowNegativeStretch = true,
    this.enableInteractionGlow = true,
    this.glowColor,
    this.glowRadius = 1.5,
    this.enableSaturationGlow = true,
    this.suppressInteractionOnChildren = false,
  });

  // ===========================================================================
  // Content Properties
  // ===========================================================================

  /// The widget below this widget in the tree.
  final Widget child;

  /// Padding around the content (below the drag indicator).
  final EdgeInsetsGeometry? padding;

  // ===========================================================================
  // Drag Indicator Properties
  // ===========================================================================

  /// Whether to show the drag indicator at the top of the sheet.
  final bool showDragIndicator;

  /// Color of the drag indicator.
  final Color? dragIndicatorColor;

  // ===========================================================================
  /// Rendering quality for the glass effect.
  ///
  /// Defaults to [GlassQuality.standard], which uses backdrop filter rendering.
  /// This is recommended for sheets as they may be animated.
  ///
  /// [GlassQuality.premium] (shader-based) is not recommended for animated
  /// sheets but can be used for static sheets.
  final GlassQuality? quality;

  /// Border radius of the top corners of the sheet.
  ///
  /// Defaults to 32.0 for a standard iOS sheet look.
  final double topBorderRadius;

  /// Border radius of the bottom corners of the sheet.
  ///
  /// If null, this is automatically determined based on whether the sheet
  /// has a bottom margin. If it floats (bottom margin > 0), this defaults
  /// to 32.0. If it docks to the screen edge (bottom margin == 0), this
  /// defaults to 0.0.
  final double? bottomBorderRadius;

  /// External margin around the sheet.
  ///
  /// This allows the sheet to "float" above the screen edges.
  /// Defaults to `EdgeInsets.symmetric(horizontal: 8, vertical: 8)`.
  final EdgeInsetsGeometry margin;

  /// The scale factor to apply when the user is interacting with the sheet.
  ///
  /// A value of 1.0 means no scaling. Defaults to 1.01 (subtle scale).
  final double interactionScale;

  /// Whether to show glow/glare on touch for tactile feedback.
  ///
  /// Defaults to true.
  final bool enableInteractionGlow;

  /// Whether to show the whole-window saturation/lighting pulse on touch.
  ///
  /// Defaults to true.
  final bool enableSaturationGlow;

  /// The factor to multiply the drag offset by to determine the stretch amount.
  ///
  /// Defaults to 0.5.
  final double stretch;

  /// The resistance factor to apply to the drag offset.
  ///
  /// Lower values (0.01-0.1) provide subtle liquid feel. Defaults to 0.08.
  final double resistance;

  /// The axis to constrain the stretch to.
  ///
  /// Defaults to [Axis.vertical].
  final Axis? stretchAxis;

  /// Whether to allow stretch in the positive direction of the axis (Down).
  ///
  /// Defaults to false.
  final bool allowPositiveStretch;

  /// Whether to allow stretch in the negative direction of the axis (Up).
  ///
  /// Defaults to true.
  final bool allowNegativeStretch;

  /// Whether the content should be scrollable.
  ///
  /// Defaults to true.
  final bool isScrollable;

  /// The color of the interaction glow.
  ///
  /// If null, uses white at 15% opacity.
  final Color? glowColor;

  /// The radius of the interaction glow (relative to shortest side).
  ///
  /// Defaults to 1.5.
  final double glowRadius;

  /// Settings for the liquid glass effect.
  final LiquidGlassSettings? settings;

  /// Whether to suppress sheet interactions when a child is being touched.
  ///
  /// When enabled, any child wrapped in [GlassInteractionSilence] will prevent
  /// the sheet from scaling or glowing when tapped.
  ///
  /// Defaults to false.
  final bool suppressInteractionOnChildren;

  // ===========================================================================
  // Static Show Method
  // ===========================================================================

  /// Shows a glass bottom sheet.
  ///
  /// Returns a [Future] that resolves to the value (if any) passed to
  /// [Navigator.pop] when the sheet is dismissed.
  ///
  /// Parameters:
  /// - [context]: Build context for showing the sheet
  /// - [builder]: Builder function that creates the sheet content
  /// - [settings]: Glass effect settings (null uses defaults)
  /// - [quality]: Rendering quality (defaults to standard)
  /// - [showDragIndicator]: Whether to show the drag indicator (default: true)
  /// - [dragIndicatorColor]: Color of the drag indicator
  /// - [padding]: Padding around the content
  /// - [topBorderRadius]: Corner radius of the sheet (default: 54)
  /// - [margin]: External margin for the "floating" look (default: 8x8)
  /// - [isScrollable]: Whether the content should be scrollable (default: true)
  /// - [interactionScale]: Visual scale feedback on touch (default: 1.01)
  /// - [stretch]: Liquid stretch intensity (default: 0.5)
  /// - [resistance]: Drag resistance factor (default: 0.08)
  /// - [stretchAxis]: Axis for the liquid effect (default: vertical)
  /// - [allowPositiveStretch]: Enable stretch in positive direction (default: false)
  /// - [allowNegativeStretch]: Enable stretch in negative direction (default: true)
  /// - [enableInteractionGlow]: Whether to show tactile glare on touch (default: true)
  /// - [glowColor]: Color of the interaction glow
  /// - [glowRadius]: Radius of the interaction glow
  /// - [enableSaturationGlow]: Whether to pulse saturation/lighting on touch (default: true)
  /// - [suppressInteractionOnChildren]: Enable "Smart Silence" for child interactions
  /// - [isDismissible]: Whether tapping outside dismisses the sheet (default: true)
  /// - [enableDrag]: Whether the sheet can be dragged down to dismiss (default: true)
  /// - [barrierColor]: Color of the modal barrier (defaults to black54)
  /// - [useRootNavigator]: Whether to show the sheet in the root navigator (default: false)
  /// - [useSafeArea]: Whether to keep the sheet above the bottom inset
  ///   (default: true); the top inset always bounds a tall sheet
  ///
  /// Example:
  /// ```dart
  /// final result = await GlassSheet.show<String>(
  ///   context: context,
  ///   builder: (context) => /* content */,
  /// );
  /// ```
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    LiquidGlassSettings? settings,
    GlassQuality? quality,
    bool showDragIndicator = true,
    Color? dragIndicatorColor,
    EdgeInsetsGeometry? padding,
    double topBorderRadius = 38.0,
    double? bottomBorderRadius,
    EdgeInsets margin = const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    bool isScrollable = true,
    double interactionScale = 1.01,
    double stretch = 0.5,
    double resistance = 0.08,
    Axis stretchAxis = Axis.vertical,
    bool allowPositiveStretch = false,
    bool allowNegativeStretch = true,
    bool enableInteractionGlow = true,
    Color? glowColor,
    double glowRadius = 1.5,
    bool suppressInteractionOnChildren = false,
    bool isDismissible = true,
    bool enableDrag = true,
    Color? barrierColor,
    bool useRootNavigator = false,
    bool useSafeArea = true,
    bool enableSaturationGlow = true,
  }) {
    final capturedThemes = CapturedModalThemes.forNavigator(
      context,
      useRootNavigator: useRootNavigator,
    );
    final capturedStyle = GlassThemeHelpers.resolveStyle(context);
    final effectiveBarrierColor = barrierColor ??
        (capturedStyle == GlassStyle.classic
            ? GlassDefaults.barrierColor
            : const Color(0x24000000));

    late final _GlassSheetRoute<T> route;
    route = _GlassSheetRoute<T>(
      barrierDismissible: isDismissible,
      barrierLabel: 'Dismiss',
      barrierColor: effectiveBarrierColor,
      transitionDuration: const Duration(milliseconds: 350),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(route.slideCurve(
            animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          )),
          child: child,
        );
      },
      pageBuilder: (context, animation, secondaryAnimation) {
        Widget dialog = SafeArea(
          bottom: useSafeArea,
          // The top inset bounds the sheet's height, so a long sheet stops
          // below the status bar and its content scrolls. Always on: it is a
          // limit, not padding, so it never adds space to a short sheet.
          top: true,
          left: false,
          right: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: _DismissibleSheetWrapper(
              enableDrag: enableDrag,
              child: GlassSheet(
                settings: settings,
                quality: quality,
                showDragIndicator: showDragIndicator,
                dragIndicatorColor: dragIndicatorColor,
                padding: padding,
                topBorderRadius: topBorderRadius,
                bottomBorderRadius: bottomBorderRadius,
                margin: margin,
                isScrollable: isScrollable,
                interactionScale: interactionScale,
                stretch: stretch,
                resistance: resistance,
                stretchAxis: stretchAxis,
                allowPositiveStretch: allowPositiveStretch,
                allowNegativeStretch: allowNegativeStretch,
                enableInteractionGlow: enableInteractionGlow,
                glowColor: glowColor,
                glowRadius: glowRadius,
                enableSaturationGlow: enableSaturationGlow,
                suppressInteractionOnChildren: suppressInteractionOnChildren,
                child: Builder(builder: builder),
              ),
            ),
          ),
        );
        return capturedThemes.wrap(dialog);
      },
    );

    return Navigator.of(context, rootNavigator: useRootNavigator)
        .push<T>(route);
  }

  @override
  State<GlassSheet> createState() => _GlassSheetState();
}

/// Dialog route for [GlassSheet.show] that caches and disposes its slide
/// [CurvedAnimation] with the route instead of allocating a new curve on every
/// transition build.
class _GlassSheetRoute<T> extends RawDialogRoute<T> {
  _GlassSheetRoute({
    required super.pageBuilder,
    super.barrierDismissible,
    super.barrierColor,
    super.barrierLabel,
    super.transitionDuration,
    super.transitionBuilder,
  });

  CurvedAnimation? _slideCurve;

  CurvedAnimation slideCurve(
    Animation<double> parent, {
    required Curve curve,
    Curve? reverseCurve,
  }) {
    if (_slideCurve == null || _slideCurve!.parent != parent) {
      _slideCurve?.dispose();
      _slideCurve = CurvedAnimation(
        parent: parent,
        curve: curve,
        reverseCurve: reverseCurve,
      );
    }
    return _slideCurve!;
  }

  @override
  void dispose() {
    _slideCurve?.dispose();
    _slideCurve = null;
    super.dispose();
  }
}

/// Wraps a sheet child with vertical drag-to-dismiss behaviour.
/// Translates the sheet downward as the user drags, and pops the route
/// when released past a threshold (25% of the child's height).
class _DismissibleSheetWrapper extends StatefulWidget {
  const _DismissibleSheetWrapper({
    required this.child,
    required this.enableDrag,
  });

  final Widget child;
  final bool enableDrag;

  @override
  State<_DismissibleSheetWrapper> createState() =>
      _DismissibleSheetWrapperState();
}

class _DismissibleSheetWrapperState extends State<_DismissibleSheetWrapper> {
  double _dragOffset = 0;
  bool _isDragging = false;
  bool _isDismissing = false;

  void _onDragStart(DragStartDetails details) {
    if (_isDismissing) return;
    _isDragging = true;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || _isDismissing) return;
    setState(() {
      // Only allow downward dragging (positive offset).
      _dragOffset =
          (_dragOffset + details.delta.dy).clamp(0.0, double.infinity);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_isDragging || _isDismissing) return;
    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0;
    // Dismiss if dragged past 25% of the sheet height or flung downward.
    final renderBox = context.findRenderObject() as RenderBox?;
    final threshold = (renderBox?.size.height ?? 300) * 0.25;
    if (_dragOffset > threshold || velocity > 500) {
      _isDismissing = true;
      Navigator.of(context).pop();
    } else {
      setState(() => _dragOffset = 0);
    }
  }

  void _onDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    if (_dragOffset != 0) {
      setState(() => _dragOffset = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget child = widget.child;
    if (widget.enableDrag) {
      child = GestureDetector(
        onVerticalDragStart: _onDragStart,
        onVerticalDragUpdate: _onDragUpdate,
        onVerticalDragEnd: _onDragEnd,
        onVerticalDragCancel: _onDragCancel,
        child: AnimatedContainer(
          duration:
              _isDragging ? Duration.zero : const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _dragOffset, 0),
          child: widget.child,
        ),
      );
    }
    return child;
  }
}

class _GlassSheetState extends State<GlassSheet> with TickerProviderStateMixin {
  late AnimationController _saturationController;
  late CurvedAnimation _saturationCurve;
  late Animation<double> _saturationAnimation;
  bool _isInteractingWithChild = false;

  @override
  void initState() {
    super.initState();
    _saturationController = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _saturationCurve = CurvedAnimation(
      parent: _saturationController,
      curve: Curves.easeOut,
    );
    _saturationAnimation = _saturationCurve.drive(Tween(begin: 0.0, end: 1.0));
  }

  @override
  void dispose() {
    _saturationCurve.dispose();
    _saturationController.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!mounted) return;
    if (_isInteractingWithChild) {
      // Reset flag and ignore this sheet interaction
      _isInteractingWithChild = false;
      return;
    }

    if (widget.enableInteractionGlow) {
      HapticFeedback.selectionClick();
    }

    if (widget.enableSaturationGlow) {
      _saturationController.forward();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (!mounted) return;
    _saturationController.reverse();
    _isInteractingWithChild = false;
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (!mounted) return;
    _saturationController.reverse();
    _isInteractingWithChild = false;
  }

  @override
  Widget build(BuildContext context) {
    // Inherit quality from parent layer if not explicitly set
    final effectiveQuality = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: widget.quality,
      fallback: GlassQuality.premium,
    );

    final effectiveSettings = GlassThemeHelpers.resolveSettings(
      context,
      explicit: widget.settings,
      fallback: kDefaultSheetSettings,
      isOverlayPlatter: true,
    );

    final effectiveTopRadius = widget.topBorderRadius;

    // Automatically determine bottom radius if none is provided.
    // If the sheet floats (bottom margin > 0), round the bottom corners.
    // If it is docked (bottom margin == 0), keep the bottom flat.
    final effectiveBottomRadius = widget.bottomBorderRadius ??
        (widget.margin.resolve(Directionality.of(context)).bottom > 0
            ? 32.0
            : 0.0);

    return AnimatedBuilder(
      animation: _saturationAnimation,
      builder: (context, child) {
        final t = _saturationAnimation.value;
        final style = GlassThemeHelpers.resolveStyle(context);
        final currentTopRadius =
            lerpDouble(effectiveTopRadius, effectiveTopRadius * 0.98, t)!;
        final currentBottomRadius =
            lerpDouble(effectiveBottomRadius, effectiveBottomRadius * 0.98, t)!;

        final shape = LiquidVerticalRoundedSuperellipse(
          topRadius: currentTopRadius,
          bottomRadius: currentBottomRadius,
        );

        final pulsedSettings = style == GlassStyle.classic
            ? effectiveSettings.copyWith(
                lightIntensity:
                    lerpDouble(effectiveSettings.lightIntensity, 0.8, t)!,
                saturation: lerpDouble(effectiveSettings.saturation, 2.2, t)!,
              )
            : effectiveSettings;

        // The core inner content of the sheet
        Widget innerContent = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHeader(
              showIndicator: widget.showDragIndicator,
              color: widget.dragIndicatorColor,
              onDismiss: () => Navigator.maybePop(context),
            ),
            if (widget.isScrollable)
              Flexible(
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollStartNotification &&
                        notification.dragDetails != null) {
                      GlassGlowLayer.maybeOf(context)?.removeTouch();
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: widget.padding,
                    child: RepaintBoundary(child: widget.child),
                  ),
                ),
              )
            else
              Padding(
                padding: widget.padding ?? EdgeInsets.zero,
                child: RepaintBoundary(child: widget.child),
              ),
            const SizedBox(height: 24),
          ],
        );

        Widget result = AdaptiveGlass(
          shape: shape,
          settings: pulsedSettings,
          quality: effectiveQuality,
          glowIntensity: 0.0,
          child: RepaintBoundary(child: innerContent),
        );

        if (widget.enableInteractionGlow &&
            (effectiveSettings.blur > 0.05 || effectiveSettings.frost > 0.05)) {
          final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
          result = GlassGlow(
            glowColor: widget.glowColor ??
                (isDark
                    ? CupertinoColors.white
                        .withValues(alpha: GlassDefaults.specularLightAlpha)
                    : CupertinoColors.black
                        .withValues(alpha: GlassDefaults.specularDarkAlpha)),
            glowRadius: widget.glowRadius,
            clipper: ShapeBorderClipper(shape: shape),
            child: result,
          );
        }

        Widget sheetContent = Listener(
          onPointerDown: _handlePointerDown,
          onPointerUp: _handlePointerUp,
          onPointerCancel: _handlePointerCancel,
          behavior: HitTestBehavior.translucent,
          child: LiquidStretch(
            interactionScale: widget.interactionScale,
            stretch: widget.stretch,
            resistance: widget.resistance,
            axis: widget.stretchAxis,
            allowPositive: widget.allowPositiveStretch,
            allowNegative: widget.allowNegativeStretch,
            suppressInteractionOnChildren: widget.suppressInteractionOnChildren,
            anchorStretch: false, // Sheets use jelly-follow, not anchored
            child: result,
          ),
        );

        if (widget.suppressInteractionOnChildren) {
          sheetContent = NotificationListener<InteractionNotification>(
            onNotification: (notification) {
              _isInteractingWithChild = true;
              return false; // Let it bubble
            },
            child: sheetContent,
          );
        }

        return Padding(
          padding: widget.margin,
          child: sheetContent,
        );
      },
    );
  }
}

/// A private component for the sheet header to optimize rebuilds.
class _SheetHeader extends StatelessWidget {
  final bool showIndicator;
  final Color? color;
  final VoidCallback? onDismiss;

  const _SheetHeader({
    required this.showIndicator,
    this.color,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    if (showIndicator) {
      final style = GlassThemeHelpers.resolveStyle(context);
      final topPadding = style == GlassStyle.classic ? 8.0 : 5.0;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: topPadding),
          Center(
              child: _GlassDragIndicator(color: color, onDismiss: onDismiss)),
          const SizedBox(height: 8),
        ],
      );
    }
    return const SizedBox(height: 16);
  }
}

/// Drag indicator / grab handle widget for glass sheets.
///
/// A small pill-shaped bar that indicates the sheet can be dragged,
/// precisely matching iOS 26/27's `UISheetPresentationController` grabber:
/// 36×5dp (4dp in classic mode), white at ~35% opacity in dark mode or black
/// at 20% in light mode.
class _GlassDragIndicator extends StatelessWidget {
  const _GlassDragIndicator({
    this.color,
    this.onDismiss,
  });

  final Color? color;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final style = GlassThemeHelpers.resolveStyle(context);
    final height = style == GlassStyle.classic ? 4.0 : 5.0;
    // iOS 26/27: white at 35% in dark mode, black at 20% in light mode
    final defaultColor =
        isDark ? const Color(0x59FFFFFF) : const Color(0x33000000);

    return Semantics(
      // VoiceOver on iOS announces the grabber as "Drag to resize, double-tap
      // and hold, then drag up or down." We approximate this.
      label: 'Drag handle',
      hint: 'Swipe down to dismiss',
      onTap: onDismiss ?? () => Navigator.maybePop(context),
      child: Container(
        width: 36,
        height: height,
        decoration: BoxDecoration(
          color: color ?? defaultColor,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }
}

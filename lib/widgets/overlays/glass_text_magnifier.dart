import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import '../../src/renderer/glass_backdrop_group.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_style.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_accessibility_scope.dart';

/// An iOS 26/27 Liquid Glass text selection loupe matching UIKit's
/// `UITextLoupeSession` (`_UITextMagnifiedGlassLoupeView`).
///
/// Replaces Flutter's legacy iOS 18 flat blue-bordered [CupertinoTextMagnifier]
/// with a `115 × 85 pt` continuous superellipse stadium droplet (`r = 42.5 pt`)
/// magnifying the text beneath the finger at `1.25×` through a crystal-clear
/// paraxial Liquid Glass lens (`blur: 0`, curved edge refraction, chromatic
/// rim dispersion, specular rim highlight, and soft elevation shadow — zero
/// flat blue outline).
///
/// ## Drop-in usage
///
/// [GlassTextField], [GlassTextArea], [GlassPasswordField], [GlassSearchBar],
/// and [GlassTabBar.searchable] use [GlassTextMagnifier.adaptiveConfiguration]
/// by default. You can also attach it to any [CupertinoTextField],
/// [EditableText], or [SelectableRegion]:
///
/// ```dart
/// CupertinoTextField(
///   magnifierConfiguration: GlassTextMagnifier.adaptiveConfiguration,
///   contextMenuBuilder: GlassEditMenu.adaptiveBuilder,
/// )
/// ```
///
/// Pass [TextMagnifierConfiguration.disabled] to turn off magnification.
class GlassTextMagnifier extends StatefulWidget {
  /// Creates a Liquid Glass text selection magnifier positioned from
  /// [magnifierInfo] and driven by [controller].
  const GlassTextMagnifier({
    super.key,
    required this.controller,
    required this.magnifierInfo,
    this.size = kDefaultSize,
    this.magnificationScale = kDefaultMagnificationScale,
    this.aboveCaretOffset = kDefaultAboveCaretOffset,
    this.dragResistance = kDefaultDragResistance,
    this.hideBelowThreshold = kDefaultHideBelowThreshold,
    this.horizontalScreenEdgePadding = kDefaultHorizontalEdgePadding,
    this.animationCurve = Curves.easeOutCubic,
    this.settings,
    this.quality,
  })  : assert(magnificationScale > 0, 'magnificationScale must be positive'),
        assert(dragResistance > 0, 'dragResistance must be positive');

  /// Default loupe dimensions (`115 × 85 pt`), calibrated against live iOS 27
  /// `_UITextMagnifiedGlassLoupeView`.
  static const Size kDefaultSize = Size(115.0, 85.0);

  /// Default stadium corner radius (`42.5 pt`, half of [kDefaultSize] height).
  static const double kDefaultCornerRadius = 42.5;

  /// Default optical magnification factor (`1.25×`), calibrated against live
  /// iOS 27 `_UIPortalView` (`502.5 / 402.0`).
  static const double kDefaultMagnificationScale = 1.25;

  /// Default vertical distance from the caret line center to the loupe center
  /// (`75 pt`), calibrated against live iOS 27 `UITextLoupeSession`.
  static const double kDefaultAboveCaretOffset = 75.0;

  /// Default drag resistance when the finger moves below the caret line.
  static const double kDefaultDragResistance = 10.0;

  /// Default downward drag distance past the caret line before auto-hiding.
  static const double kDefaultHideBelowThreshold = 48.0;

  /// Default minimum horizontal margin from screen edges (`10 pt`).
  static const double kDefaultHorizontalEdgePadding = 10.0;

  static const Duration _kInOutDuration = Duration(milliseconds: 165);
  static const Duration _kDragLagDuration = Duration(milliseconds: 35);

  static Widget? _adaptiveMagnifierBuilder(
    BuildContext context,
    MagnifierController controller,
    ValueNotifier<MagnifierInfo> magnifierInfo,
  ) {
    if (kIsWeb) return null;
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.android:
        return GlassTextMagnifier(
          controller: controller,
          magnifierInfo: magnifierInfo,
        );
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return null;
    }
  }

  /// Adaptive [TextMagnifierConfiguration] recommended as the default for
  /// glass text inputs.
  ///
  /// Renders [GlassTextMagnifier] on touch mobile platforms (`iOS` and
  /// `Android`, non-web) and returns `null` on desktop/web platforms, matching
  /// Flutter's standard [CupertinoTextField] platform gating.
  static const TextMagnifierConfiguration adaptiveConfiguration =
      TextMagnifierConfiguration(
    shouldDisplayHandlesInMagnifier: false,
    magnifierBuilder: _adaptiveMagnifierBuilder,
  );

  /// Creates a [TextMagnifierConfiguration] using [GlassTextMagnifier].
  ///
  /// When [mobileOnly] is `true` (the default), returns `null` on desktop and
  /// web platforms. Set [mobileOnly] to `false` to enable the magnifier on all
  /// platforms.
  static TextMagnifierConfiguration configuration({
    Size size = kDefaultSize,
    double magnificationScale = kDefaultMagnificationScale,
    double aboveCaretOffset = kDefaultAboveCaretOffset,
    LiquidGlassSettings? settings,
    GlassQuality? quality,
    bool mobileOnly = true,
  }) {
    return TextMagnifierConfiguration(
      shouldDisplayHandlesInMagnifier: false,
      magnifierBuilder: (
        BuildContext context,
        MagnifierController controller,
        ValueNotifier<MagnifierInfo> magnifierInfo,
      ) {
        if (mobileOnly) {
          if (kIsWeb) return null;
          switch (defaultTargetPlatform) {
            case TargetPlatform.iOS:
            case TargetPlatform.android:
              break;
            case TargetPlatform.fuchsia:
            case TargetPlatform.linux:
            case TargetPlatform.macOS:
            case TargetPlatform.windows:
              return null;
          }
        }
        return GlassTextMagnifier(
          controller: controller,
          magnifierInfo: magnifierInfo,
          size: size,
          magnificationScale: magnificationScale,
          aboveCaretOffset: aboveCaretOffset,
          settings: settings,
          quality: quality,
        );
      },
    );
  }

  /// Controller coordinating show/hide animations and overlay lifecycle.
  final MagnifierController controller;

  /// Live caret and gesture coordinates provided by [EditableText] or
  /// [SelectableRegion].
  final ValueNotifier<MagnifierInfo> magnifierInfo;

  /// Dimensions of the stadium glass loupe. Defaults to [kDefaultSize]
  /// (`115 × 85 pt`).
  final Size size;

  /// Magnification factor applied to the underlying text. Defaults to
  /// [kDefaultMagnificationScale] (`1.25×`).
  final double magnificationScale;

  /// Vertical separation from the caret center to the loupe center. Defaults
  /// to [kDefaultAboveCaretOffset] (`75 pt`).
  final double aboveCaretOffset;

  /// Resistance factor slowing downward drift when dragging below the line.
  final double dragResistance;

  /// Downward drag distance below the caret center that hides the loupe.
  final double hideBelowThreshold;

  /// Minimum horizontal padding from the viewport's left and right edges.
  final double horizontalScreenEdgePadding;

  /// Animation curve for show/hide and position tracking.
  final Curve animationCurve;

  /// Optional glass lens optical settings override.
  ///
  /// When null, uses a crystal-clear iOS 27 paraxial droplet preset (`blur: 0`,
  /// `frost: 0`, curved rim refraction, subtle chromatic rim dispersion, and
  /// top-lit rim specular).
  final LiquidGlassSettings? settings;

  /// Optional rendering quality tier override (`premium` / `standard` /
  /// `minimal`).
  final GlassQuality? quality;

  @override
  State<GlassTextMagnifier> createState() => _GlassTextMagnifierState();
}

class _GlassTextMagnifierState extends State<GlassTextMagnifier>
    with SingleTickerProviderStateMixin {
  Offset _adjustedPosition = Offset.zero;
  double _horizontalFocalAdjustment = 0.0;
  double _verticalFocalAdjustment = 0.0;
  late final AnimationController _ioController;
  late final CurvedAnimation _ioCurved;

  @override
  void initState() {
    super.initState();
    _ioController = AnimationController(
      value: 0.0,
      vsync: this,
      duration: GlassTextMagnifier._kInOutDuration,
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _ioCurved = CurvedAnimation(
      parent: _ioController,
      curve: widget.animationCurve,
      reverseCurve: Curves.easeInCubic,
    );
    widget.controller.animationController = _ioController;
    widget.magnifierInfo.addListener(_updatePositionAndFocalPoint);
  }

  @override
  void didUpdateWidget(covariant GlassTextMagnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (identical(oldWidget.controller.animationController, _ioController)) {
        oldWidget.controller.animationController = null;
      }
      widget.controller.animationController = _ioController;
    }
    if (oldWidget.magnifierInfo != widget.magnifierInfo) {
      oldWidget.magnifierInfo.removeListener(_updatePositionAndFocalPoint);
      widget.magnifierInfo.addListener(_updatePositionAndFocalPoint);
      _updatePositionAndFocalPoint();
    } else if (oldWidget.size != widget.size ||
        oldWidget.aboveCaretOffset != widget.aboveCaretOffset ||
        oldWidget.horizontalScreenEdgePadding !=
            widget.horizontalScreenEdgePadding) {
      _updatePositionAndFocalPoint();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updatePositionAndFocalPoint();
  }

  @override
  void dispose() {
    if (identical(widget.controller.animationController, _ioController)) {
      widget.controller.animationController = null;
    }
    widget.magnifierInfo.removeListener(_updatePositionAndFocalPoint);
    _ioCurved.dispose();
    _ioController.dispose();
    super.dispose();
  }

  void _updatePositionAndFocalPoint() {
    if (!mounted) return;
    final info = widget.magnifierInfo.value;
    final lineCenterY = info.caretRect.center.dy;

    if (lineCenterY - info.globalGesturePosition.dy <
        -widget.hideBelowThreshold) {
      if (widget.controller.shown) {
        widget.controller.hide(removeFromOverlay: false);
      }
      return;
    }

    if (!widget.controller.shown) {
      final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
      if (reduceMotion) {
        _ioController.value = 1.0;
      } else {
        _ioController.forward();
      }
    }

    final verticalLinePos = math.max(
      lineCenterY,
      lineCenterY -
          (lineCenterY - info.globalGesturePosition.dy) / widget.dragResistance,
    );

    final size = widget.size;
    final rawTopLeft = Offset(
      info.globalGesturePosition.dx - size.width / 2.0,
      verticalLinePos - widget.aboveCaretOffset - size.height / 2.0,
    );

    final screenSize = MediaQuery.sizeOf(context);
    final screenPadding = MediaQuery.paddingOf(context);
    final minLeft = screenPadding.left + widget.horizontalScreenEdgePadding;
    final maxRight = screenSize.width -
        screenPadding.right -
        widget.horizontalScreenEdgePadding;

    final adjustedTopLeft = MagnifierController.shiftWithinBounds(
      bounds: Rect.fromLTRB(
        minLeft,
        -(size.height + widget.aboveCaretOffset),
        math.max(minLeft + size.width, maxRight),
        screenSize.height + size.height + widget.aboveCaretOffset,
      ),
      rect: rawTopLeft & size,
    ).topLeft;

    setState(() {
      _adjustedPosition = adjustedTopLeft;
      _horizontalFocalAdjustment = rawTopLeft.dx - adjustedTopLeft.dx;
      _verticalFocalAdjustment = lineCenterY - verticalLinePos;
    });
  }

  LiquidGlassSettings _resolveLensSettings(
    BuildContext context,
    GlassQuality quality,
  ) {
    final theme = GlassTheme.maybeOf(context)?.data;
    final style = theme?.style ?? GlassStyle.ios27;
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final isPremium = quality == GlassQuality.premium;

    final base = switch (style) {
      GlassStyle.ios27 => LiquidGlassSettings.ios27Indicator
          .copyWith(
            blur: 0.0,
            frost: 0.0,
            thickness: 16.0,
            refractiveIndex: 1.07,
            chromaticAberration: 0.0,
            rimLight: 1.0,
            rimShade: 1.0,
            rimShadeEnds: 0.56,
          )
          .copyWithLensWarp(
            isPremium
                ? (
                    displacement: -4.5,
                    bevel: 10.0,
                    ovalization: 0.35,
                    aberration: 1.4,
                    aberrationBand: 8.0,
                  )
                : null,
          ),
      GlassStyle.ios26 => LiquidGlassSettings.ios26Indicator
          .copyWith(
            blur: 0.0,
            frost: 0.0,
            thickness: 16.0,
            refractiveIndex: 1.07,
            chromaticAberration: 0.0,
            rimLight: 1.0,
            rimShade: 1.0,
            rimShadeEnds: 0.56,
          )
          .copyWithLensWarp(
            isPremium
                ? (
                    displacement: -4.5,
                    bevel: 10.0,
                    ovalization: 0.35,
                    aberration: 1.2,
                    aberrationBand: 7.5,
                  )
                : null,
          ),
      GlassStyle.classic => LiquidGlassSettings(
          glassColor: isDark
              ? const Color.from(alpha: 0.06, red: 1, green: 1, blue: 1)
              : const Color.from(alpha: 0.08, red: 1, green: 1, blue: 1),
          blur: 0.0,
          thickness: 16.0,
          refractiveIndex: 1.08,
          chromaticAberration: isPremium ? 0.20 : 0.0,
          lightIntensity: isPremium ? 1.4 : 0.0,
          ambientStrength: 0.15,
        ),
    };

    return (widget.settings ?? base).copyWith(
      blur: 0.0,
      frost: 0.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _ioCurved.value.clamp(0.0, 1.0);
    if (t <= 0.001) return const SizedBox.shrink();

    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final size = widget.size;
    final cornerRadius = math.min(size.width, size.height) / 2.0;

    final effectiveQuality = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: widget.quality,
      fallback: GlassThemeHelpers.nativeStyleQuality(context),
    );
    final lensSettings = _resolveLensSettings(context, effectiveQuality);

    final popScale = reduceMotion ? 1.0 : lerpDouble(0.58, 1.0, t)!;
    final verticalSlide = reduceMotion
        ? 0.0
        : lerpDouble(widget.aboveCaretOffset * 0.45, 0.0, t)!;

    final focalPointOffset = Offset(
      _horizontalFocalAdjustment,
      widget.aboveCaretOffset + _verticalFocalAdjustment - verticalSlide,
    );

    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
    );

    // Soft floating elevation shadow calibrated against live iOS 27
    // `_UITextMagnifiedGlassLoupeView` (`shOp=0.06 shR=6.7 shOff=(0, 3.7)`).
    final shadows = <BoxShadow>[
      BoxShadow(
        color: isDark ? const Color(0x47000000) : const Color(0x1F000000),
        blurRadius: 13.4,
        offset: const Offset(0.0, 3.7),
      ),
    ];

    final loupe = Transform.translate(
      offset: Offset(0.0, verticalSlide),
      child: Transform.scale(
        scale: popScale,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Layer 1: RawMagnifier magnifies the live scene beneath the
              // finger at 1.25× and casts the outer shadow via NegativeClip.
              RawMagnifier(
                size: size,
                magnificationScale: widget.magnificationScale,
                focalPointOffset: focalPointOffset,
                clipBehavior: Clip.hardEdge,
                decoration: MagnifierDecoration(
                  opacity: t,
                  shape: shape,
                  shadows: shadows,
                ),
              ),
              // Layer 2: Crystal-clear Liquid Glass droplet lens sits as a
              // younger sibling so Impeller captures the ALREADY-MAGNIFIED
              // 1.25× pixels and applies curved rim refraction, chromatic
              // dispersion, and iOS 27 specular rim with zero flat blue border.
              Positioned.fill(
                child: IgnorePointer(
                  child: GlassBackdropGroup(
                    enabled: false,
                    child: GlassMaterializeScope(
                      glassProgress: t,
                      contentOpacity: t,
                      contentSigma: 0.0,
                      child: AdaptiveGlass(
                        shape: LiquidRoundedSuperellipse(
                          borderRadius: cornerRadius,
                        ),
                        settings: lensSettings,
                        quality: effectiveQuality,
                        useOwnLayer: true,
                        child: effectiveQuality == GlassQuality.premium
                            ? const SizedBox.expand()
                            : DecoratedBox(
                                decoration: ShapeDecoration(
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(cornerRadius),
                                    ),
                                    side: BorderSide(
                                      color: isDark
                                          ? const Color(0x40FFFFFF)
                                          : const Color(0x28000000),
                                      width: 0.75,
                                    ),
                                  ),
                                ),
                                child: const SizedBox.expand(),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return AnimatedPositioned(
      duration:
          reduceMotion ? Duration.zero : GlassTextMagnifier._kDragLagDuration,
      curve: widget.animationCurve,
      left: _adjustedPosition.dx,
      top: _adjustedPosition.dy,
      child: loupe,
    );
  }
}

import 'package:flutter/cupertino.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/types/glass_button_size_metrics.dart';

import '../../types/glass_button_size.dart';
import '../../types/glass_button_style.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../shared/glass_solid_surface.dart';
import 'glass_button.dart';

/// A glass morphism icon button following Apple's iOS 26 design patterns.
///
/// [GlassIconButton] provides an icon-only button with liquid glass effect,
/// optimized for toolbars, app bars, and navigation elements.
///
/// ## Key Features
///
/// - Icon-only button (no text/labels)
/// - Liquid glass effect with interactive glow
/// - Native iOS 26 / 27 spring press inflation and drag stretch
/// - Two rendering modes (grouped/standalone)
/// - Circular or rounded square shapes
/// - Disabled state support
///
/// ## Usage
///
/// ### Basic Icon Button
/// ```dart
/// GlassIconButton(
///   icon: Icon(Icons.favorite),
///   onPressed: () => print('Tapped'),
/// )
/// ```
///
/// ### Custom Size and Shape
/// ```dart
/// GlassIconButton(
///   icon: Icon(Icons.settings),
///   onPressed: () {},
///   size: 48,
///   shape: GlassIconButtonShape.roundedSquare,
///   borderRadius: 12,
/// )
/// ```
///
/// ### With Custom Glow
/// ```dart
/// GlassIconButton(
///   icon: Icon(Icons.star),
///   onPressed: () {},
///   glowColor: Colors.yellow,
///   glowRadius: 1.5,
/// )
/// ```
///
/// ### Standalone Mode
/// ```dart
/// GlassIconButton(
///   icon: Icon(Icons.add),
///   onPressed: () {},
///   useOwnLayer: true,
///   settings: LiquidGlassSettings(
///     thickness: 40,
///     blur: 15,
///   ),
/// )
/// ```
///
/// ### In a Toolbar (Grouped Mode)
/// ```dart
/// AdaptiveLiquidGlassLayer(
///   settings: LiquidGlassSettings(...),
///   child: Row(
///     children: [
///       GlassIconButton(icon: Icon(Icons.menu), onPressed: () {}),
///       Spacer(),
///       GlassIconButton(icon: Icon(Icons.search), onPressed: () {}),
///       GlassIconButton(icon: Icon(Icons.more_vert), onPressed: () {}),
///     ],
///   ),
/// )
/// ```
///
/// ### Disabled State
/// ```dart
/// GlassIconButton(
///   icon: Icon(Icons.delete),
///   onPressed: null,  // null = disabled
/// )
/// ```
class GlassIconButton extends StatelessWidget {
  /// Creates a glass icon button.
  const GlassIconButton({
    required this.icon,
    required this.onPressed,
    super.key,
    double? size,
    this.buttonSize,
    this.iconSize,
    this.iconColor,
    this.shape = GlassIconButtonShape.circle,
    double? borderRadius,
    this.glowColor,
    this.glowRadius,
    this.interactionScale,
    this.useOwnLayer = false,
    this.settings,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.tintColor,
    this.style = GlassButtonStyle.filled,
    this.persistPressOnDrag = true,
    this.anchorStretch = true,
    this.anchorStretchSettings,
    this.platformViewBackdrop = false,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  })  : size = size ??
            (buttonSize == null
                ? 44
                : buttonSize == GlassButtonSize.large
                    ? GlassButtonSizeMetrics.largeMinHeight
                    : buttonSize == GlassButtonSize.medium
                        ? GlassButtonSizeMetrics.mediumMinHeight
                        : GlassButtonSizeMetrics.compactMinHeight),
        borderRadius = borderRadius ??
            (buttonSize == null
                ? 12
                : buttonSize == GlassButtonSize.large
                    ? GlassButtonSizeMetrics.largeBorderRadius
                    : buttonSize == GlassButtonSize.medium
                        ? GlassButtonSizeMetrics.mediumBorderRadius
                        : GlassButtonSizeMetrics.compactBorderRadius);

  // Default icon colors are resolved at build time from CupertinoColors.label
  // (or luminance-contrasted white/black for prominent/opaque fills) so they
  // adapt cleanly across light and dark appearances.

  // ===========================================================================
  // Content Properties
  // ===========================================================================

  /// The icon widget to display.
  ///
  /// Pass any widget — standard [Icon] widgets will inherit color and size
  /// from [IconTheme]. Custom widgets (SVG, PNG, etc.) handle their own styling.
  final Widget icon;

  /// Size of the icon within the button.
  ///
  /// If null, defaults to `size * 0.5` (half of button size).
  final double? iconSize;

  /// Explicit color override for the icon.
  ///
  /// Supports [CupertinoDynamicColor]. When null, defaults to a
  /// luminance-contrasted [CupertinoColors.black] or [CupertinoColors.white]
  /// for [GlassButtonStyle.prominent] and high-alpha solid [color] fills, or
  /// [CupertinoColors.label] otherwise. When disabled, the underlying
  /// [GlassButton] dims the icon once via 0.5 opacity so default icons match
  /// [GlassButton] legibility instead of double-dimming.
  final Color? iconColor;

  // ===========================================================================
  // Interaction Properties
  // ===========================================================================

  /// Callback when the button is pressed.
  ///
  /// If null, the button is disabled and interaction effects are disabled.
  final VoidCallback? onPressed;

  /// Scale factor applied when pressed.
  ///
  /// - `null` (default): matches [GlassButton] and native iOS 26 / 27
  ///   Liquid Glass buttons — resolves through
  ///   `GlassInteractionSettings.interactionScale` if configured on the theme,
  ///   otherwise grows the button's longest side by ~17 pt
  ///   ([LiquidStretch.nativePressGrowth], so a 44 pt circle inflates
  ///   ~1.38× and a 56 pt circle ~1.30×) on a snappy spring.
  /// - `1.0`: no press scaling.
  /// - `> 1.0`: fixed inflation factor (e.g. `1.15`).
  /// - `< 1.0`: fixed shrink / squash factor (e.g. `0.95` to restore the
  ///   legacy pre-iOS 26 squash feel).
  final double? interactionScale;

  // ===========================================================================
  // Size and Shape Properties
  // ===========================================================================

  /// Size of the button (width and height).
  ///
  /// Defaults to [GlassButtonSize.minHeight] when [buttonSize] is supplied, or
  /// `44` (iOS standard touch target) otherwise. Explicit values take
  /// precedence over [buttonSize].
  final double size;

  /// Optional native iOS size preset (`UIButton.Configuration.Size`).
  ///
  /// Sets default [size] (`28`, `28`, `34`, or `50 pt`), [iconSize] (`18`,
  /// `18`, `21`, or `22 pt`), and rounded-square [borderRadius] (`8`, `8`,
  /// `10`, or `14 pt`). Explicit [size], [iconSize], and [borderRadius]
  /// parameters always take precedence. Presets match UIKit's painted bounds
  /// without inflating hit-test geometry; add outer padding when a `44 × 44 pt`
  /// minimum touch target is required.
  final GlassButtonSize? buttonSize;

  /// Shape of the button.
  ///
  /// Defaults to [GlassIconButtonShape.circle].
  final GlassIconButtonShape shape;

  /// Border radius for rounded square shape.
  ///
  /// Only used when [shape] is [GlassIconButtonShape.roundedSquare].
  /// Defaults to 12.
  final double borderRadius;

  // ===========================================================================
  // Glow Effect Properties
  // ===========================================================================

  /// Color of the glow effect.
  ///
  /// If null, uses white with low opacity.
  final Color? glowColor;

  /// Radius of the press glow effect as a multiple of [size].
  ///
  /// Forwarded directly to [GlassButton.glowRadius]:
  /// - `null` (default) — uses [GlassButton]'s native iOS 26/27 calibrated
  ///   specular glow (`1.6×` [size] with creamy blur falloff).
  /// - `0.0` — disables the local touch glow completely.
  /// - `> 0.0` — explicit multiplier of [size] (e.g. `1.5`, `4.0`).
  final double? glowRadius;

  // ===========================================================================
  // Glass Effect Properties
  // ===========================================================================

  /// Whether to create its own [LiquidGlassLayer].
  ///
  /// If false (default), the button must be inside a [LiquidGlassLayer].
  /// If true, creates an independent glass layer with [settings].
  ///
  /// Defaults to false (grouped mode).
  final bool useOwnLayer;

  /// Glass effect settings for standalone mode.
  ///
  /// Only used when [useOwnLayer] is true.
  /// If null, uses [LiquidGlassSettings] defaults.
  final LiquidGlassSettings? settings;

  /// Rendering quality for the glass effect.
  ///
  /// If null, resolved via `GlassThemeHelpers.resolveQuality` — inherits from
  /// the nearest ancestor layer, then the theme, then the [GlassButton]
  /// widget-class default ([GlassQuality.standard]).
  final GlassQuality? quality;

  /// How the button's surface is painted.
  ///
  /// If null (the default), inherits from the nearest ancestor
  /// [InheritedGlassSurfaceStyle] (such as a `solid` `GlassContainer.card` or
  /// `GlassGroupedSection`), falling back to [GlassSurfaceStyle.glass].
  /// See [GlassButton.surfaceStyle] for details.
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit resting fill color override in [GlassSurfaceStyle.solid] mode.
  ///
  /// Supports [CupertinoDynamicColor]. Ignored in [GlassSurfaceStyle.glass]
  /// mode (use [tintColor] to tint glass). See [GlassButton.color].
  final Color? color;

  /// Accent tint color for [GlassSurfaceStyle.glass] buttons (and fallback
  /// accent for [GlassSurfaceStyle.solid] + [GlassButtonStyle.prominent] when
  /// [color] is null).
  ///
  /// Supports [CupertinoDynamicColor]. See [GlassButton.tintColor].
  final Color? tintColor;

  /// The visual style of the icon button (`filled`, `prominent`, or
  /// `transparent`).
  ///
  /// Defaults to [GlassButtonStyle.filled]. See [GlassButton.style].
  final GlassButtonStyle style;

  /// Whether the pressed glass distortion persists while the finger is held
  /// down, even if dragged far away from the button.
  ///
  /// Forwarded to the underlying [GlassButton.persistPressOnDrag].
  /// See [GlassButton.persistPressOnDrag] for full documentation.
  ///
  /// Defaults to true.
  final bool persistPressOnDrag;

  /// Whether to anchor the button in place while stretching toward the finger.
  ///
  /// Defaults to `true`. See [GlassButton.anchorStretch].
  final bool anchorStretch;

  /// Fine-tuning for the anchor stretch effect.
  ///
  /// Defaults to `null`. See [GlassButton.anchorStretchSettings].
  final AnchorStretchSettings? anchorStretchSettings;

  /// When true (typically for iOS PlatformViews), forces the BackdropFilter
  /// fallback render path instead of the Impeller-native shader. Forwarded to
  /// the underlying [GlassButton] (and on to its [AdaptiveGlass]).
  final bool platformViewBackdrop;

  /// Externally provided focus node.
  final FocusNode? focusNode;

  /// Whether to request focus immediately.
  final bool autofocus;

  /// The semantic label for screen readers.
  ///
  /// Critical for icon buttons which otherwise have no textual content.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveIconSize = iconSize ?? buttonSize?.iconSize ?? (size * 0.5);
    final isEnabled = onPressed != null;

    final effectiveSurfaceStyle = surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final isSolid = effectiveSurfaceStyle == GlassSurfaceStyle.solid;

    final resolvedExplicitIconColor =
        CupertinoDynamicColor.maybeResolve(iconColor, context);
    final resolvedColor = CupertinoDynamicColor.maybeResolve(color, context);
    final resolvedTint = CupertinoDynamicColor.maybeResolve(tintColor, context);

    // Build icon content wrapped in IconTheme so standard Icon widgets
    // inherit the correct size and color automatically.
    final Color effectiveIconColor;
    if (resolvedExplicitIconColor != null) {
      effectiveIconColor = resolvedExplicitIconColor;
    } else if (isSolid && style == GlassButtonStyle.prominent) {
      final bg = resolvedColor ??
          resolvedTint ??
          CupertinoDynamicColor.resolve(
            CupertinoTheme.of(context).primaryColor,
            context,
          );
      effectiveIconColor = bg.computeLuminance() > 0.55
          ? CupertinoColors.black
          : CupertinoColors.white;
    } else if (isSolid && resolvedColor != null && resolvedColor.a > 0.5) {
      effectiveIconColor = resolvedColor.computeLuminance() > 0.55
          ? CupertinoColors.black
          : CupertinoColors.white;
    } else if (!isSolid && style == GlassButtonStyle.prominent && isEnabled) {
      final bg = resolvedTint ??
          CupertinoDynamicColor.resolve(
            CupertinoTheme.of(context).primaryColor,
            context,
          );
      effectiveIconColor = bg.computeLuminance() > 0.55
          ? CupertinoColors.black
          : CupertinoColors.white;
    } else {
      // Keep full-alpha primary label when disabled; GlassButton applies a
      // single 0.5 GlassControlledOpacity pass so icons are not double-dimmed.
      effectiveIconColor = CupertinoColors.label.resolveFrom(context);
    }

    final iconWidget = IconTheme(
      data: IconThemeData(
        color: effectiveIconColor,
        size: effectiveIconSize,
      ),
      child: icon,
    );

    final glassShape = _buildShape();

    return GlassButton.custom(
      onTap: onPressed ?? () {},
      enabled: isEnabled,
      width: size,
      height: size,
      shape: glassShape,
      settings: settings,
      useOwnLayer: useOwnLayer,
      quality: quality,
      surfaceStyle: surfaceStyle,
      color: color,
      tintColor: tintColor,
      style: style,
      interactionScale: interactionScale,
      glowColor: glowColor, // Let GlassButton use theme if null
      glowRadius: glowRadius,
      persistPressOnDrag: persistPressOnDrag,
      anchorStretch: anchorStretch,
      anchorStretchSettings: anchorStretchSettings,
      platformViewBackdrop: platformViewBackdrop,
      focusNode: focusNode,
      autofocus: autofocus,
      label: semanticLabel ?? '',
      child: iconWidget,
    );
  }

  static const _defaultOval = LiquidOval();

  LiquidShape _buildShape() {
    switch (shape) {
      case GlassIconButtonShape.circle:
        return _defaultOval;
      case GlassIconButtonShape.roundedSquare:
        return LiquidRoundedSuperellipse(
          borderRadius: borderRadius,
        );
    }
  }
}

/// Shape options for [GlassIconButton].
enum GlassIconButtonShape {
  /// Circular button (iOS standard for icon buttons).
  circle,

  /// Rounded square button.
  roundedSquare,
}

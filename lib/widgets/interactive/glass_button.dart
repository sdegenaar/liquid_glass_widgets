import 'dart:async' show Timer;
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import '../../constants/glass_defaults.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/types/glass_button_size_metrics.dart';

import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_data.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_button_size.dart';
import '../../types/glass_button_style.dart';
import '../../types/glass_surface_style.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_focus_region.dart';
import '../shared/glass_solid_surface.dart';
import '../shared/inherited_liquid_glass.dart';
import '../../theme/glass_theme_helpers.dart';
import '../surfaces/glass_app_bar.dart';

/// Glass morphism button with scale animation and glow effects.
///
/// This button provides a complete liquid glass experience with:
/// - Liquid glass visual effect with customizable settings
/// - Spring inflation when pressed, with a subtle squash & stretch on drag
/// - Touch-responsive glow effect on interaction
/// - Full control over all animation and visual properties
/// - Accessibility support with semantic labels
/// - Flexible content support (icon or custom child)
///
/// ## Platform Rendering
///
/// The pressed highlight is the same on Impeller and Skia/Web: an even base
/// light ([ambientBaseLight]) with a [GlassGlow] sheen on top.
///
/// ## Usage Modes
///
/// ### Grouped Mode (default)
/// Uses [LiquidGlass.grouped] and inherits settings from parent
/// [LiquidGlassLayer]:
/// ```dart
/// AdaptiveLiquidGlassLayer(
///   settings: LiquidGlassSettings(...),
///   child: Column(
///     children: [
///       GlassButton(
///         icon: Icon(CupertinoIcons.heart),
///         onTap: () => print('Favorite'),
///       ),
///     ],
///   ),
/// )
/// ```
///
/// ### Standalone Mode
/// Creates its own layer with [LiquidGlass.withOwnLayer]:
/// ```dart
/// GlassButton(
///   icon: Icon(CupertinoIcons.play),
///   onTap: () => print('Play'),
///   useOwnLayer: true,
///   settings: LiquidGlassSettings(
///     thickness: 0.3,
///     blurRadius: 20,
///   ),
/// )
/// ```
///
/// ## Customization Examples
///
/// ### Custom stretch behavior:
/// ```dart
/// GlassButton(
///   icon: Icon(CupertinoIcons.star),
///   onTap: () {},
///   interactionScale: 1.15, // A fixed 15% instead of the native sizing
///   stretch: 0.8,           // More dramatic stretch
///   resistance: 0.15,       // Higher drag resistance
/// )
/// ```
///
/// ### Custom glow effect:
/// ```dart
/// GlassButton(
///   icon: Icon(CupertinoIcons.bolt),
///   onTap: () {},
///   glowColor: Colors.blue.withOpacity(0.4),
///   glowRadius: 1.5,  // Larger glow
/// )
/// ```
///
/// ### Custom content:
/// ```dart
/// GlassButton.custom(
///   onTap: () {},
///   width: 120,
///   height: 48,
///   child: Text('Click Me', style: TextStyle(color: Colors.white)),
/// )
/// ```
///
/// ## Navigation bar / toolbar usage
///
/// When multiple buttons share a [LiquidGlassBlendGroup] (e.g. inside an
/// [AdaptiveLiquidGlassLayer]), the drag-follow animation physically moves each
/// button's glass shape in the shader's coordinate space. Because the blend
/// group treats all shapes as a connected liquid surface, dragging one button
/// causes neighboring buttons to visually respond — this is intentional for
/// isolated floating buttons, but can feel jarring in a nav bar.
///
/// Reduce [stretch] for tightly-grouped buttons to keep the tactile press feel
/// without excessive cross-button coupling:
///
/// ```dart
/// // Nav bar / toolbar — subtle liquid feel, minimal coupling
/// GlassButton(
///   stretch: 0.15,
///   icon: Icon(CupertinoIcons.home),
///   onTap: () {},
/// )
///
/// // Standalone FAB — full liquid feel (default)
/// GlassButton(
///   icon: Icon(CupertinoIcons.add),
///   onTap: () {},
/// )
/// ```
///
/// Setting [stretch] to `0.0` disables drag-following entirely while keeping
/// the press-scale effect ([interactionScale]).
class GlassButton extends StatefulWidget {
  static const LiquidShape _defaultOvalShape = LiquidOval();
  static const LiquidShape _defaultCapsuleShape =
      LiquidRoundedSuperellipse(borderRadius: 1000);

  /// Creates a glass button with an icon.
  const GlassButton({
    required this.icon,
    required this.onTap,
    super.key,
    this.label = '',
    this.size,
    double? width,
    double? height,
    double? iconSize,
    this.iconColor,
    this.shape = _defaultOvalShape,
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.tintColor,
    this.focusNode,
    this.autofocus = false,
    // LiquidStretch properties
    this.interactionScale,
    this.stretch = 0.5,
    this.resistance = 0.01,
    this.stretchHitTestBehavior = HitTestBehavior.opaque,
    // GlassGlow properties
    this.glowColor,
    this.glowRadius,
    // null → native iOS 26 shape-clipped specular (wide 1.6 radius, sigma-16 blur, soft sheen).
    // 0.0  → opt out; pure ambient lift only.
    // > 0  → custom explicit radius.
    this.glowBlurRadius,
    this.glowSpreadRadius,
    this.glowOpacity,
    this.glowHitTestBehavior = HitTestBehavior.opaque,
    this.enabled = true,
    this.style = GlassButtonStyle.filled,
    this.persistPressOnDrag = true,
    this.anchorStretch = true,
    this.anchorStretchSettings,
    this.alignment = Alignment.center,
    this.ambientBaseLight,
    this.pressLightColor,
    this.platformViewBackdrop = false,
    this.canRequestFocus = true,
    this.excludeFromSemantics = false,
    this.semanticsIdentifier,
    this.isSelected,
    this.isToggled,
    this.isChecked,
    this.isStationary = false,
  })  : width = width ??
            (size == null
                ? 56
                : size == GlassButtonSize.large
                    ? GlassButtonSizeMetrics.largeMinHeight
                    : size == GlassButtonSize.medium
                        ? GlassButtonSizeMetrics.mediumMinHeight
                        : GlassButtonSizeMetrics.compactMinHeight),
        height = height ??
            (size == null
                ? 56
                : size == GlassButtonSize.large
                    ? GlassButtonSizeMetrics.largeMinHeight
                    : size == GlassButtonSize.medium
                        ? GlassButtonSizeMetrics.mediumMinHeight
                        : GlassButtonSizeMetrics.compactMinHeight),
        iconSize = iconSize ??
            (size == null
                ? 24.0
                : size == GlassButtonSize.large
                    ? GlassButtonSizeMetrics.largeIconSize
                    : size == GlassButtonSize.medium
                        ? GlassButtonSizeMetrics.mediumIconSize
                        : GlassButtonSizeMetrics.compactIconSize),
        child = null;

  /// Creates a glass button with custom content.
  ///
  /// This allows you to use any widget as the button's content instead of
  /// just an icon. Useful for text buttons, composite content, etc.
  ///
  /// Example:
  /// ```dart
  /// GlassButton.custom(
  ///   onTap: () {},
  ///   size: GlassButtonSize.large,
  ///   style: GlassButtonStyle.clear,
  ///   child: const Text('Play'),
  /// )
  /// ```
  const GlassButton.custom({
    required this.child,
    required this.onTap,
    super.key,
    this.label = '',
    this.size,
    this.width,
    this.height,
    LiquidShape? shape,
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.tintColor,
    this.focusNode,
    this.autofocus = false,
    // LiquidStretch properties
    this.interactionScale,
    this.stretch = 0.5,
    this.resistance = 0.01,
    this.stretchHitTestBehavior = HitTestBehavior.opaque,
    // GlassGlow properties
    this.glowColor,
    this.glowRadius,
    // null → native iOS 26 shape-clipped specular (wide 1.6 radius, sigma-16 blur, soft sheen).
    // 0.0  → opt out; pure ambient lift only.
    // > 0  → custom explicit radius.
    this.glowBlurRadius,
    this.glowSpreadRadius,
    this.glowOpacity,
    this.glowHitTestBehavior = HitTestBehavior.opaque,
    this.enabled = true,
    this.style = GlassButtonStyle.filled,
    this.persistPressOnDrag = true,
    this.anchorStretch = true,
    this.anchorStretchSettings,
    this.alignment = Alignment.center,
    this.ambientBaseLight,
    this.pressLightColor,
    this.platformViewBackdrop = false,
    this.canRequestFocus = true,
    this.excludeFromSemantics = false,
    this.semanticsIdentifier,
    this.isSelected,
    this.isToggled,
    this.isChecked,
    this.isStationary = false,
  })  : shape =
            shape ?? (size != null ? _defaultCapsuleShape : _defaultOvalShape),
        icon = null,
        iconSize = 24.0,
        iconColor = null;

  // ===========================================================================
  // Content Properties
  // ===========================================================================

  /// The widget to display in the button.
  ///
  /// Mutually exclusive with [child]. Pass any widget — standard [Icon]
  /// widgets will inherit color and size from [iconColor] and [iconSize]
  /// via [IconTheme]. Custom widgets handle their own styling.
  final Widget? icon;

  /// Custom widget to display in the button.
  ///
  /// Mutually exclusive with [icon]. Use [GlassButton.custom] constructor
  /// to provide custom content.
  final Widget? child;

  /// Optional native iOS size preset (`UIButton.Configuration.Size`).
  ///
  /// - On [GlassButton] (icon constructor), sets default [width] and [height]
  ///   to [GlassButtonSize.minHeight] (`28`, `28`, `34`, or `50 pt`) and default
  ///   [iconSize] to [GlassButtonSize.iconSize] (`18`, `18`, `21`, or `22 pt`).
  ///   Explicit [width], [height], and [iconSize] values still take precedence.
  /// - On [GlassButton.custom], applies [GlassButtonSize.minHeight] as minimum
  ///   width/height, applies locale-aware [GlassButtonSize.resolvePadding],
  ///   merges [GlassButtonSize.labelStyle] and [GlassButtonSize.iconSize] into
  ///   [child], and defaults [shape] to a stadium capsule when omitted.
  /// - Presets match UIKit's painted capsule bounds without inflating hit-test
  ///   geometry; wrap compact sizes ([GlassButtonSize.mini],
  ///   [GlassButtonSize.small], [GlassButtonSize.medium]) in outer padding when
  ///   Apple HIG's `44 × 44 pt` minimum touch target is required.
  /// - When `null` (default), preserves legacy sizing (`56 × 56 pt`, `24 pt`
  ///   icon on [GlassButton]; unconstrained content sizing on
  ///   [GlassButton.custom]).
  final GlassButtonSize? size;

  /// Size of the icon (only used when [icon] is provided).
  ///
  /// Defaults to [GlassButtonSize.iconSize] when [size] is set, or `24.0`
  /// otherwise.
  final double iconSize;

  /// Color of the icon (only used when [icon] is provided).
  ///
  /// Supports [CupertinoDynamicColor]. When null, defaults to a
  /// luminance-contrasted [CupertinoColors.black] or [CupertinoColors.white]
  /// for [GlassButtonStyle.prominent] (in [GlassSurfaceStyle.solid] or tinted
  /// [GlassSurfaceStyle.glass] mode) and opaque custom solid [color]s,
  /// [CupertinoColors.white] for untinted prominent glass, and
  /// [CupertinoColors.label] otherwise.
  final Color? iconColor;

  // ===========================================================================
  // Button Properties
  // ===========================================================================

  /// Callback when the button is tapped.
  ///
  /// If [enabled] is false, this callback will not be invoked.
  final VoidCallback onTap;

  /// Whether the button is enabled.
  ///
  /// When false, the button will be visually disabled and [onTap] will not
  /// be invoked. The button will render with reduced opacity.
  ///
  /// Defaults to true.
  final bool enabled;

  /// Optional selection state reported to assistive technology (VoiceOver,
  /// TalkBack).
  ///
  /// When `null` (the default), the button omits selection semantics so plain
  /// action buttons do not announce `"not selected"`. When `true` or `false`,
  /// the button participates in selection semantics (`Semantics.selected`).
  final bool? isSelected;

  /// Optional toggle state reported to assistive technology (VoiceOver,
  /// TalkBack).
  ///
  /// When `null` (the default), the button omits toggled semantics. When `true`
  /// or `false` (for example in `GlassToggle.button`), the button exposes
  /// toggle semantics (`Semantics.toggled`) on its single accessibility node,
  /// in place of the button role: it reads as a switch that is on or off.
  /// macOS gives the button role precedence over the switch role and then
  /// reports no on/off state; iOS and Android read any toggled node as a
  /// switch.
  final bool? isToggled;

  /// Optional checked state of a radio button reported to assistive
  /// technology, for a button that is one option of a set where exactly one
  /// is chosen (for example in `GlassToggle.button` with
  /// `semanticsInMutuallyExclusiveGroup`).
  ///
  /// When `null` (the default), the button omits checked semantics. When
  /// `true` or `false`, the button reads as an option of a mutually
  /// exclusive group that is checked or not, in place of the button role,
  /// which macOS gives precedence over the radio button role. Pair it with
  /// [isSelected] on iOS, which reads a radio button's selected trait rather
  /// than its checked state. Takes precedence over [isToggled].
  final bool? isChecked;

  /// Semantic label for accessibility.
  ///
  /// This label is announced by screen readers to describe the button's
  /// purpose. If empty, the button's visual content is used instead.
  ///
  /// Defaults to an empty string.
  final String label;

  /// Width of the button in logical pixels.
  ///
  /// When `null`, the button will size itself based on parent constraints
  /// (e.g. expanding to fill an [Expanded] widget).
  ///
  /// The default [GlassButton] constructor sets this to 56.0 for icon buttons.
  /// The [GlassButton.custom] constructor defaults to `null` so the button
  /// respects flexible parent layouts.
  final double? width;

  /// Height of the button in logical pixels.
  ///
  /// Defaults to 56.0.
  final double? height;

  // ===========================================================================
  // Glass Effect Properties
  // ===========================================================================

  /// Shape of the glass button.
  ///
  /// Can be [LiquidOval], [LiquidRoundedRectangle], or
  /// [LiquidRoundedSuperellipse].
  ///
  /// Defaults to [LiquidOval].
  final LiquidShape shape;

  /// Glass effect settings for the button.
  ///
  /// Controls the visual appearance of the glass effect including thickness,
  /// blur radius, color tint, lighting, and more.
  ///
  /// If null, settings are inherited from [DefaultButtonSettings] (set via
  /// [GlassAppBar.buttonSettings]), then from the page-level glass layer,
  /// then from the app-level [GlassTheme].
  final LiquidGlassSettings? settings;

  /// Whether to create its own layer or use grouped glass within an existing
  /// layer.
  ///
  /// - `false` (default): Uses [LiquidGlass.grouped], must be inside a
  /// [LiquidGlassLayer].
  ///   This is more performant when you have multiple glass elements that
  ///   can share the same rendering context.
  ///
  /// - `true`: Uses [LiquidGlass.withOwnLayer], can be used anywhere.
  ///   Creates an independent glass rendering context for this button.
  ///
  /// Defaults to false.
  final bool useOwnLayer;

  /// Rendering quality for the glass effect.
  ///
  /// Defaults to [GlassQuality.standard], which uses backdrop filter rendering.
  /// This works reliably in all contexts, including scrollable lists.
  ///
  /// Use [GlassQuality.premium] for the full Impeller shader pipeline. When using
  /// premium quality on a standalone button (outside of an [AdaptiveLiquidGlassLayer]
  /// or [LiquidGlassLayer]), you **must** also set [useOwnLayer] to `true`.
  /// Without it, the button has no ancestor layer to render against and will show
  /// an assertion error in debug mode (graceful pass-through in release).
  ///
  /// ```dart
  /// // ✓ Correct — standalone premium button
  /// GlassButton(
  ///   quality: GlassQuality.premium,
  ///   useOwnLayer: true,
  ///   icon: Icon(CupertinoIcons.play),
  ///   onTap: () {},
  /// )
  ///
  /// // ✓ Also correct — inside an AdaptiveLiquidGlassLayer (no useOwnLayer needed)
  /// AdaptiveLiquidGlassLayer(
  ///   quality: GlassQuality.premium,
  ///   child: GlassButton(
  ///     icon: Icon(CupertinoIcons.play),
  ///     onTap: () {},
  ///   ),
  /// )
  /// ```
  final GlassQuality? quality;

  /// The visual style of the button.
  ///
  /// - [GlassButtonStyle.filled] (default): Standard refractive glass
  ///   (`.buttonStyle(.glass)`) in [GlassSurfaceStyle.glass] mode, or an iOS
  ///   `tertiarySystemFill` recessed well (`.buttonStyle(.bordered)`) in
  ///   [GlassSurfaceStyle.solid] mode.
  /// - [GlassButtonStyle.prominent]: Thicker frosted/accent glass
  ///   (`.buttonStyle(.glassProminent)`) in [GlassSurfaceStyle.glass] mode, or
  ///   an opaque accent fill (`.buttonStyle(.borderedProminent)`, defaulting to
  ///   `CupertinoTheme.of(context).primaryColor`) in [GlassSurfaceStyle.solid]
  ///   mode.
  /// - [GlassButtonStyle.clear]: Low-frost crystal glass
  ///   (`UIButton.Configuration.clearGlass()`) in [GlassSurfaceStyle.glass] mode
  ///   resolved from [LiquidGlassSettings.clear] (promoted to its own layer when
  ///   not nested inside a non-refracting ancestor), or a subtle whisper-tinted
  ///   fill (`#0D000000` light / `#14FFFFFF` dark) in [GlassSurfaceStyle.solid]
  ///   mode.
  /// - [GlassButtonStyle.transparent]: No resting background
  ///   (`.buttonStyle(.borderless)`); useful inside [GlassButtonGroup] or for
  ///   borderless actions.
  final GlassButtonStyle style;

  /// How the button's surface is painted.
  ///
  /// If null (the default), inherits from the nearest ancestor
  /// [InheritedGlassSurfaceStyle] (such as a `solid` `GlassContainer.card` or
  /// `GlassGroupedSection`), falling back to [GlassSurfaceStyle.glass].
  ///
  /// - [GlassSurfaceStyle.glass]: Renders refractive liquid glass via
  ///   [AdaptiveGlass] and [GlassGlow] (optionally tinted with [tintColor]).
  /// - [GlassSurfaceStyle.solid]: Bypasses [AdaptiveGlass], [GlassGlow], and
  ///   backdrop filters completely (zero shader cost) while keeping tactile
  ///   [LiquidStretch] press inflation, hover/focus highlights, keyboard
  ///   activation, and `GlassMaterialize` transitions.
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit resting fill color override for [GlassSurfaceStyle.solid]
  /// buttons.
  ///
  /// Supports [CupertinoDynamicColor], resolved against the active
  /// [BuildContext]. In [GlassSurfaceStyle.solid] mode:
  /// - [GlassButtonStyle.filled]: Defaults to [resolveGlassSolidWellColor]
  ///   (`#1E767680` light / `#3D767680` dark) when null.
  /// - [GlassButtonStyle.prominent]: Defaults to [tintColor] or
  ///   `CupertinoTheme.of(context).primaryColor` when null.
  /// - [GlassButtonStyle.transparent]: Renders no resting fill when null, or
  ///   paints [color] when provided.
  ///
  /// Ignored in [GlassSurfaceStyle.glass] mode (pass [tintColor] to tint a
  /// refractive glass button, or set `surfaceStyle: GlassSurfaceStyle.solid`;
  /// a debug-mode message is printed if [color] is set in glass mode).
  final Color? color;

  /// Accent tint color for [GlassSurfaceStyle.glass] buttons (mirroring
  /// SwiftUI's `.tint(...)` on `.buttonStyle(.glass)` and
  /// `.buttonStyle(.glassProminent)`).
  ///
  /// Supports [CupertinoDynamicColor]. When non-null in
  /// [GlassSurfaceStyle.glass] mode (except [GlassButtonStyle.transparent]),
  /// floods the glass body via [GlassBodyMode.clear] (`alpha ≈ 0.24` for
  /// [GlassButtonStyle.filled], `alpha ≈ 0.85` for
  /// [GlassButtonStyle.prominent], or preserving [tintColor]'s explicit alpha
  /// when `< 1.0`) and promotes the button to an isolated layer so grouped
  /// ancestor layers never discard the tint while retaining full refraction,
  /// frost, blur, and Fresnel rim highlights.
  ///
  /// Also honoured as a fallback accent fill in [GlassSurfaceStyle.solid] +
  /// [GlassButtonStyle.prominent] when [color] is null.
  final Color? tintColor;

  // ===========================================================================
  // LiquidStretch Properties (Animation & Interaction)
  // ===========================================================================

  /// The scale factor to apply when the user is interacting with the button.
  ///
  /// - null (default): sized as iOS 26 does — the longest side grows by about
  ///   17 pt whatever the button's size, so a 56 pt circle inflates ~1.3× and
  ///   a 132 pt pill ~1.13×, on a snappy spring with a small undershoot on
  ///   release. The inflation is the tactile cue; the drag stretch is only a
  ///   tremor on top of it.
  /// - 1.0 means no scaling
  /// - Greater than 1.0 means the button will grow by a fixed factor
  /// - Less than 1.0 means the button will shrink
  final double? interactionScale;

  /// The factor to multiply the drag offset by to determine the stretch amount.
  ///
  /// Controls how much the button stretches in response to drag gestures:
  /// - 0.0 means no stretch
  /// - 1.0 means the stretch matches the drag offset exactly (usually too much)
  /// - 0.5 (default) provides a balanced, natural stretch effect
  ///
  /// Higher values create more dramatic squash and stretch animations.
  ///
  /// Defaults to 0.5.
  final double stretch;

  /// The resistance factor to apply to the drag offset.
  ///
  /// Controls how "sticky" the drag feels. Higher values create more
  /// resistance, making the button feel heavier and more sluggish. Lower
  /// values make it feel lighter and more responsive.
  ///
  /// Uses non-linear damping that increases with distance from the rest
  /// position.
  ///
  /// Defaults to 0.01.
  final double resistance;

  /// The hit test behavior for the stretch gesture listener.
  ///
  /// Controls how the stretch effect responds to touches:
  /// - [HitTestBehavior.opaque]: Consumes all touches (default)
  /// - [HitTestBehavior.translucent]: Allows touches to pass through
  /// - [HitTestBehavior.deferToChild]: Only responds when touching the child
  ///
  /// Defaults to [HitTestBehavior.opaque].
  final HitTestBehavior stretchHitTestBehavior;

  // ===========================================================================
  // GlassGlow Properties (Touch Effects)
  // ===========================================================================

  /// The color of the glow effect.
  ///
  /// The glow will have this color's opacity at the center and fade to fully
  /// transparent at the edge. Use semi-transparent colors for best results.
  ///
  /// If null, uses the primary glow color from [GlassTheme].
  ///
  /// Common values:
  /// - `Colors.white24`: Subtle white glow
  /// - `Colors.blue.withOpacity(0.3)`: Blue glow
  /// - [Colors.transparent]: Disables glow effect
  ///
  /// Defaults to null (uses theme).
  final Color? glowColor;

  /// Radius of the directional specular sheen as a fraction of the button's
  /// shortest side.
  ///
  /// This controls the shape-clipped, touch-tracking highlight that follows
  /// the finger across the glass surface — iOS 26's `.glassEffect(.interactive())`
  /// behaviour applied at the button level.
  ///
  /// - `null` (default): Native iOS 26 mode. Resolves to a wide, calibrated
  ///   1.6 radius with a soft sigma-16 Gaussian blur and subtle specular alpha,
  ///   clipped strictly to [shape] via [ShapeBorderClipper]. The light washes
  ///   smoothly across the button surface without producing a concentrated,
  ///   pointy hotspot, matching Apple's touch-reactive glass reflection.
  /// - `0.0`: Opt out. No directional sheen — the press brightens the whole
  ///   surface evenly through [ambientBaseLight] only.
  /// - `> 0.0`: Custom explicit radius. The glow is still clipped to [shape]
  ///   but uses the supplied radius instead of the native default.
  ///
  /// **Note:** The specular sheen is geometrically bounded by the button's
  /// [shape] and can never escape the glass boundary. For grouped buttons,
  /// use [GlassButtonGroup] — the whole platter shares one glow layer, so
  /// dragging across buttons sweeps the highlight seamlessly from button to
  /// button, matching iOS 26 `GlassEffectContainer` behaviour.
  ///
  /// Defaults to `null` (native iOS 26 specular).
  final double? glowRadius;

  /// Additional Gaussian blur sigma applied to the glow halo.
  ///
  /// If null, the value from [GlassThemeData.glowColorsFor] is used.
  /// Pass 0 to disable blur. Values of 4–16 create a diffuse halo.
  final double? glowBlurRadius;

  /// Extra glow circle spread as a fraction of the layer's shortest side.
  ///
  /// If null, the value from [GlassThemeData.glowColorsFor] is used.
  final double? glowSpreadRadius;

  /// Master opacity multiplier (0–1) applied on top of [glowColor]'s alpha.
  ///
  /// If null, the value from [GlassThemeData.glowColorsFor] is used.
  final double? glowOpacity;

  /// The hit test behavior for the glow gesture listener.
  ///
  /// Controls how the glow effect responds to touches:
  /// - [HitTestBehavior.opaque]: Consumes all touches (default)
  /// - [HitTestBehavior.translucent]: Allows touches to pass through
  /// - [HitTestBehavior.deferToChild]: Only responds when touching the child
  ///
  /// Defaults to [HitTestBehavior.opaque].
  final HitTestBehavior glowHitTestBehavior;

  /// Whether the pressed glass distortion persists while the finger is held
  /// down, even if dragged far away from the button.
  ///
  /// - `true` (default): The distortion and glow stay active for the entire
  ///   duration the finger is on screen, matching iOS 26 toolbar/navigation
  ///   buttons (Weather app, Maps, etc.). The button stretches with a jelly
  ///   feel and maintains its pressed visual state until the finger lifts.
  ///
  /// - `false`: The distortion cancels when the finger moves beyond the tap
  ///   tolerance (~18 logical pixels), matching iOS 26 lock screen buttons
  ///   (camera, torch) that snap back if you drag away.
  ///
  /// Defaults to true.
  final bool persistPressOnDrag;

  /// Whether the stretch anchors the button in place.
  ///
  /// When `true` (default), the button stays fixed and elongates toward
  /// the finger — matching iOS 26 button behaviour.
  /// When `false`, the button follows the finger (jelly-follow mode).
  ///
  /// Defaults to `true`.
  ///
  /// See [LiquidStretch.anchorStretch].
  final bool anchorStretch;

  /// Fine-tuning for the anchor stretch effect.
  ///
  /// Controls intensity, squash, translation damping, and bounciness. When
  /// `null` (the default) the theme's settings apply, or failing that the
  /// tremor a native button shows on a long drag: `intensity: 0.1`,
  /// `squashFactor: 0.1`, `translationDamping: 0.1`, `bounciness: 0.0` — no
  /// more than ~5 % of elongation, matching squash, a few points of travel,
  /// and no rebound of its own, since the release bounce is in the press
  /// scale. `AnchorStretchSettings()` gives the jelly stretch other glass
  /// widgets use.
  ///
  /// See [AnchorStretchSettings] for details.
  final AnchorStretchSettings? anchorStretchSettings;

  /// How to align the child content within the button bounds.
  ///
  /// Defaults to [Alignment.center], which is correct for icon buttons.
  /// Use [Alignment.topLeft] or similar for custom card-style layouts.
  final AlignmentGeometry alignment;

  /// Opacity of the ambient base light when the button is pressed.
  ///
  /// A pressed iOS 26 button brightens evenly across its whole surface for as
  /// long as the finger is down, on the same timescale as its inflation, and
  /// wherever the finger goes. This is that brightening — the whole pressed
  /// highlight, since [glowRadius] defaults to `0`.
  ///
  /// - null (default): [GlassDefaults.ambientBaseLight] — the even lift of a
  ///   pressed iOS 26 surface, measured at about +15 luma with the refraction
  ///   still showing through — and [GlassDefaults.ambientBaseLightDark] in
  ///   dark mode, halved for [GlassSurfaceStyle.solid]
  /// - 0.0: No ambient base light
  /// - 0.6: Near-white, closer to a frosted highlight
  ///
  /// An explicit value is honoured unchanged in both brightness modes.
  final double? ambientBaseLight;

  /// The colour of the light this button gains while pressed, hovered or
  /// focused: the ambient base light, whose strength is [ambientBaseLight],
  /// and, while [glowRadius] is null, the native specular sheen at its usual
  /// soft strength.
  ///
  /// - null (default): the theme's [GlassGlowColors.pressLight] for the
  ///   current brightness, then white
  ///
  /// White is the iOS 26 lift over the system's neutral backgrounds. Over a
  /// tinted or coloured page it washes the pressed surface toward white, so
  /// the press reads as a white flash rather than a brighter piece of the
  /// same glass; a colour taken from the page keeps it in tone. The colour's
  /// own alpha scales both lights. An explicit [glowColor] still sets the
  /// sheen.
  final Color? pressLightColor;

  /// When true (typically for iOS PlatformViews), forces the BackdropFilter
  /// fallback render path instead of the Impeller-native shader. Forwarded to
  /// the underlying [AdaptiveGlass].
  final bool platformViewBackdrop;

  /// When true, signals that this button does not animate its layout bounds
  /// during normal display (i.e. it is stationary at rest, like an extra
  /// button anchored inside a compound tab bar).
  ///
  /// Stationary buttons retain their [BackdropFilter] blur even under
  /// [GlassQuality.minimal], matching the visual appearance of the surrounding
  /// bar surface. Generic interactive buttons default to `false`, which omits
  /// the blur in minimal mode to avoid compositor flicker caused by
  /// continuously changing spring-animated bounds.
  ///
  /// Defaults to `false` — existing behaviour is preserved.
  final bool isStationary;

  /// Optional stable semantics identifier for UI test automation (Android
  /// `resource-id` / iOS `accessibilityIdentifier`).
  final String? semanticsIdentifier;

  // ===========================================================================
  // Focus / Keyboard Properties
  // ===========================================================================

  /// An optional focus node to use for this button.
  ///
  /// Providing a [FocusNode] gives programmatic control over focus:
  /// - `focusNode.requestFocus()` — focus the button from code.
  /// - Listen to `focusNode` to react to focus changes.
  ///
  /// If null, the button manages its own internal focus node.
  final FocusNode? focusNode;

  /// Whether this button should be focused automatically when it is inserted
  /// into the widget tree.
  ///
  /// Defaults to false. Set to true for the primary action button in a dialog
  /// or confirmation sheet so keyboard users can confirm immediately.
  final bool autofocus;

  /// Whether the button can request focus.
  ///
  /// Defaults to true. If false, the button will not be focusable via keyboard
  /// traversal, but will still be tappable and accessible to screen readers.
  final bool canRequestFocus;

  /// Whether to exclude this button from the semantics tree.
  ///
  /// Useful when the button is used as a purely visual container for other
  /// interactive widgets (e.g., in [GlassButtonGroup.icons]).
  final bool excludeFromSemantics;

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _saturationController;
  late final CurvedAnimation _saturationAnimation;
  late final Listenable _overlayListenable;
  final ValueNotifier<bool> _isHovered = ValueNotifier(false);
  final ValueNotifier<bool> _isFocused = ValueNotifier(false);
  bool _didWarnSurfaceParams = false;

  @override
  void initState() {
    super.initState();
    _saturationController = AnimationController(
      // Brightens over the press inflation and collapses on release, as the
      // native highlight does (~150 ms up, gone within ~60 ms of lift-off).
      duration: GlassDefaults.ambientLiftDuration,
      reverseDuration: GlassDefaults.ambientLiftReverseDuration,
      vsync: this,
    );
    _saturationAnimation = CurvedAnimation(
      parent: _saturationController,
      curve: Curves.easeOut,
    );
    _overlayListenable = Listenable.merge([
      _saturationAnimation,
      _isHovered,
      _isFocused,
    ]);
  }

  Timer? _keyboardPulseTimer;

  @override
  void didUpdateWidget(GlassButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.surfaceStyle != oldWidget.surfaceStyle ||
        widget.settings != oldWidget.settings ||
        widget.quality != oldWidget.quality ||
        widget.color != oldWidget.color) {
      _didWarnSurfaceParams = false;
    }
    if ((oldWidget.enabled && !widget.enabled) ||
        oldWidget.persistPressOnDrag != widget.persistPressOnDrag) {
      _keyboardPulseTimer?.cancel();
      _keyboardPulseTimer = null;
      if (_saturationController.value > 0.0 ||
          _saturationController.isAnimating) {
        _saturationController.reverse();
      }
      if (!widget.enabled) {
        _isHovered.value = false;
        _isFocused.value = false;
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Keyboard activation — mirrors the touch press animation so sighted
  // keyboard users receive the same visual feedback as touch users.
  // Called by ActivateIntent (Space / Enter on focused button).
  //
  // Respects GlassAccessibilityData.reduceMotion: when the user has enabled
  // "Reduce Motion" on their device, the animation pulse is skipped and the
  // callback fires immediately — matching iOS 26 behaviour.
  // ---------------------------------------------------------------------------
  void _activateFromKeyboard() {
    if (!mounted || !widget.enabled) return;
    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    if (!reduceMotion) _saturationController.forward();
    widget.onTap();
    if (!mounted || reduceMotion) return;
    _keyboardPulseTimer?.cancel();
    _keyboardPulseTimer = Timer(_saturationController.duration!, () {
      _keyboardPulseTimer = null;
      if (mounted) _saturationController.reverse();
    });
  }

  @override
  void dispose() {
    _keyboardPulseTimer?.cancel();
    _keyboardPulseTimer = null;
    _saturationAnimation.dispose();
    _saturationController.dispose();
    _isHovered.dispose();
    _isFocused.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Tap-based pressed state (persistPressOnDrag: false)
  // Used by lock screen camera/torch buttons — cancels on drag.
  //
  // All press handlers below guard on `mounted` before touching
  // [_saturationController]: a button can be DISPOSED mid-press — e.g. a
  // collapsing nav mini-bar removed by the very tap that expands it — after which
  // a queued pointerUp / pointerCancel still dispatches here and would call
  // `.reverse()` on the disposed controller, throwing
  // `AnimationController.reverse() called after dispose()` (assert `_ticker != null`).
  // ---------------------------------------------------------------------------

  void _releaseSaturation() {
    if (!mounted) return;
    if (_saturationController.value > 0.0 ||
        _saturationController.isAnimating) {
      _saturationController.reverse();
    }
  }

  void _handleTapDown(TapDownDetails details) {
    if (!mounted || !widget.enabled) return;
    _saturationController.forward();
  }

  void _handleTapUp(TapUpDetails details) => _releaseSaturation();

  void _handleTapCancel() => _releaseSaturation();

  // ---------------------------------------------------------------------------
  // Pointer-based pressed state (persistPressOnDrag: true)
  // Used by toolbar/nav buttons — distortion persists while finger is down.
  // Raw Listener tracks the pointer until pointerUp/Cancel regardless of
  // distance, matching iOS 26 Weather/Maps button behaviour.
  // ---------------------------------------------------------------------------

  void _handlePointerDown(PointerDownEvent event) {
    if (!mounted || !widget.enabled) return;
    _saturationController.forward();
  }

  void _handlePointerUp(PointerUpEvent event) => _releaseSaturation();

  void _handlePointerCancel(PointerCancelEvent event) => _releaseSaturation();

  /// Texture headroom for the press inflation: half the growth of the longest
  /// side, plus room for the overshoot and the drag stretch. A fixed factor on
  /// an unsized button is budgeted for one up to 480 px wide.
  double _pressHeadroom(double? interactionScale) {
    final growth = interactionScale == null
        ? LiquidStretch.nativePressGrowth
        : math.max(widget.width ?? 480, widget.height ?? 480) *
            (interactionScale - 1.0);
    return (growth / 2 + 8).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveSurfaceStyle = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final isSolid = effectiveSurfaceStyle == GlassSurfaceStyle.solid;

    assert(() {
      final hasUnusedGlassParams =
          (widget.surfaceStyle == GlassSurfaceStyle.solid &&
                  (widget.settings != null || widget.quality != null)) ||
              (isSolid && widget.settings != null);
      if (hasUnusedGlassParams) {
        if (!_didWarnSurfaceParams) {
          _didWarnSurfaceParams = true;
          debugPrint(
            'GlassButton: `settings` / `quality` have no effect when '
            '`surfaceStyle` is GlassSurfaceStyle.solid (a solid button is a '
            'flat fill and does not use the glass shader).',
          );
        }
      } else if (!isSolid && widget.color != null) {
        if (!_didWarnSurfaceParams) {
          _didWarnSurfaceParams = true;
          debugPrint(
            'GlassButton: `color` has no effect when `surfaceStyle` is '
            'GlassSurfaceStyle.glass. Pass `tintColor` to tint a glass button, '
            'or set `surfaceStyle: GlassSurfaceStyle.solid` for a flat fill.',
          );
        }
      }
      return true;
    }());

    final resolvedColor =
        CupertinoDynamicColor.maybeResolve(widget.color, context);
    final resolvedTint =
        CupertinoDynamicColor.maybeResolve(widget.tintColor, context);
    final resolvedIconColor =
        CupertinoDynamicColor.maybeResolve(widget.iconColor, context);

    // Resolve resting solid fill when in GlassSurfaceStyle.solid mode.
    final Color? solidFillColor = isSolid
        ? switch (widget.style) {
            GlassButtonStyle.filled =>
              resolvedColor ?? resolveGlassSolidWellColor(context),
            GlassButtonStyle.prominent => resolvedColor ??
                resolvedTint ??
                CupertinoDynamicColor.resolve(
                  CupertinoTheme.of(context).primaryColor,
                  context,
                ),
            GlassButtonStyle.clear => resolvedColor ??
                (GlassTheme.brightnessOf(context) == Brightness.dark
                    ? const Color(0x14FFFFFF)
                    : const Color(0x0D000000)),
            GlassButtonStyle.transparent => resolvedColor,
          }
        : null;

    // Effective prominent tint in glass mode: matches solid prominent,
    // GlassBarItemStyle.prominent, and SwiftUI `.buttonStyle(.glassProminent)`
    // by defaulting untinted prominent buttons to CupertinoTheme.primaryColor.
    // Disabled prominent buttons revert to muted neutral glass (matching UIKit
    // and GlassBarItemStyle.prominent).
    final Color? effectiveProminentGlassTint = (!isSolid &&
            widget.style == GlassButtonStyle.prominent &&
            widget.enabled)
        ? (resolvedTint ??
            CupertinoDynamicColor.resolve(
              CupertinoTheme.of(context).primaryColor,
              context,
            ))
        : null;

    // Contrast-aware foreground for prominent buttons (solid or glass) and
    // solid buttons with an explicit high-alpha fill (`a > 0.5`).
    final Color? contrastForeground;
    if (isSolid &&
        (widget.style == GlassButtonStyle.prominent ||
            (resolvedColor != null && resolvedColor.a > 0.5))) {
      contrastForeground = solidFillColor!.computeLuminance() > 0.55
          ? CupertinoColors.black
          : CupertinoColors.white;
    } else if (effectiveProminentGlassTint != null) {
      contrastForeground = effectiveProminentGlassTint.computeLuminance() > 0.55
          ? CupertinoColors.black
          : CupertinoColors.white;
    } else {
      contrastForeground = null;
    }

    // Resolve interaction settings: explicit widget param > theme > default
    final themeInteraction = GlassThemeData.of(context).interaction;
    final effectiveInteractionScale =
        widget.interactionScale ?? themeInteraction.interactionScale;

    final resolvedGlowColors =
        GlassThemeData.of(context).glowColorsFor(context);
    // The press light's colour: explicit widget param > the theme's colour
    // for this brightness > white.
    final Color? pressLightColor =
        CupertinoDynamicColor.maybeResolve(widget.pressLightColor, context) ??
            resolvedGlowColors.pressLight;
    final Color effectiveAmbientBaseLightColor =
        pressLightColor ?? CupertinoColors.white;
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;

    // Build the content widget (either icon or custom child)
    final Color defaultIconColor = contrastForeground ??
        (isSolid
            ? CupertinoColors.label.resolveFrom(context)
            : (CupertinoTheme.of(context).textTheme.textStyle.color ??
                CupertinoColors.label));

    final buttonSize = widget.size;
    final Widget resolvedChild;
    if (widget.child != null) {
      final TextStyle? mergedTextStyle = buttonSize != null
          ? buttonSize.labelStyle.copyWith(
              color: contrastForeground,
            )
          : (contrastForeground != null
              ? TextStyle(color: contrastForeground)
              : null);
      final IconThemeData? mergedIconTheme =
          (buttonSize != null || contrastForeground != null)
              ? IconThemeData(
                  color: contrastForeground,
                  size: buttonSize?.iconSize,
                )
              : null;
      Widget customChild = widget.child!;
      if (mergedIconTheme != null) {
        customChild = IconTheme.merge(
          data: mergedIconTheme,
          child: customChild,
        );
      }
      if (mergedTextStyle != null) {
        customChild = DefaultTextStyle.merge(
          style: mergedTextStyle,
          child: customChild,
        );
      }
      resolvedChild = customChild;
    } else {
      resolvedChild = IconTheme(
        data: IconThemeData(
          color: resolvedIconColor ?? defaultIconColor,
          size: widget.iconSize,
        ),
        child: widget.icon ?? const SizedBox.shrink(),
      );
    }

    final alignedContent = Align(
      alignment: widget.alignment,
      widthFactor: widget.width == null ? 1.0 : null,
      heightFactor: widget.height == null ? 1.0 : null,
      child: resolvedChild,
    );

    final rawContentWidget = SizedBox(
      height: widget.height,
      width: widget.width,
      child: (widget.child != null && buttonSize != null)
          ? ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: widget.width ?? buttonSize.minHeight,
                minHeight: widget.height ?? buttonSize.minHeight,
              ),
              child: Padding(
                padding: buttonSize.resolvePadding(context),
                child: alignedContent,
              ),
            )
          : alignedContent,
    );

    // In glass mode, dim interior content rather than wrapping AdaptiveGlass in
    // an ancestor Opacity saveLayer — on Impeller Metal, a fractional Opacity
    // saveLayer isolates the backdrop and causes the glass shader to disappear.
    // Use GlassControlledOpacity so the node stays stably mounted at opacity
    // 1.0 (preserving child State across enabled toggles) while keeping
    // alwaysNeedsCompositing == false and avoiding an unnecessary OpacityLayer.
    final contentWidget = isSolid
        ? rawContentWidget
        : GlassControlledOpacity(
            opacity: widget.enabled ? 1.0 : 0.5,
            child: rawContentWidget,
          );

    // 2. Build the inner content (Ambient base + Glow/Solid + Icon/Child)
    //
    // The ambient base light is the even surface brightening a pressed iOS 26
    // button keeps for as long as the finger is down, wherever it goes. On
    // bright opaque solid fills (e.g. a `#FFFFFF` pill in dark mode) where no
    // explicit `pressLightColor` was supplied, automatically darken slightly on
    // press/hover/focus rather than washing white-on-white.
    final materializeScope =
        isSolid ? GlassMaterializeScope.maybeOf(context) : null;
    final double glassProgress =
        (materializeScope?.glassProgress ?? 1.0).clamp(0.0, 1.0);

    final bool useDarkPressOverlay = widget.pressLightColor == null &&
        isSolid &&
        solidFillColor != null &&
        solidFillColor.a > 0.5 &&
        solidFillColor.computeLuminance() > 0.65;
    final Color overlayBaseColor = useDarkPressOverlay
        ? CupertinoColors.black
        : effectiveAmbientBaseLightColor;
    final double effectiveAmbientBaseLight = widget.ambientBaseLight ??
        (useDarkPressOverlay
            ? 0.12
            : isDark
                ? (isSolid ? 0.14 : GlassDefaults.ambientBaseLightDark)
                : GlassDefaults.ambientBaseLight);

    final ambientOverlay = AnimatedBuilder(
      animation: _overlayListenable,
      builder: (context, _) {
        double opacity = _saturationAnimation.value * effectiveAmbientBaseLight;
        if (_isFocused.value) {
          opacity += 0.15;
        } else if (_isHovered.value) {
          opacity += 0.08;
        }
        if (isSolid) {
          opacity *= glassProgress;
        }
        if (opacity <= 0) return const SizedBox.shrink();
        // Clipped to the button's shape: the fill covers the whole box and
        // relied on the blur layer's clip to hide the corners, so with
        // `blur: 0` (no blur layer) or in `solid` mode a pressed pill would
        // otherwise light up as a rectangle.
        return Positioned.fill(
          child: IgnorePointer(
            child: ClipPath(
              clipper: ShapeBorderClipper(shape: widget.shape),
              child: ColoredBox(
                color: overlayBaseColor.withValues(
                  alpha: (overlayBaseColor.a * opacity).clamp(0.0, 1.0),
                ),
              ),
            ),
          ),
        );
      },
    );

    final bool hasStretch = widget.stretch > 0;
    final Widget surfaceWidget;
    final bool skipBoundary;

    if (isSolid) {
      // ---- SOLID SURFACE FAST-PATH (0 Shaders, 0 BackdropFilters) -----------
      final solidContent =
          GlassMaterializeScope.wrapContent(context, contentWidget);
      final solidChild = Stack(
        alignment: widget.alignment,
        children: [
          ambientOverlay,
          solidContent,
        ],
      );
      final effectiveFillColor = solidFillColor?.withValues(
        alpha: (solidFillColor.a * glassProgress).clamp(0.0, 1.0),
      );
      surfaceWidget = solidFillColor != null
          ? DecoratedBox(
              decoration: ShapeDecoration(
                color: effectiveFillColor,
                shape: widget.shape,
              ),
              child: solidChild,
            )
          : ClipPath(
              clipper: ShapeBorderClipper(shape: widget.shape),
              child: solidChild,
            );
      // Vector fill + crisp vector text/icons — skip RepaintBoundary so press
      // inflation re-rasterizes sharply without allocating an offscreen texture.
      skipBoundary = true;
    } else {
      // ---- GLASS SURFACE PATH -----------------------------------------------
      final effectiveQuality = GlassThemeHelpers.resolveQuality(
        context,
        widgetQuality: widget.quality,
      );

      final isNativeGlow = widget.glowRadius == null;
      // Native specular sheen is subtle (~10% alpha in light mode, ~7% in dark mode)
      // to provide a delicate specular highlight on top of ambientBaseLight
      // without creating a dense, opaque white fog circle. A press light colour
      // tints it too, at the same strength: left white, its additive glow alone
      // still washes a pressed button on a tinted page toward white.
      final double nativeGlowAlpha = isDark ? 0x12 / 0xFF : 0x1A / 0xFF;
      final nativeGlowColor = pressLightColor == null
          ? (isDark ? const Color(0x12FFFFFF) : const Color(0x1AFFFFFF))
          : effectiveAmbientBaseLightColor.withValues(
              alpha: effectiveAmbientBaseLightColor.a * nativeGlowAlpha,
            );

      final effectiveGlowColor = widget.glowColor ??
          (isNativeGlow ? nativeGlowColor : resolvedGlowColors.primary) ??
          CupertinoColors.white.withValues(alpha: 0.24);
      final effectiveGlowBlurRadius =
          widget.glowBlurRadius ?? resolvedGlowColors.glowBlurRadius;
      final effectiveGlowSpreadRadius =
          widget.glowSpreadRadius ?? resolvedGlowColors.glowSpreadRadius;
      final effectiveGlowOpacity =
          widget.glowOpacity ?? resolvedGlowColors.glowOpacity;

      // The overlay sits under the content so the icon or label stays crisp
      // while the surface behind it brightens, as it does natively.
      final contentWithAmbient = Stack(
        alignment: widget.alignment,
        children: [
          ambientOverlay,
          contentWidget,
        ],
      );

      // Resolve effective glow radius:
      //   null → native iOS 26 calibrated 1.6 (wide spread spanning across the
      //          button surface, giving a smooth, subtle gradient rather than a
      //          concentrated flashlight hotspot; clipped safely by ShapeBorderClipper).
      //   0.0  → explicitly disabled.
      //   > 0  → caller's explicit override.
      final effectiveGlowRadius = widget.glowRadius ?? 1.6;

      // Resolve effective blur: honor explicit widget overrides even in native
      // glow mode; otherwise fall back to 16.0 for native sheen or the theme's
      // configured blur for explicit glowRadius values.
      final nativeGlowBlurRadius = widget.glowBlurRadius ??
          (isNativeGlow ? 16.0 : effectiveGlowBlurRadius);

      // This part is static relative to the glass saturation pulse.
      // clipper is passed directly to GlassGlow (not to AdaptiveGlass) so the
      // spotlight is bounded by the button's shape geometry. This is the same
      // pattern GlassTabBar uses — the 2D radial gradient is clipped inside
      // GlassGlowLayer.paint(), leaving the Impeller shader and its texture
      // headroom completely untouched.
      final glowContent = GlassGlow(
        enabled: widget.enabled,
        clipper: ShapeBorderClipper(shape: widget.shape),
        glowColor: effectiveGlowColor,
        glowRadius: effectiveGlowRadius,
        glowBlurRadius: nativeGlowBlurRadius,
        glowSpreadRadius: effectiveGlowSpreadRadius,
        glowOpacity: effectiveGlowOpacity,
        hitTestBehavior: widget.glowHitTestBehavior,
        child: contentWithAmbient,
      );

      // 3. Animate ONLY the glass settings that change during interaction
      surfaceWidget = AnimatedBuilder(
        animation: _saturationAnimation,
        child: glowContent,
        builder: (context, child) {
          if (widget.style == GlassButtonStyle.transparent) {
            // Clip interaction glow to the button's shape so it doesn't
            // bleed into a rectangle.
            return ClipPath(
              clipper: _ExpandedShapeClipper(shape: widget.shape, expansion: 0),
              clipBehavior: Clip.antiAlias,
              child: child!,
            );
          }

          // Resolve settings: widget explicit → clear preset (when styled clear)
          // → app bar default → inherited theme/layer.
          final effectiveExplicit = widget.settings ??
              (widget.style == GlassButtonStyle.clear
                  ? LiquidGlassSettings.clear(context)
                  : DefaultButtonSettings.of(context));
          var baseSettings = GlassThemeHelpers.resolveSettings(
            context,
            explicit: effectiveExplicit,
          );

          // Prominent style: thicker, accent-tinted glass for primary CTAs
          // (defaults to CupertinoTheme.primaryColor when untinted). When
          // disabled, reverts to neutral glass so unavailable primary actions
          // do not dominate the surface, matching UIKit and
          // GlassBarItemStyle.prominent.
          if (widget.style == GlassButtonStyle.prominent && widget.enabled) {
            baseSettings = baseSettings.copyWith(
              thickness: (baseSettings.effectiveThickness * 2.5).clamp(30, 100),
              lightIntensity:
                  (baseSettings.effectiveLightIntensity * 1.5).clamp(0.3, 1.0),
            );
          }

          // Tinted glass: flood body via GlassBodyMode.clear so hex colors stay
          // accurate while preserving active GlassStyle refraction, frost, blur,
          // and Fresnel rim highlights. Prominent enabled buttons flood with
          // `resolvedTint ?? primaryColor`; disabled prominent buttons stay
          // neutral glass; disabled tinted filled buttons attenuate tint alpha
          // by 0.5 without wrapping AdaptiveGlass in an Impeller-breaking
          // Opacity saveLayer.
          final Color? activeGlassTint =
              widget.style == GlassButtonStyle.prominent
                  ? (resolvedTint ?? effectiveProminentGlassTint)
                  : resolvedTint;
          if (activeGlassTint != null) {
            final double defaultTintAlpha =
                widget.style == GlassButtonStyle.prominent ? 0.85 : 0.24;
            final double baseTintAlpha =
                activeGlassTint.a < 1.0 ? activeGlassTint.a : defaultTintAlpha;
            final double effectiveTintAlpha =
                widget.enabled ? baseTintAlpha : baseTintAlpha * 0.5;
            baseSettings = baseSettings.copyWith(
              glassColor: activeGlassTint.withValues(alpha: effectiveTintAlpha),
              bodyMode: GlassBodyMode.clear,
            );
          }

          // Promote to own layer when tinted or prominent so grouped ancestor
          // layers never discard per-button settings/tint, while preserving the
          // nested-glass vibrancy fast-path (avoidsRefraction) inside glass
          // containers and dialogs so nested buttons do not mount extra
          // BackdropFilters.
          final avoidsRefraction = context
                  .dependOnInheritedWidgetOfExactType<InheritedLiquidGlass>()
                  ?.avoidsRefraction ??
              false;
          final effectiveUseOwnLayer = widget.useOwnLayer ||
              (!avoidsRefraction &&
                  (resolvedTint != null ||
                      widget.style == GlassButtonStyle.prominent ||
                      widget.style == GlassButtonStyle.clear));

          // The ambient base light and GlassGlow already are the whole pressed
          // highlight. The shaders' additive glow on top of them washes the
          // surface and its rim out to white, and over a platform view or on
          // tinted/prominent buttons the frosted fallback's black overlay
          // darkens the edges on top of GlassGlow (#742). Only neutral
          // light-mode GlassQuality.minimal buttons take the darkening pass.
          return AdaptiveGlass(
            shape: widget.shape,
            settings: baseSettings, // Preserve user's saturation setting!
            quality: effectiveQuality,
            useOwnLayer: effectiveUseOwnLayer,
            glowIntensity: effectiveQuality == GlassQuality.minimal &&
                    !isDark &&
                    !widget.platformViewBackdrop &&
                    activeGlassTint == null
                ? _saturationAnimation.value
                : 0.0,
            // isStationary: true → pass isInteractive:false so _FrostedFallback
            // keeps its BackdropFilter blur in GlassQuality.minimal (the guard
            // only bites on the minimal path; standard/premium are unaffected).
            isInteractive: !widget.isStationary,
            platformViewBackdrop: widget.platformViewBackdrop,
            // Give the RepaintBoundary texture extra headroom for the press scale
            // animation. When effectiveUseOwnLayer is true, the glass layer creates
            // its own Impeller texture; without this margin, Transform.scale in
            // LiquidStretch clips at the original texture edge.
            clipExpansion: effectiveUseOwnLayer &&
                    (effectiveInteractionScale == null ||
                        effectiveInteractionScale > 1.0)
                ? EdgeInsets.all(_pressHeadroom(effectiveInteractionScale))
                : EdgeInsets.zero,
            child: child!,
          );
        },
      );

      // 4. Wrap with stretch animation and interaction containers
      // We skip RepaintBoundary when the button can be stretched in premium/minimal:
      // - Minimal: always skipped (vector ClipPath — no bitmap to distort).
      // - Premium + stretch: skipped to avoid scaling cached Impeller edge mattes.
      // - Premium + no stretch (stretch == 0): kept.
      // - Standard: always kept.
      skipBoundary = effectiveQuality == GlassQuality.minimal ||
          (effectiveQuality == GlassQuality.premium && hasStretch);
    }

    final stretchContent = LiquidStretch(
      enabled: widget.enabled,
      // A fixed factor when one is given; otherwise the native sizing.
      interactionScale: effectiveInteractionScale ?? 1.0,
      pressGrowth: effectiveInteractionScale == null
          ? LiquidStretch.nativePressGrowth
          : null,
      stretch: widget.stretch != 0.5
          ? widget.stretch
          : themeInteraction.stretch ?? widget.stretch,
      resistance: widget.resistance != 0.01
          ? widget.resistance
          : themeInteraction.resistance ?? widget.resistance,
      hitTestBehavior: widget.stretchHitTestBehavior,
      anchorStretch: widget.anchorStretch != true
          ? widget.anchorStretch
          : themeInteraction.anchorStretch ?? widget.anchorStretch,
      anchorStretchSettings: widget.anchorStretchSettings ??
          themeInteraction.anchorStretchSettings ??
          AnchorStretchSettings.nativeTremor,
      child: surfaceWidget,
    );

    final stretchWidget =
        skipBoundary ? stretchContent : RepaintBoundary(child: stretchContent);

    // Apply group opacity when disabled in solid mode (no backdrop shader).
    // Glass mode dims interior content inside AdaptiveGlass above so Impeller's
    // glass shader never renders beneath a fractional Opacity saveLayer.
    // Use GlassControlledOpacity so the node stays stably mounted at opacity
    // 1.0 (preserving child State across enabled toggles) while keeping
    // alwaysNeedsCompositing == false so skipBoundary and
    // opensRenderPassBelow() remain intact.
    final innerWidget = isSolid
        ? GlassControlledOpacity(
            opacity: widget.enabled ? 1.0 : 0.5,
            child: stretchWidget,
          )
        : stretchWidget;

    // ---------------------------------------------------------------------------
    // GlassFocusRegion abstracts the focus ring painting and keyboard intent
    // mapping, while we retain ownership of the state (via isFocusedNotifier)
    // so we can merge it into our AnimatedBuilder without causing full rebuilds.
    // ---------------------------------------------------------------------------
    final focusableWidget = GlassFocusRegion(
      enabled: widget.enabled,
      focusNode: widget.focusNode,
      canRequestFocus: widget.canRequestFocus,
      autofocus: widget.autofocus,
      semanticLabel: (!widget.excludeFromSemantics && widget.label.isNotEmpty)
          ? widget.label
          : null,
      semanticsIdentifier:
          !widget.excludeFromSemantics ? widget.semanticsIdentifier : null,
      // A toggled button reads as a switch, a checked one as a radio
      // button: macOS gives `button` its role before either and then
      // reports no state.
      isButton: !widget.excludeFromSemantics &&
          widget.isToggled == null &&
          widget.isChecked == null,
      tracksSelection:
          !widget.excludeFromSemantics && widget.isSelected != null,
      isSelected: widget.isSelected ?? false,
      toggled: !widget.excludeFromSemantics && widget.isChecked == null
          ? widget.isToggled
          : null,
      checked: !widget.excludeFromSemantics ? widget.isChecked : null,
      // Route the tap through the Semantics node that carries the label so
      // that label, button role, and tap action all live on the same node.
      // The GestureDetectors below are excluded from semantics to prevent
      // them from registering a competing tap on a different node.
      semanticOnTap: (!widget.excludeFromSemantics && widget.enabled)
          ? widget.onTap
          : null,
      shape: widget.shape,
      isFocusedNotifier: _isFocused,
      isHoveredNotifier: _isHovered,
      onKeyboardActivate: _activateFromKeyboard,
      child: innerWidget,
    );

    // ---------------------------------------------------------------------------
    // Interaction wrapper: choose between tap-based and pointer-based press
    // tracking depending on persistPressOnDrag.
    //
    // persistPressOnDrag: true  → raw Listener wraps GestureDetector.
    //   The Listener tracks the pointer globally (pointerDown/Up/Cancel)
    //   so the pressed visual persists while the finger is down. The inner
    //   GestureDetector still handles onTap for the callback.
    //
    // persistPressOnDrag: false → GestureDetector handles everything.
    //   onTapDown/Up/Cancel drive the saturation controller, so dragging
    //   away cancels the pressed state (iOS lock screen behavior).
    // ---------------------------------------------------------------------------
    if (widget.persistPressOnDrag) {
      return Listener(
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        behavior: HitTestBehavior.opaque,
        child: GestureDetector(
          onTap: widget.enabled ? widget.onTap : null,
          behavior: HitTestBehavior.opaque,
          // Semantics live on the GlassFocusRegion node (via semanticOnTap).
          // Exclude the GestureDetector so its tap doesn't create a second,
          // unlabelled action node. When excludeFromSemantics is true, both
          // the region node and this detector are silent — consistent.
          excludeFromSemantics: true,
          child: focusableWidget,
        ),
      );
    }

    // Tap-based path (lock screen buttons)
    return GestureDetector(
      onTap: widget.enabled ? widget.onTap : null,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      behavior: HitTestBehavior.opaque,
      // Same rationale as above: semantics are owned by GlassFocusRegion.
      excludeFromSemantics: true,
      child: focusableWidget,
    );
  }
}

/// Clips to a [ShapeBorder]'s outer path, optionally expanded by [expansion]
/// pixels on all sides.
///
/// At rest ([expansion] > 0), the clip is slightly larger than the shape,
/// allowing the glass shader's rim/refraction to extend beyond the strict
/// shape boundary. During stretch interaction ([expansion] → 0), the clip
/// tightens to the exact shape boundary, hiding rasterization artifacts.
class _ExpandedShapeClipper extends CustomClipper<Path> {
  _ExpandedShapeClipper({
    required this.shape,
    this.expansion = 0.0,
  });

  final ShapeBorder shape;
  final double expansion;

  @override
  Path getClip(Size size) {
    if (expansion <= 0) {
      // Tight clip — exact shape boundary.
      return shape.getOuterPath(Offset.zero & size);
    }
    // Expanded clip — inflate the rect so the shape path extends beyond
    // the widget's layout bounds, giving the shader's rim room to render.
    final expandedRect = Rect.fromLTWH(
      -expansion,
      -expansion,
      size.width + expansion * 2,
      size.height + expansion * 2,
    );
    return shape.getOuterPath(expandedRect);
  }

  @override
  bool shouldReclip(_ExpandedShapeClipper oldClipper) =>
      shape != oldClipper.shape || expansion != oldClipper.expansion;
}

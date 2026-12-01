// ignore_for_file: public_member_api_docs
// ignore_for_file: deprecated_member_use
// Shared internal sub-widgets for GlassTabBar.bottom and GlassTabBar.searchable.
//
// NOT part of the public API — do not export from liquid_glass_widgets.dart.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import '../../../widgets/shared/glass_focus_region.dart';
import '../../../constants/glass_defaults.dart';
import '../../renderer/liquid_glass_renderer.dart';
import '../../../theme/glass_theme.dart';
import '../../../theme/glass_theme_settings.dart';
import '../../../types/glass_quality.dart';
import '../../../types/glass_style.dart';
import '../../../utils/draggable_indicator_physics.dart';
import 'lens_content_warp.dart';
import 'tab_bar_drag_gesture_mixin.dart';
import '../../../utils/glass_spring.dart';
import '../../../utils/indicator_jelly.dart';
import '../../../utils/indicator_lens.dart';
import '../../../widgets/interactive/glass_button.dart';
import '../../../widgets/overlays/glass_menu.dart' show GlassMenu;
import '../../../widgets/shared/adaptive_glass.dart';
import '../../../widgets/shared/animated_glass_indicator.dart';
import '../../../widgets/shared/inherited_liquid_glass.dart';
import '../../../widgets/surfaces/shared/tab_bar_extra_button.dart'
    show GlassTabBarExtraButton;
import '../../../widgets/surfaces/shared/tab_bar_types.dart'
    show MaskingQuality, JellyClipper;
import '../../../widgets/surfaces/glass_tab_bar.dart' show GlassTab;

// =============================================================================
// kBottomBarGlassDefaults — shared glass preset
// =============================================================================

/// Classic `v1.x` default [LiquidGlassSettings] for both [GlassTabBar.bottom]
/// and [GlassTabBar.searchable].
///
/// Alias for [LiquidGlassSettings.classicTabBar].
const kBottomBarGlassDefaults = LiquidGlassSettings.classicTabBar;

/// Resolves the default active-tab tint when neither `selectedIconColor` nor
/// `selectedLabelColor` is explicitly supplied.
///
/// Matches native iOS 26 / iOS 27 `UITabBar` by tinting the selected tab icon
/// and label with `CupertinoTheme.of(context).primaryColor` (defaulting to
/// `CupertinoColors.systemBlue`), while preserving monochrome [fallback] for
/// `GlassStyle.classic`.
Color resolveDefaultSelectedTabColor(BuildContext context, Color fallback) {
  final style = GlassTheme.maybeOf(context)?.data.style ?? GlassStyle.ios27;
  if (style == GlassStyle.classic) return fallback;
  final primary = CupertinoTheme.of(context).primaryColor;
  if (primary is CupertinoDynamicColor) {
    final brightness = GlassTheme.brightnessOf(context);
    return brightness == Brightness.dark ? primary.darkColor : primary.color;
  }
  return primary;
}

/// Resolves the default [LiquidGlassSettings] for [GlassTabBar.bottom] and
/// [GlassTabBar.searchable].
///
/// Follows the merge cascade:
/// 1. Explicit widget [settings] (highest priority)
/// 2. Ambient [GlassTheme] partial override (field delta from the active
///    [GlassStyle]'s surface variant) applied onto the active [GlassStyle]
///    tab-bar platter preset ([LiquidGlassSettings.classicTabBar] for
///    [GlassStyle.classic]; [LiquidGlassSettings.ios27Light] /
///    [LiquidGlassSettings.ios27Dark] for [GlassStyle.ios27])
/// 3. Built-in tab-bar platter preset for the active [GlassStyle]
LiquidGlassSettings resolveBarGlassSettings(
  BuildContext context,
  LiquidGlassSettings? explicit,
) {
  if (explicit != null) return explicit;
  final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
  final theme = GlassTheme.maybeOf(context)?.data;
  final style = theme?.style ?? GlassStyle.ios27;
  final base = switch (style) {
    GlassStyle.classic => kBottomBarGlassDefaults,
    GlassStyle.ios26 =>
      isDark ? LiquidGlassSettings.ios26Dark : LiquidGlassSettings.ios26Light,
    GlassStyle.ios27 =>
      isDark ? LiquidGlassSettings.ios27Dark : LiquidGlassSettings.ios27Light,
  };
  final themeOverride = theme?.settingsFor(context);
  if (themeOverride == null) return base;
  final surfaceBaseline = switch (style) {
    GlassStyle.classic =>
      isDark ? GlassThemeSettings.classicDark : GlassThemeSettings.classicLight,
    GlassStyle.ios26 =>
      isDark ? GlassThemeSettings.ios26Dark : GlassThemeSettings.ios26Light,
    GlassStyle.ios27 =>
      isDark ? GlassThemeSettings.ios27Dark : GlassThemeSettings.ios27Light,
  };
  return themeOverride.applyDeltaTo(base, surfaceBaseline);
}

// =============================================================================
// resolveBarLabelColor — shared icon/label color resolution
// =============================================================================

/// Resolves the dynamic icon/label color for both bars.
///
/// In the classic path ([darkAmount] null) this is the Cupertino label color
/// resolved against the ambient brightness — identical to the historical
/// behavior. When the content-aware brightness machinery is active,
/// [darkAmount] is the animated light→dark cross-fade position, and the
/// color interpolates between the label's light and dark variants so glyphs
/// fade with the rest of the appearance instead of snapping. Non-dynamic
/// custom label colors have no variants to fade between and are returned
/// as-is.
Color resolveBarLabelColor(BuildContext context, double? darkAmount) {
  final labelColor = CupertinoTheme.of(context).textTheme.textStyle.color ??
      CupertinoColors.label;
  if (darkAmount != null && labelColor is CupertinoDynamicColor) {
    // Content-aware path: animated cross-fade between light/dark variants.
    return Color.lerp(labelColor.color, labelColor.darkColor, darkAmount)!;
  }
  // Static path: resolve any CupertinoDynamicColor eagerly using the glass
  // brightness cascade. CupertinoDynamicColor returned unresolved works for
  // BottomBarTabItem (IconTheme resolves it during painting), but breaks for
  // SearchPill icons where .value is always the light-mode black. Using
  // GlassTheme.brightnessOf() — the package's single brightness authority —
  // ensures dark glass always produces white glyphs regardless of system brightness.
  if (labelColor is CupertinoDynamicColor) {
    final brightness = GlassTheme.brightnessOf(context);
    return brightness == Brightness.dark
        ? labelColor.darkColor
        : labelColor.color;
  }
  return labelColor;
}

// =============================================================================
// resolveActiveLensTabColors — active-lens foreground contrast for solid pills
// =============================================================================

/// Resolves the selected tab's foreground icon and label colors as the solid
/// resting indicator dissolves into the clear refractive glass droplet
/// (`intensity`: `0.0 → 0.15`).
///
/// Mirrors `GlassSegmentedControl`'s active-lens contrast behavior: when a
/// consumer configures an opaque luminance-inverted resting pill (e.g. a dark
/// `#121316` obsidian pill in Light Mode with white `#FFFFFF` selected glyphs,
/// or a `#FFFFFF` white pill in Dark Mode with dark `#121316` selected glyphs)
/// while keeping the active indicator lens clear (`indicatorSettings == null`
/// or `indicatorSettings.glassColor.a < 0.5`), the selected glyphs smoothly
/// cross-fade toward [dynamicLabelColor] over `glassPhase = (intensity / 0.15)`
/// in exact lockstep with [AnimatedGlassIndicator]'s `backgroundOpacity` ramp.
///
/// Non-inverted brand/accent tint colors (or custom opaque `indicatorSettings`)
/// pass through untouched.
({Color iconColor, Color? labelColor}) resolveActiveLensTabColors({
  required BuildContext context,
  required bool isLight,
  required double intensity,
  required Color? indicatorColor,
  required LiquidGlassSettings? indicatorSettings,
  required Color restingIconColor,
  required Color? restingLabelColor,
  required Color dynamicLabelColor,
  Color? fallbackLabelColor,
}) {
  if (intensity <= 0.0 ||
      indicatorColor == null ||
      (indicatorSettings != null && indicatorSettings.glassColor.a >= 0.5)) {
    return (iconColor: restingIconColor, labelColor: restingLabelColor);
  }
  final resolvedIndicator =
      CupertinoDynamicColor.resolve(indicatorColor, context);
  if (resolvedIndicator.a < 0.5) {
    return (iconColor: restingIconColor, labelColor: restingLabelColor);
  }
  final isIndicatorInverted = isLight
      ? resolvedIndicator.computeLuminance() < 0.5
      : resolvedIndicator.computeLuminance() > 0.5;
  if (!isIndicatorInverted) {
    return (iconColor: restingIconColor, labelColor: restingLabelColor);
  }

  final glassPhase = (intensity / 0.15).clamp(0.0, 1.0);
  final resolvedIcon = CupertinoDynamicColor.resolve(restingIconColor, context);
  final isIconInverted = isLight
      ? resolvedIcon.computeLuminance() > 0.5
      : resolvedIcon.computeLuminance() < 0.5;
  final effectiveIconColor = isIconInverted
      ? Color.lerp(resolvedIcon, dynamicLabelColor, glassPhase)!
      : restingIconColor;

  Color? effectiveLabelColor = restingLabelColor;
  final candidateLabelColor = restingLabelColor ?? fallbackLabelColor;
  if (candidateLabelColor != null) {
    final resolvedLabel =
        CupertinoDynamicColor.resolve(candidateLabelColor, context);
    final isLabelInverted = isLight
        ? resolvedLabel.computeLuminance() > 0.5
        : resolvedLabel.computeLuminance() < 0.5;
    if (isLabelInverted) {
      effectiveLabelColor =
          Color.lerp(resolvedLabel, dynamicLabelColor, glassPhase);
    }
  }
  return (iconColor: effectiveIconColor, labelColor: effectiveLabelColor);
}

// =============================================================================
// buildIconShadows — pure utility function (visibleForTesting for unit tests)
// =============================================================================

/// Builds multi-directional icon shadows that simulate a stroke/outline effect.
///
/// Returns `null` (no shadow) when:
/// - [thickness] is null (feature not requested), or
/// - [selected] is true AND [activeIcon] is non-null (distinct active icon
///   is used so outline shadow is not needed in that state).
///
/// Otherwise, generates 8 evenly-spaced [Shadow] offsets around the icon at
/// the given [thickness] radius using 45° increments.
///
/// Extracted from [BottomBarTabItem] to enable isolated unit testing.
@visibleForTesting
List<Shadow>? buildIconShadows({
  required Color iconColor,
  required double? thickness,
  required bool selected,
  required Widget? activeIcon,
}) {
  if (thickness == null || (selected && activeIcon != null)) return null;
  final shadows = <Shadow>[];
  const step = math.pi / 4;
  for (double a = 0; a < math.pi * 2; a += step) {
    shadows.add(Shadow(
      color: iconColor,
      offset: Offset.fromDirection(a, thickness),
    ));
  }
  return shadows;
}

// =============================================================================
// BottomBarTabItem — shared tab item widget
// =============================================================================

/// Renders a single tab item for [GlassTabBar.bottom] and [GlassTabBar.searchable].
///
/// Previously duplicated as `_BottomBarTab` and `_TabItem`. Single source of truth.
class BottomBarTabItem extends StatelessWidget {
  const BottomBarTabItem({
    required this.tab,
    required this.selected,
    this.semanticsSelected,
    required this.selectedIconColor,
    required this.unselectedIconColor,
    this.selectedLabelColor,
    this.unselectedLabelColor,
    this.selectedLabelStyle,
    this.unselectedLabelStyle,
    required this.iconSize,
    required this.textStyle,
    required this.labelFontSize,
    required this.iconLabelSpacing,
    required this.glowDuration,
    required this.glowBlurRadius,
    required this.glowSpreadRadius,
    required this.glowOpacity,
    required this.onTap,
    this.semanticOnTap,
    super.key,
  });

  final GlassTab tab;
  final bool selected;
  final bool? semanticsSelected;
  final Color selectedIconColor;
  final Color unselectedIconColor;
  final Color? selectedLabelColor;
  final Color? unselectedLabelColor;

  /// Per-state label text style. Merged over the base label style, so it can
  /// override font family / weight / letter-spacing while keeping the resolved
  /// [selectedLabelColor] / [unselectedLabelColor] (unless the style sets its
  /// own color). Null leaves the existing behavior unchanged.
  final TextStyle? selectedLabelStyle;
  final TextStyle? unselectedLabelStyle;

  final double iconSize;
  final TextStyle? textStyle;

  /// Font size for tab labels when [textStyle] is null.
  ///
  /// Mirrors [iconSize] as an explicit sizing knob. Defaults to 11.
  /// Reduce to 10 for bars with 4+ tabs or long label text.
  final double labelFontSize;
  final double iconLabelSpacing;
  final Duration glowDuration;
  final double glowBlurRadius;
  final double glowSpreadRadius;
  final double glowOpacity;
  // Nullable: when null the GestureDetector does not handle taps.
  // Pass null in contexts where the outer TabIndicator owns selection via
  // onTapDown, and accessibility is handled by the indicator's own Semantics.
  final VoidCallback? onTap;

  /// Activation for assistive technology and the keyboard, independent of the
  /// pointer path.
  ///
  /// The bottom and searchable bars own selection on the indicator's own
  /// `onTapDown`, so every tab is built with a null [onTap] and the
  /// [GestureDetector] here is excluded from semantics. Without this the tab's
  /// node is a button with a selected state and no [SemanticsAction.tap]:
  /// TalkBack and VoiceOver read every destination and can activate none, and
  /// a focused tab does not answer Enter or Space either.
  ///
  /// The layout passes `() => onTabSelected(i)`. It never takes pointer input,
  /// so the bar's own drag gesture is untouched.
  final VoidCallback? semanticOnTap;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? selectedIconColor : unselectedIconColor;
    final iconWidget = selected ? (tab.activeIcon ?? tab.icon) : tab.icon;
    final bool hasIcon = iconWidget != null;

    // Label style resolution — most-specific-wins:
    //   1. Base typography: caller [textStyle], else the built-in default keyed
    //      to the per-state icon color.
    //   2. An explicit per-state label color
    //      ([selectedLabelColor]/[unselectedLabelColor]) overrides the base
    //      color — including a color baked into [textStyle] — since it's the more
    //      specific intent. When null, textStyle's own color (or the icon-color
    //      default) stands.
    //   3. The per-state [selectedLabelStyle]/[unselectedLabelStyle] merges last,
    //      so a caller can set a heavier/different selected font on top.
    var baseLabelStyle = textStyle ??
        TextStyle(
          color: iconColor,
          fontSize: labelFontSize,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        );
    final perStateLabelColor =
        selected ? selectedLabelColor : unselectedLabelColor;
    if (perStateLabelColor != null) {
      baseLabelStyle = baseLabelStyle.copyWith(color: perStateLabelColor);
    }
    final stateLabelStyle =
        selected ? selectedLabelStyle : unselectedLabelStyle;
    final resolvedLabelStyle = stateLabelStyle != null
        ? baseLabelStyle.merge(stateLabelStyle)
        : baseLabelStyle;

    return GlassFocusRegion(
      enabled: true,
      isButton: true,
      tracksSelection: true,
      isSelected: semanticsSelected ?? selected,
      semanticLabel: tab.semanticLabel ?? tab.label ?? 'Tab',
      onKeyboardActivate: onTap ?? semanticOnTap,
      // The GestureDetector below is excluded from semantics, so the tap
      // action has to be declared here or the node carries none at all.
      semanticOnTap: onTap ?? semanticOnTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: GestureDetector(
        // onTap may be null when selection is owned by the outer TabIndicator
        // (visual path). When non-null it provides accessibility support for
        // VoiceOver / TalkBack which route through onTap, not onTapDown.
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        child: SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: hasIcon ? iconLabelSpacing : 0,
              children: [
                if (hasIcon)
                  ExcludeSemantics(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (tab.glowColor != null)
                          Positioned(
                            top: -24,
                            right: -24,
                            left: -24,
                            bottom: -24,
                            child: RepaintBoundary(
                              child: AnimatedContainer(
                                duration: glowDuration,
                                transformAlignment: Alignment.center,
                                curve: Curves.easeOutCirc,
                                transform: selected
                                    ? Matrix4.identity()
                                    : (Matrix4.identity()
                                      ..scale(0.4)
                                      ..rotateZ(-math.pi)),
                                child: AnimatedOpacity(
                                  duration: glowDuration,
                                  opacity: selected ? 1 : 0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: tab.glowColor!.withOpacity(
                                            selected ? glowOpacity : 0,
                                          ),
                                          blurRadius: glowBlurRadius,
                                          spreadRadius: glowSpreadRadius,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        IconTheme(
                          data: IconThemeData(
                            color: iconColor,
                            size: iconSize,
                            // Use the extracted top-level function for testability
                            shadows: buildIconShadows(
                              iconColor: iconColor,
                              thickness: tab.thickness,
                              selected: selected,
                              activeIcon: tab.activeIcon,
                            ),
                          ),
                          child: DefaultTextStyle(
                            style: DefaultTextStyle.of(context)
                                .style
                                .copyWith(color: iconColor),
                            child: iconWidget,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (tab.label != null)
                  // The enclosing Semantics already announces the tab, so the
                  // label text would otherwise be merged in a second time —
                  // announcing 'Home' as 'Home\nHome', and demoting
                  // semanticLabel from an override to a prefix.
                  ExcludeSemantics(
                    child: Text(
                      tab.label!,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: resolvedLabelStyle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// BottomBarExtraBtn — shared extra button widget
// =============================================================================

/// Renders the extra action button using [GlassButton].
///
/// Previously duplicated as `_ExtraButton` and `_ExtraBtn`. Single source of truth.
class BottomBarExtraBtn extends StatelessWidget {
  const BottomBarExtraBtn({
    required this.config,
    required this.quality,
    required this.iconColor,
    this.enableBlend = false,
    this.borderRadius,
    this.platformViewBackdrop = false,
    super.key,
  });

  final GlassTabBarExtraButton config;
  final GlassQuality quality;
  final Color iconColor;
  final bool enableBlend;
  final double? borderRadius;

  /// When true, routes rendering through the frosted fallback (live
  /// [BackdropFilter]) instead of the Impeller-native shader. Required when
  /// the button floats over an iOS PlatformView (e.g. a map) — the shader
  /// paths read a captured backdrop that excludes the platform view, so they
  /// render inert there. Matches [GlassButton.platformViewBackdrop].
  final bool platformViewBackdrop;

  @override
  Widget build(BuildContext context) {
    // Shape selection for the frosted fallback (BackdropFilter) path:
    //
    // When platformViewBackdrop is true, LiquidOval is swapped for
    // LiquidRoundedRectangle (radius = size / 2). Both produce a circle,
    // but AdaptiveGlass forwards LiquidRoundedRectangle's ClipRRect to the
    // PlatformView mutator stack. This constrains the UIKitView
    // compositing sample area to the circle boundary, preventing a rectangular
    // "light square" bleed from the BackdropFilter's rectangular capture region.
    // LiquidOval relies on a shader-side SDF clip which the mutator stack cannot
    // propagate to the native view layer, so it must not be used here.
    final effectiveShape = borderRadius != null
        ? LiquidRoundedRectangle(borderRadius: borderRadius!)
        : (platformViewBackdrop
            ? LiquidRoundedRectangle(borderRadius: config.size / 2)
            : const LiquidOval());

    Widget buildButton(VoidCallback onTap) {
      return GlassButton(
        icon: config.icon,
        onTap: onTap,
        label: config.label,
        width: config.size,
        height: config.size,
        quality: quality,
        iconColor: iconColor,
        useOwnLayer: !enableBlend, // When blending, share the parent's layer
        shape: effectiveShape,
        platformViewBackdrop: platformViewBackdrop,
        stretch: platformViewBackdrop ? 0.0 : 0.5,
        // The extra button is anchored inside the compound bar and does not
        // animate its layout bounds at rest. Marking it stationary lets
        // AdaptiveGlass retain the BackdropFilter blur in GlassQuality.minimal,
        // so it matches the frosted appearance of the main tab bar surface.
        // See: https://github.com/sdegenaar/liquid_glass_widgets/issues/203
        isStationary: true,
        enabled: config.enabled,
        isSelected: config.selected,
      );
    }

    if (config.isMenu) {
      return GlassMenu(
        menuAlignment: config.menuAlignment,
        menuWidth: config.menuWidth,
        menuHeight: config.menuHeight,
        autoAdjustToScreen: true,
        platformViewBackdrop: platformViewBackdrop,
        items: config.menuItems!,
        triggerBuilder: (context, toggleMenu) => buildButton(toggleMenu),
      );
    }

    return buildButton(config.onTap);
  }
}

// =============================================================================
// TabIndicator — draggable pill indicator with spring physics
// =============================================================================

/// Internal widget that manages the draggable indicator with physics.
///
/// Extracted from [GlassTabBar.bottom] to keep the public widget focused on layout
/// and configuration, while this widget owns all gesture, animation, and
/// rendering logic for the tab indicator pill.
///
/// Responsibilities:
/// - Horizontal drag gesture handling ([GestureDetector] + [Listener])
/// - Spring-based alignment animation ([VelocitySpringBuilder])
/// - Jelly deformation during drag ([SpringBuilder] + thickness)
/// - Dual rendering modes: [MaskingQuality.off] and [MaskingQuality.high]
class TabIndicator extends StatefulWidget {
  const TabIndicator({
    required this.childUnselected,
    required this.selectedTabBuilder,
    required this.tabIndex,
    required this.tabCount,
    required this.onTabChanged,
    required this.visible,
    required this.indicatorColor,
    required this.quality,
    this.backgroundQuality,
    required this.barHeight,
    required this.barBorderRadius,
    this.barShape,
    this.indicatorBorderRadius,
    this.indicatorShape,
    required this.tabPadding,
    required this.magnification,
    required this.innerBlur,
    required this.maskingQuality,
    this.indicatorSettings,
    this.backgroundKey,
    this.indicatorExpansion = const EdgeInsets.all(8.0),
    this.indicatorPinchStrength = 1.0,
    this.interactionGlowColor,
    this.interactionGlowRadius = 1.5,
    this.interactionGlowBlurRadius = 0,
    this.interactionGlowSpreadRadius = 0,
    this.interactionGlowOpacity = 1,
    this.interactionScale = 1.0,
    this.platformViewBackdrop = false,
    this.showDuringDragWhenHidden = false,
    this.springDescription,
    this.indicatorJelly,
    this.lensOptics,
    super.key,
  });

  /// Whether the native lens can run for these settings: it draws the
  /// selected content through a shader image filter (Impeller only) and
  /// bends the backdrop in the premium glass shader.
  static bool supportsNativeLens({
    required GlassQuality quality,
    required bool platformViewBackdrop,
    required MaskingQuality maskingQuality,
  }) {
    if (quality != GlassQuality.premium ||
        platformViewBackdrop ||
        maskingQuality != MaskingQuality.high) {
      return false;
    }
    return debugNativeLensSupported ?? ui.ImageFilter.isShaderFilterSupported;
  }

  /// Overrides the Impeller check in [supportsNativeLens] in tests.
  @visibleForTesting
  static bool? debugNativeLensSupported;

  final int tabIndex;
  final int tabCount;
  final bool visible;

  /// When `true` and [visible] is `false` (for example because
  /// `extraButton.selected == true`), the glass indicator lens still inflates
  /// while the user actively drags across the tab pill so they can scrub onto
  /// a tab natively.
  final bool showDuringDragWhenHidden;
  final Widget childUnselected;
  final Widget Function(BuildContext, double, Alignment) selectedTabBuilder;
  final Color? indicatorColor;
  final LiquidGlassSettings? indicatorSettings;
  final ValueChanged<int> onTabChanged;
  final GlassQuality quality;
  final GlassQuality? backgroundQuality;
  final double barHeight;
  final double barBorderRadius;
  final LiquidShape? barShape;
  final double? indicatorBorderRadius;
  final LiquidShape? indicatorShape;
  final EdgeInsetsGeometry tabPadding;
  final double magnification;
  final double innerBlur;
  final MaskingQuality maskingQuality;
  final SpringDescription? springDescription;
  final GlobalKey? backgroundKey;

  /// Physics of the native iOS jelly that stretches the indicator while it
  /// travels and squishes it when it lands.
  ///
  /// Defaults to [IndicatorJellyPhysics.native], measured from UIKit. Change
  /// single values with [IndicatorJellyPhysics.copyWith], or pass
  /// [IndicatorJellyPhysics.disabled] for the classic velocity squash.
  final IndicatorJellyPhysics? indicatorJelly;

  /// Native lens optics, or null for the single-pass refraction. The host
  /// passes them only where [supportsNativeLens] holds.
  final IndicatorLensOptics? lensOptics;

  /// How far the jelly indicator's leading and trailing edges expand
  /// past the tab boundary as the indicator translates. Higher values
  /// give a more dramatic "puff" stretch; lower values produce a
  /// tighter, more iOS-native feel. Defaults to `14` to match the
  /// pre-existing visual.
  final EdgeInsetsGeometry indicatorExpansion;

  /// Maximum concave lens pinch strength for the animated pill.
  /// Forwarded directly to [AnimatedGlassIndicator.pinchStrength].
  final double indicatorPinchStrength;

  final Color? interactionGlowColor;
  final double interactionGlowRadius;
  final double interactionGlowBlurRadius;
  final double interactionGlowSpreadRadius;
  final double interactionGlowOpacity;

  /// The scale factor applied by [LiquidStretch] on press.
  ///
  /// Pass `1.0` to disable scaling. Resolved by the parent widget from
  /// [GlassInteractionBehavior] before being forwarded here.
  final double interactionScale;

  /// When true, forces BackdropFilter rendering and refracts the icon layer
  /// instead of the backdrop — needed over iOS PlatformViews.
  final bool platformViewBackdrop;

  @override
  State<TabIndicator> createState() => TabIndicatorState();
}

/// State for [TabIndicator]. Public for testing via `@visibleForTesting`.
@visibleForTesting
class TabIndicatorState extends State<TabIndicator>
    with TabDragGestureMixin<TabIndicator> {
  static final Matrix4 _noVelocitySquash = Matrix4.identity();

  // ── Mixin interface ────────────────────────────────────────────────────────
  @override
  int get tabCount => widget.tabCount;
  @override
  int get tabIndex => widget.tabIndex;
  @override
  bool get isPlatformViewBackdrop => widget.platformViewBackdrop;
  @override
  bool get enableBarPlatterMotion => widget.interactionScale != 1.0;
  @override
  void notifyTabChanged(int index) => widget.onTabChanged(index);

  final GlobalKey _iconLayerKey = GlobalKey();

  /// Room around the bar for the lifted lens and its content warp, which
  /// reach past the bar's edges.
  static const double _kLensBleed = 24.0;

  IndicatorLensOptics? get _nativeLens {
    final optics = widget.lensOptics;
    return optics != null && optics.enabled ? optics : null;
  }

  final GlobalKey _unselectedTabsKey = GlobalKey();

  // Cached shape to avoid recreation on every animation frame
  late LiquidShape _barShape = widget.barShape ??
      LiquidRoundedSuperellipse(borderRadius: widget.barBorderRadius);

  @override
  void didUpdateWidget(covariant TabIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateTabAlignIfNeeded(oldWidget.tabIndex, oldWidget.tabCount);

    // Update cached shape if shape or border radius changes
    if (oldWidget.barShape != widget.barShape ||
        oldWidget.barBorderRadius != widget.barBorderRadius) {
      _barShape = widget.barShape ??
          LiquidRoundedSuperellipse(borderRadius: widget.barBorderRadius);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = GlassTheme.brightnessOf(context);
    final indicatorColor = widget.indicatorColor ??
        (brightness == Brightness.dark
            ? CupertinoColors.white.withValues(alpha: .1)
            : CupertinoColors.black.withValues(alpha: .1));
    final targetAlignment = computeTabAlignment(widget.tabIndex);

    // Nested-arc default: if the outer bar is a capsule sentinel (≥ 9999),
    // the indicator is also passed 9999 directly, so the glass shader clamps to
    // a true capsule even during jelly-bloom expansion (where the pill canvas
    // grows beyond its rest size and a finite radius would appear boxy).
    // For custom radii (e.g. GlassTabBar.bottom default 32), the indicator subtracts
    // the padding inset (4 px) to produce concentric nested arcs (32 − 4 = 28).
    // An explicit indicatorBorderRadius always takes priority.
    const indicatorPadding = 4.0;
    // The native lens is a capsule at rest and lifted alike.
    final indicatorRadius = widget.indicatorBorderRadius ??
        (widget.barBorderRadius >= GlassDefaults.capsuleRadius ||
                _nativeLens != null
            ? GlassDefaults.capsuleRadius
            : (widget.barBorderRadius - indicatorPadding).clamp(
                0.0,
                GlassDefaults.capsuleRadius,
              ));
    final indicatorShape = widget.indicatorShape ??
        LiquidRoundedSuperellipse(borderRadius: indicatorRadius);
    final effectiveIndicatorRadius = indicatorShape.effectiveRadius.isFinite
        ? indicatorShape.effectiveRadius
        : indicatorRadius;

    final enablePlatterMotion = enableBarPlatterMotion;

    // Outer platter physics calibrated against iOS 27 UITabBar (_UIFlexInteraction):
    // - Press scale (1.04×) with 320 ms snappy rise and 360 ms bouncy release.
    // - Position-damped in-bounds horizontal drift (~0.9–2.6 pt) via LiquidStretch,
    //   held steady while the finger stays down.
    // - Rubber-band edge overdrag past [0, width] via barSwayOffset.
    return SpringBuilder(
      spring: tabIsDragging
          ? TabDragGestureMixin.kPlatterTrackingSpring
          : TabDragGestureMixin.kPlatterReleaseSpring,
      value: barSwayOffset,
      builder: (context, swayValue, _) {
        return Transform.translate(
          offset: Offset(swayValue, 0),
          child: LiquidStretch(
            interactionScale: widget.interactionScale,
            stretch:
                enablePlatterMotion ? TabDragGestureMixin.kPlatterStretch : 0.0,
            resistance: TabDragGestureMixin.kPlatterResistance,
            anchorStretch: false,
            pressSpring: TabDragGestureMixin.kPlatterPressSpring,
            releaseSpring: TabDragGestureMixin.kPlatterReleaseSpring,
            child: Listener(
              // Raw pointer events fire BEFORE gesture recognizers and never compete
              // in the gesture arena, so tabIsDown is always set on the very first event.
              onPointerDown: (e) => onBarPointerDown(e.position),
              onPointerUp: (e) => onBarPointerUp(e.position),
              onPointerCancel: (e) => onBarPointerCancel(e.position),
              child: GestureDetector(
                key: ValueKey(gestureEpoch),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragDown: onBarDragDown,
                onHorizontalDragStart: onBarDragStart,
                onHorizontalDragUpdate: onBarDragUpdate,
                onHorizontalDragEnd: onBarDragEnd,
                // On cancel (e.g. parent scroll steals the gesture or pointer goes
                // off-screen), tabIsDown is cleared by the Listener when pointer lifts.
                onHorizontalDragCancel: onBarDragCancel,
                onTapDown:
                    onBarTapDown, // DX1: makes jelly visible on desktop taps
                onTapUp: onBarTapUp,
                onTapCancel: onBarTapCancel,
                child: VelocitySpringBuilder(
                  value: tabXAlign,
                  springWhenActive: GlassSpring.interactive(),
                  springWhenReleased: widget.springDescription ??
                      GlassSpring.snappy(
                        duration: const Duration(milliseconds: 350),
                      ),
                  active: tabIsDragging,
                  builder: (context, value, velocity, child) {
                    // tabXAlign is a PHYSICAL coordinate (−1 = physical left,
                    // +1 = physical right) — always. Use Alignment (not
                    // AlignmentDirectional) so that Flutter does not re-apply
                    // the RTL flip and land the pill on the mirror-image tab.
                    final alignment = Alignment(value, 0);
                    final effectiveVisible = widget.visible ||
                        (widget.showDuringDragWhenHidden && tabIsDragging);

                    // Native iOS jelly: travel stretch, landing squish and
                    // settle, driven alongside the position spring.
                    final jellyPhysics =
                        widget.indicatorJelly ?? IndicatorJellyPhysics.native;
                    return IndicatorJellyBuilder(
                      target: tabXAlign,
                      lead: value,
                      itemCount: widget.tabCount,
                      dragging: tabIsDragging,
                      physics: jellyPhysics,
                      builder: (context, nativeJelly, _) {
                        final jelly = jellyPhysics.enabled ? nativeJelly : null;
                        return SpringBuilder(
                          spring: GlassSpring.snappy(
                            duration: const Duration(milliseconds: 300),
                          ),
                          // Keep thickness active while:
                          //  - tabIsDown (tap pressed, 420 ms window for spring travel), OR
                          //  - tabIsDragging (finger is physically moving — keep glass alive
                          //    even when passing back over the selected tab), OR
                          //  - the spring still has meaningful separation from target.
                          // Threshold 0.05 (was 0.10) catches the full deceleration tail.
                          value: effectiveVisible &&
                                  (tabIsDown ||
                                      tabIsDragging ||
                                      (value - targetAlignment).abs() > 0.05)
                              ? 1.0
                              : 0.0,
                          builder: (context, thickness, child) {
                            // Lazy evaluation optimization: skip dual-layer masking and
                            // jelly clipper allocations when hidden, while preserving the
                            // outer glass background and keyed unselected tab subtree so
                            // toggling `visible` (e.g. `extraButton.selected`) never
                            // unmounts tab FocusNodes or re-rasterizes the track blur.
                            if (thickness < 0.01 &&
                                !effectiveVisible &&
                                widget.maskingQuality == MaskingQuality.high) {
                              return _buildSimpleMode(
                                alignment: alignment,
                                targetAlignment: Alignment(targetAlignment, 0),
                                thickness: 0.0,
                                velocity: 0.0,
                                indicatorShape: indicatorShape,
                                effectiveIndicatorRadius:
                                    effectiveIndicatorRadius,
                                indicatorColor: indicatorColor,
                                effectiveVisible: false,
                              );
                            }

                            // Calculate jelly transform for the clipper (only when needed)
                            final jellyTransform = jelly != null
                                ? _noVelocitySquash
                                : DraggableIndicatorPhysics.buildJellyTransform(
                                    velocity: Offset(velocity, 0),
                                    maxDistortion: 0.8,
                                    velocityScale: 10,
                                  );

                            // Switch rendering mode based on masking quality
                            switch (widget.maskingQuality) {
                              case MaskingQuality.off:
                                return _buildSimpleMode(
                                  alignment: alignment,
                                  // Same physical-coordinate reasoning as above:
                                  // targetAlignment is a physical x-value.
                                  targetAlignment:
                                      Alignment(targetAlignment, 0),
                                  thickness: thickness,
                                  velocity: velocity,
                                  jelly: jelly,
                                  indicatorShape: indicatorShape,
                                  effectiveIndicatorRadius:
                                      effectiveIndicatorRadius,
                                  indicatorColor: indicatorColor,
                                  effectiveVisible: effectiveVisible,
                                );

                              case MaskingQuality.high:
                                return _buildHighQualityMode(
                                  alignment: alignment,
                                  thickness: thickness,
                                  velocity: velocity,
                                  jelly: jelly,
                                  jellyTransform: jellyTransform,
                                  indicatorShape: indicatorShape,
                                  effectiveIndicatorRadius:
                                      effectiveIndicatorRadius,
                                  indicatorColor: indicatorColor,
                                  effectiveVisible: effectiveVisible,
                                  isResting: thickness < 0.01 &&
                                      (value - targetAlignment).abs() < 0.001 &&
                                      (jelly == null || jelly.isIdentity),
                                );
                            }
                          },
                        ); // SpringBuilder (thickness)
                      }, // IndicatorJellyBuilder builder
                    ); // IndicatorJellyBuilder
                  }, // VelocitySpringBuilder builder
                ), // VelocitySpringBuilder
              ), // GestureDetector
            ), // Listener
          ), // LiquidStretch
        ); // Transform.translate
      }, // SpringBuilder builder (sway)
    ); // SpringBuilder (sway)
  }

  /// Wraps the bar pill with a light-mode drop shadow using inverse clipping.
  ///
  /// Builds a standalone shadow widget for the tab pill.
  ///
  /// Rendered as a SIBLING in the parent Stack, BELOW the glass pill,
  /// so it doesn't interfere with the blend group compositing.
  /// Returns null in dark mode or when no shadow is configured.
  Widget? buildShadowOverlay(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    if (isDark) return null;

    final effectiveSettings = InheritedLiquidGlass.ofOrDefault(context);
    final shadows = effectiveSettings.effectiveShadow;
    if (shadows.isEmpty) return null;

    return IgnorePointer(
      child: ClipPath(
        clipBehavior: Clip.antiAlias,
        clipper: _InverseBarClipper(_barShape),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: _barShape,
            shadows: shadows,
          ),
        ),
      ),
    );
  }

  /// Wraps [child] in a [GlassGlow] sensor if the resolved glow color is
  /// non-transparent. When [GlassInteractionBehavior.none] or [scaleOnly] is
  /// active, the parent passes [Colors.transparent] — we skip the wrapper
  /// entirely to avoid three extra widget/render-object allocations per frame.
  Widget _wrapWithGlow({required Widget child}) {
    final effectiveColor =
        widget.interactionGlowColor ?? const Color(0x1FFFFFFF);
    if (effectiveColor.a == 0) return child;
    return GlassGlow(
      clipper: ShapeBorderClipper(shape: _barShape),
      glowColor: effectiveColor,
      glowRadius: widget.interactionGlowRadius,
      glowBlurRadius: widget.interactionGlowBlurRadius,
      glowSpreadRadius: widget.interactionGlowSpreadRadius,
      glowOpacity: widget.interactionGlowOpacity,
      child: child,
    );
  }

  /// Builds simple rendering mode without masking (MaskingQuality.off).
  ///
  /// Only renders tabs once without dual-layer masking. Maximum performance.
  Widget _buildSimpleMode({
    required AlignmentGeometry alignment,
    required AlignmentGeometry targetAlignment,
    required double thickness,
    required double velocity,
    IndicatorJelly? jelly,
    required LiquidShape indicatorShape,
    required double effectiveIndicatorRadius,
    required Color indicatorColor,
    required bool effectiveVisible,
  }) {
    return SizedBox(
      height: widget.barHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: _wrapWithGlow(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Glass background (Cached to prevent blur re-rasterization on pill drag)
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: AdaptiveGlass.grouped(
                        quality: widget.backgroundQuality ?? widget.quality,
                        platformViewBackdrop: widget.platformViewBackdrop,
                        shape: _barShape,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),

                  // Unselected icons — always visible, all tabs in unselected style.
                  // The glass indicator refracts this layer as the pill moves over it.
                  Positioned.fill(
                    child: Container(
                      padding: widget.tabPadding,
                      child: KeyedSubtree(
                        key: _unselectedTabsKey,
                        child: widget.childUnselected,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Glass indicator — on top so it refracts the icon layer AND the glow beneath.
          if (effectiveVisible && thickness > 0.05)
            AnimatedGlassIndicator(
              velocity: velocity,
              jelly: jelly,
              itemCount: widget.tabCount,
              alignment: alignment,
              thickness: thickness,
              quality: widget.quality,
              indicatorColor: indicatorColor,
              isBackgroundIndicator: false,
              innerBlur: widget.innerBlur,
              padding: const EdgeInsets.all(4),
              expansion: widget.indicatorExpansion,
              settings: widget.indicatorSettings,
              shape: indicatorShape,
              borderRadius: effectiveIndicatorRadius,
              pinchStrength: widget.indicatorPinchStrength,
              backgroundKey: widget.platformViewBackdrop
                  ? _iconLayerKey
                  : widget.backgroundKey,
            ),

          // Persistent selected-icon overlay — always rendered at the TARGET
          // (settled) tab position regardless of spring thickness. This ensures
          // the selected icon stays vibrant (selected style) at rest, not washed
          // out by the unselected-style icons in the layer below.
          if (effectiveVisible)
            Positioned.fill(
              child: Align(
                alignment: targetAlignment,
                child: FractionallySizedBox(
                  widthFactor: 1 / widget.tabCount,
                  child: Container(
                    padding: widget.tabPadding,
                    height: widget.barHeight,
                    child: widget.selectedTabBuilder(context, 1.0,
                        targetAlignment.resolve(Directionality.of(context))),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Builds high quality rendering mode with jelly masking (MaskingQuality.high).
  ///
  /// Dual-layer rendering with ClipPath for "magic lens" effect.
  Widget _buildHighQualityMode({
    required AlignmentGeometry alignment,
    required double thickness,
    required double velocity,
    IndicatorJelly? jelly,
    required Matrix4 jellyTransform,
    required LiquidShape indicatorShape,
    required double effectiveIndicatorRadius,
    required Color indicatorColor,
    required bool effectiveVisible,
    required bool isResting,
  }) {
    // At rest the pill sits cleanly centered on the selected tab, so the
    // forward/inverse clip boundary falls in empty inter-tab space where
    // Clip.antiAlias produces identical pixels without two offscreen
    // saveLayer passes per frame.
    final clipBehavior =
        isResting ? Clip.antiAlias : Clip.antiAliasWithSaveLayer;
    final textDirection = Directionality.of(context);
    final resolvedAlignment = alignment.resolve(textDirection);
    final resolvedExpansion = widget.indicatorExpansion.resolve(textDirection);
    final nativeLens = _nativeLens;
    final selectedClipper = JellyClipper(
      itemCount: widget.tabCount,
      alignment: resolvedAlignment,
      thickness: thickness,
      expansion: resolvedExpansion,
      transform: jellyTransform,
      jelly: jelly,
      borderRadius: effectiveIndicatorRadius * 2,
      isSuperellipse: indicatorShape.isSuperellipse,
    );
    final selectedContent = Container(
      padding: widget.tabPadding,
      height: widget.barHeight,
      child: widget.selectedTabBuilder(
        context,
        thickness,
        resolvedAlignment,
      ),
    );
    final iconStack = Stack(
      children: [
        // Unselected (inverse clipped — visible OUTSIDE pill).
        // Never a saveLayer here: its bounds are the track, so it would crop
        // anything an item paints past the track (a badge and its halo) for
        // as long as the lens moves. The lens side keeps `clipBehavior`.
        ClipPath(
          clipBehavior: Clip.antiAlias,
          clipper: JellyClipper(
            itemCount: widget.tabCount,
            alignment: resolvedAlignment,
            thickness: thickness,
            expansion: resolvedExpansion,
            transform: jellyTransform,
            jelly: jelly,
            borderRadius: effectiveIndicatorRadius * 2,
            isSuperellipse: indicatorShape.isSuperellipse,
            inverse: true,
          ),
          child: Container(
            padding: widget.tabPadding,
            height: widget.barHeight,
            child: KeyedSubtree(
              key: _unselectedTabsKey,
              child: widget.childUnselected,
            ),
          ),
        ),
        // Selected (forward clipped — visible INSIDE pill). The native lens
        // draws it over the glass instead, below.
        if (nativeLens == null)
          ClipPath(
            clipBehavior: clipBehavior,
            clipper: selectedClipper,
            child: selectedContent,
          ),
      ],
    );

    return SizedBox(
      height: widget.barHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: _wrapWithGlow(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // 1. Glass Background (Blur / Frosted Glass Layer — Cached)
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: AdaptiveGlass.grouped(
                        quality: widget.backgroundQuality ?? widget.quality,
                        platformViewBackdrop: widget.platformViewBackdrop,
                        shape: _barShape,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),

                  // 1.5. Solid Indicator Background (drawn below icons so selected icons are vibrant)
                  AnimatedGlassIndicator(
                    velocity: velocity,
                    jelly: jelly,
                    itemCount: widget.tabCount,
                    alignment: alignment,
                    thickness: thickness,
                    quality: widget.quality,
                    indicatorColor: indicatorColor,
                    isBackgroundIndicator: false,
                    paintBackground: effectiveVisible,
                    paintGlass: false,
                    innerBlur: widget.innerBlur,
                    padding: const EdgeInsets.all(4),
                    expansion: widget.indicatorExpansion,
                    settings: widget.indicatorSettings,
                    shape: indicatorShape,
                    borderRadius: effectiveIndicatorRadius,
                    backgroundKey: widget.platformViewBackdrop
                        ? _iconLayerKey
                        : widget.backgroundKey,
                  ),

                  // 2. Icon Content Layer (Unselected + Selected combined for refraction)
                  //
                  // The RepaintBoundary is only needed when platformViewBackdrop:true so that
                  // toImageSync() can capture bar content for Impeller's captureImage path
                  // (eliminates the opaque-white indicator bug #99 on Platform Views).
                  // For the common case the boundary would create a GPU compositing layer
                  // every frame with no benefit, so we skip it.
                  Positioned.fill(
                    child: widget.platformViewBackdrop
                        ? RepaintBoundary(
                            key: _iconLayerKey,
                            child: iconStack,
                          )
                        : iconStack,
                  ),
                ],
              ),
            ),
          ),

          // 3. Moving Glass Indicator Layer — on top so it refracts
          // the merged icon RepaintBoundary AND the glow beneath it.
          AnimatedGlassIndicator(
            velocity: velocity,
            jelly: jelly,
            itemCount: widget.tabCount,
            alignment: alignment,
            thickness: thickness,
            quality: widget.quality,
            indicatorColor: indicatorColor,
            isBackgroundIndicator: false,
            paintBackground: false,
            paintGlass: true,
            paintInnerShadow: nativeLens == null ? null : false,
            lensOptics: nativeLens,
            padding: const EdgeInsets.all(4),
            expansion:
                widget.indicatorExpansion.resolve(Directionality.of(context)),
            settings: widget.indicatorSettings,
            shape: indicatorShape,
            borderRadius: effectiveIndicatorRadius,
            pinchStrength: widget.indicatorPinchStrength,
            backgroundKey: widget.platformViewBackdrop
                ? _iconLayerKey
                : widget.backgroundKey,
          ),

          // 4. Native lens: the selected content over the glass, warped on
          // its own as UIKit warps `liftedContentWarpWrapper`, then the
          // lens' inner shadow on top of it.
          if (nativeLens != null) ...[
            Positioned(
              left: -_kLensBleed,
              top: -_kLensBleed,
              right: -_kLensBleed,
              bottom: -_kLensBleed,
              child: IgnorePointer(
                child: LensContentWarp(
                  optics: nativeLens,
                  lift: thickness,
                  clipBehavior: clipBehavior,
                  isSuperellipse: indicatorShape.isSuperellipse,
                  backdrop: GlassTheme.brightnessOf(context) == Brightness.dark
                      ? const Color(0xFF2A2A2C)
                      : const Color(0xFFF5F5F7),
                  lensGeometry: (size) {
                    final lens = selectedClipper.lensGeometry(
                      Size(
                        size.width - 2 * _kLensBleed,
                        size.height - 2 * _kLensBleed,
                      ),
                    );
                    return (
                      rrect: lens.rrect.shift(
                        const Offset(_kLensBleed, _kLensBleed),
                      ),
                      transform: Matrix4.translationValues(
                        _kLensBleed,
                        _kLensBleed,
                        0,
                      )
                        ..multiply(lens.transform)
                        ..translateByDouble(-_kLensBleed, -_kLensBleed, 0, 1),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(_kLensBleed),
                    child: selectedContent,
                  ),
                ),
              ),
            ),
            if (thickness > 0.05)
              AnimatedGlassIndicator(
                velocity: velocity,
                jelly: jelly,
                itemCount: widget.tabCount,
                alignment: alignment,
                thickness: thickness,
                quality: widget.quality,
                indicatorColor: indicatorColor,
                isBackgroundIndicator: false,
                paintBackground: false,
                paintGlass: false,
                paintInnerShadow: true,
                padding: const EdgeInsets.all(4),
                expansion: widget.indicatorExpansion
                    .resolve(Directionality.of(context)),
                settings: widget.indicatorSettings,
                shape: indicatorShape,
                borderRadius: effectiveIndicatorRadius,
              ),
          ],
        ],
      ),
    );
  }
}

/// Clips out the interior of a bar shape, leaving only the exterior.
/// Used to prevent bar drop shadows from bleeding under translucent glass.
class _InverseBarClipper extends CustomClipper<Path> {
  const _InverseBarClipper(this.shape);

  final LiquidShape shape;

  @override
  Path getClip(Size size) {
    final rect = Offset.zero & size;
    final shapePath = shape.getOuterPath(rect);
    final outerRect = rect.inflate(50.0);
    final outerPath = Path()..addRect(outerRect);
    return Path.combine(PathOperation.difference, outerPath, shapePath);
  }

  @override
  bool shouldReclip(_InverseBarClipper oldClipper) => oldClipper.shape != shape;
}

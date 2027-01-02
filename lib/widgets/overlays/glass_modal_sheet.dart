import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../src/renderer/liquid_glass_renderer.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../theme/glass_theme.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_style.dart';
import '../../types/glass_surface_style.dart';
import '../../utils/glass_morph_controller.dart';
import '../../utils/liquid_morph_physics.dart';
import '../shared/adaptive_glass.dart';
import '../shared/adaptive_liquid_glass_layer.dart';
import '../shared/inherited_liquid_glass.dart';
import '../../types/interaction_notification.dart';
import '../../src/utils/pointer_claim_notification.dart';
import '../../src/widgets/overlays/glass_morph_anchor.dart';
import '../../src/widgets/overlays/glass_sheet_defaults.dart';
import '../../src/widgets/overlays/modal_theme_capture.dart';
import '../../src/widgets/overlays/overlay_escape_scope.dart';
import '../../src/widgets/surfaces/vertical_bar_title_row.dart';
import '../../constants/glass_defaults.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_isolation_scope.dart';
import '../shared/glass_solid_surface.dart';
import '../surfaces/glass_vertical_bar.dart';

export '../../src/widgets/overlays/glass_morph_anchor.dart'
    show GlassMorphTrigger, GlassMorphAnchor;

part 'shared/glass_modal_sheet_mechanics.dart';
part 'shared/glass_modal_sheet_internal.dart';
part 'shared/glass_modal_sheet_morph.dart';
part 'shared/glass_modal_sheet_state.dart';

/// A high-fidelity, liquid glass modal sheet inspired by iOS 18+ design patterns.
///
/// [GlassModalSheet] provides a fluid, multi-state modal experience (peek, half, full)
/// with advanced glass morphism effects, interactive scaling, and physics-based gestures.
class GlassModalSheet extends StatefulWidget {
  // ===========================================================================
  // Content Properties
  // ===========================================================================

  /// The primary content widget displayed inside the glass sheet.
  final Widget child;

  // ===========================================================================
  // Geometry Properties
  // ===========================================================================

  /// Height in the 'half' state (0.0 - 1.0 fraction or absolute pixels). Default: 0.525.
  ///
  /// Matches native iOS 26 / iOS 27 floating `.medium` sheet height (~52.5% of
  /// full screen height, measured at 458.7 pt on 874 pt Face ID iPhones). Has
  /// no effect on a [GlassSheetDetent.fitted] sheet.
  final double halfSize;

  /// Maximum sheet height in 'full' state.
  ///
  /// - If 0.0 < value <= 1.0: Treated as fraction of screen height.
  /// - If value > 1.0: Treated as absolute pixels.
  /// - If null: Defaults to screen height minus 90px (iOS Page Sheet style).
  ///
  /// A [GlassSheetDetent.fitted] sheet is never taller than this.
  final double? fullSize;

  /// Minimum visible height in the 'peek' state.
  ///
  /// - If 0.0 < value <= 1.0: Treated as a fraction of screen height.
  /// - If value > 1.0: Treated as absolute pixels.
  ///
  /// Default: 90.0 (absolute pixels).
  final double peekSize;

  /// Internal padding for the sheet content.
  final EdgeInsetsGeometry? padding;

  /// Initial state when the sheet is first shown.
  ///
  /// A [GlassSheetDetent.fitted] sheet opens at its fitted height for any
  /// value except [GlassSheetState.hidden].
  final GlassSheetState initialState;

  // ===========================================================================
  // Appearance Properties
  // ===========================================================================

  /// If null, it will be automatically resolved based on the device's
  /// physical geometry (adaptive radius).
  final double? topBorderRadius;

  /// If null, it will be automatically resolved based on the device's
  /// physical geometry (adaptive radius).
  final double? bottomBorderRadius;

  /// Corner radius of the top edges when fully expanded (full).
  final double? fullTopBorderRadius;

  /// Corner radius of the bottom edges when fully expanded (full).
  final double? fullBottomBorderRadius;

  /// Corner radius specifically for the 'peek' state.
  final double? peekTopBorderRadius;

  /// Corner radius specifically for the 'peek' state.
  final double? peekBottomRadius;

  /// Horizontal padding between the sheet and the screen edges.
  ///
  /// The sheet runs edge to edge at its large detent, except in iPhone Duo's
  /// vertical bar strip layout, where natively it keeps its margins there too.
  final double horizontalMargin;

  /// Where the sheet sits across a screen with room beside it, mirroring
  /// SwiftUI's `presentationPlacement(_:)`.
  ///
  /// Applies both in iPhone Duo's vertical bar strip layout and on regular-width
  /// viewports when [sizing] is non-automatic; see [GlassSheetPlacement] and
  /// [GlassSheetSizing].
  final GlassSheetPlacement placement;

  /// Controls how the sheet sizes and positions itself on regular-width
  /// viewports (iPadOS, macOS, and wide desktop windows).
  ///
  /// Mirrors SwiftUI's `.presentationSizing(_:)`. Defaults to
  /// [GlassSheetSizing.automatic], which preserves `1.x` full-width sheet
  /// sizing. Pass [GlassSheetSizing.form], [GlassSheetSizing.page],
  /// [GlassSheetSizing.fitted], or [GlassSheetSizing.fixed] for adaptive
  /// centred cards and width-capped detented sheets on regular viewports.
  final GlassSheetSizing sizing;

  /// Horizontal padding specifically for the 'peek' state.
  /// If null, [horizontalMargin] is used.
  final double? peekHorizontalMargin;

  /// Bottom padding from the screen edge.
  final double bottomMargin;

  /// Bottom padding specifically for the 'peek' state.
  /// If null, [bottomMargin] is used.
  final double? peekBottomMargin;

  /// Fixed width for the 'peek' state.
  /// If provided, the sheet will morph from this width to full width.
  final double? peekWidth;

  /// How the background changes at [fillThreshold]. Defaults to a 200 ms fade.
  final GlassFillTransition fillTransition;

  /// Threshold (0.0 - 1.0) at which the sheet starts turning into a solid color.
  final double fillThreshold;

  /// Glass morphism effect settings (blur, thickness, lighting).
  final LiquidGlassSettings? settings;

  /// Background color used when the sheet is fully expanded and opaque, and
  /// at every detent when [surfaceStyle] is [GlassSurfaceStyle.solid].
  final Color? expandedColor;

  /// [expandedColor] while [GlassTheme.brightnessOf] is dark.
  ///
  /// Picked on every build, so an open sheet follows a light/dark switch.
  /// Falls back to [expandedColor].
  final Color? expandedDarkColor;

  /// Whether the sheet's surface is glass or opaque.
  ///
  /// [GlassSurfaceStyle.glass], the default, is glass that becomes opaque
  /// toward the large detent, as [fillThreshold], [fillTransition] and the
  /// per-state settings describe.
  ///
  /// [GlassSurfaceStyle.solid] is opaque at every detent and at every moment,
  /// including while it is dragged, slides in or out, or resizes to fit its
  /// content. It is filled with [expandedColor], or [expandedDarkColor] in
  /// dark mode. [fillThreshold], [fillTransition], [peekSettings],
  /// [halfSettings] and [fullSettings] do not change the surface, and the
  /// surface shows no touch glow or saturation pulse. Glass controls inside
  /// the sheet still receive [settings]. A solid sheet also publishes
  /// [InheritedGlassSurfaceStyle] with [GlassSurfaceStyle.solid] to its
  /// content. Widgets that read it then behave as they do inside a solid
  /// card: buttons, chips and inputs that leave their own `surfaceStyle`
  /// unset render solid, and list tiles, reorderable lists and disclosure
  /// groups take their solid-card styling.
  ///
  /// A sheet presented with `morphFrom` morphs as a large sheet does: the
  /// droplet starts as glass, and the opaque fill fades in as it grows.
  ///
  /// The sheet's shape, margins and detents do not change.
  final GlassSurfaceStyle surfaceStyle;

  /// Rendering quality (BackdropFilter vs Shader). Defaults to standard.
  final GlassQuality? quality;

  /// When true (typically over an iOS PlatformView), forces the BackdropFilter
  /// fallback render path so premium glass renders cleanly over the
  /// PlatformView instead of as a solid slab. Forwarded to the sheet's
  /// underlying [AdaptiveGlass]. Defaults to false.
  final bool platformViewBackdrop;

  // ===========================================================================
  // Physics & Interaction Properties
  // ===========================================================================

  /// Scale factor applied during interaction for tactile feedback. Default: 1.01.
  final double interactionScale;

  /// Whether to show glow/glare on touch for tactile feedback. Default: true.
  final bool enableInteractionGlow;

  /// Whether to pulse saturation/lighting of the whole sheet on touch. Default: true.
  final bool enableSaturationGlow;

  /// Optional state-specific settings that override the base [settings].
  final LiquidGlassSettings? peekSettings;

  /// The settings applied when the sheet is half open.
  final LiquidGlassSettings? halfSettings;

  /// The settings applied when the sheet is fully open.
  final LiquidGlassSettings? fullSettings;

  /// Liquid stretch multiplier for over-scroll/drag effects. Default: 0.5.
  final double stretch;

  /// Resistance factor when dragging beyond bounds. Default: 0.08.
  final double resistance;

  /// Resistance factor when dragging **below the smallest detent**.
  ///
  /// Defaults to `null`, which uses [resistance]: the sheet rubber-bands below
  /// its lowest stop exactly as before.
  ///
  /// Set it to `0` to stop the drag at the smallest detent. This is meant for
  /// a [GlassSheetMode.persistent] sheet that is always-visible chrome (for
  /// example bottom navigation): with a rubber band the whole sheet can be
  /// pulled under the screen edge.
  ///
  /// Has no effect on a dismissible sheet being swiped away, where the lowest
  /// stop is the hidden state.
  final double? minDetentResistance;

  /// Snap progress threshold (0.0 - 1.0). Default: 0.4.
  final double snapThreshold;

  /// Velocity threshold for flick gestures (pixels/sec). Default: 700.0.
  final double velocityThreshold;

  /// Custom color for the touch interaction glow.
  final Color? glowColor;

  /// Radius of the touch interaction glow. Default: 1.5.
  final double glowRadius;

  /// Whether to prevent sheet scaling when interacting with children. Default: false.
  final bool suppressInteractionOnChildren;

  /// Controller for programmatic sheet control (snap, animate).
  final GlassModalSheetController? controller;

  /// Callback triggered when the sheet snaps to a new state.
  final ValueChanged<GlassSheetState>? onStateChanged;

  /// Interaction mode (dismissible vs persistent).
  final GlassSheetMode mode;

  final Set<GlassSheetDetent>? _detents;

  /// The resting detents this sheet offers. With the default
  /// [surfaceStyle], appearance follows the detent: [GlassSheetDetent.small]
  /// is the peek floor, [GlassSheetDetent.medium] is content-height glass,
  /// [GlassSheetDetent.large] is screen-height opaque. A
  /// [GlassSurfaceStyle.solid] sheet is opaque at every detent.
  ///
  ///   • `{medium}`             → half-only glass (Apple Pay / Sign in with Apple)
  ///   • `{large}`              → full-only opaque, opens straight to full (Maps / Music)
  ///   • `{medium, large}`      → the default two-stop sheet
  ///   • `{small, medium, large}` → adds the maps-style peek floor underneath
  ///   • `{fitted}`             → one stop at the height of [child]
  ///
  /// When omitted, defaults to `{medium, large}` for [GlassSheetSizing.automatic],
  /// `{fitted}` for [GlassSheetSizing.fitted] (in dismissible mode), and
  /// `{large}` for [GlassSheetSizing.form], [GlassSheetSizing.page], and
  /// [GlassSheetSizing.fixed].
  ///
  /// [GlassSheetDetent.fitted] must be the only detent, in
  /// [GlassSheetMode.dismissible]. The sheet follows later changes in the
  /// child's height, up to [fullSize]. The drag handle overlays the top of
  /// the child and sets a minimum height of 44 logical pixels while it shows.
  /// Wrap the child in a [ConstrainedBox] for a larger minimum.
  ///
  /// Must be non-empty. [GlassSheetMode.persistent] keeps its peek floor even
  /// when [GlassSheetDetent.small] is absent — a persistent sheet is defined by
  /// resting somewhere instead of dismissing. Style the small detent with the
  /// `peek*` params ([peekSettings], [peekWidth], …).
  Set<GlassSheetDetent> get detents =>
      _detents ??
      (sizing._isAutomatic
          ? const {GlassSheetDetent.medium, GlassSheetDetent.large}
          : (sizing._isFitted && mode == GlassSheetMode.dismissible
              ? const {GlassSheetDetent.fitted}
              : const {GlassSheetDetent.large}));

  /// Whether a downward drag can dismiss the sheet. When false, a peek-less
  /// sheet rubber-bands at its lowest detent instead of closing on swipe-down
  /// (guarding against an accidental dismiss — the Apple Pay pattern); close
  /// it programmatically via the controller. Default: true.
  final bool dismissible;

  /// Asked before the sheet hides: on a swipe down, a barrier tap, the drag
  /// handle's screen-reader tap, or a controller's
  /// `snapToState(GlassSheetState.hidden)`. Returning false keeps the sheet
  /// at the detent it rests at. [GlassModalSheet.show] answers it from the
  /// route, so a [PopScope] that cannot pop holds the sheet open (and hears
  /// of the attempt) as it holds a page; `Navigator.pop` still closes it.
  final bool Function()? canDismiss;

  // ===========================================================================
  // Drag Indicator Properties
  // ===========================================================================

  /// Whether to show the iOS-style drag handle at the top. Default: true.
  final bool showDragIndicator;

  /// Custom color for the drag handle.
  final Color? dragIndicatorColor;

  /// What screen readers announce for the drag handle, in place of the
  /// English "Drag handle". Pass a localized string.
  final String? dragIndicatorSemanticLabel;

  /// The hint screen readers give for the drag handle, in place of the
  /// English "Swipe down to dismiss". Pass a localized string.
  final String? dragIndicatorSemanticHint;

  /// Width of the drag handle pill in logical pixels.
  ///
  /// If null, follows the active [GlassStyle]: 60 for [GlassStyle.ios27] (the
  /// native iOS 27 grabber) and 36 for [GlassStyle.ios26] and
  /// [GlassStyle.classic].
  final double? dragIndicatorWidth;

  /// Thickness of the drag handle pill in logical pixels.
  ///
  /// If null, follows the active [GlassStyle]: 4 for [GlassStyle.ios27] and 5
  /// for [GlassStyle.ios26] and [GlassStyle.classic].
  final double? dragIndicatorHeight;

  /// Gap between the sheet's top edge and the drag handle pill, in logical
  /// pixels.
  ///
  /// If null, follows the active [GlassStyle]: 6 for [GlassStyle.ios27] and 5
  /// for [GlassStyle.ios26] and [GlassStyle.classic].
  final double? dragIndicatorTopPadding;

  /// Whether to enable a gradient fade effect at the top of the sheet.
  final bool enableTopFade;

  /// The height of the top fade effect in pixels. Default: 40.0.
  final double topFadeHeight;

  /// Whether to maintain high glass vibrancy for content even when the sheet is solid (full state).
  final bool maintainContentGlass;

  /// Custom glass settings for content specifically for the 'full' state.
  final LiquidGlassSettings? fullStateContentSettings;

  /// Creates a new [GlassModalSheet].
  const GlassModalSheet({
    super.key,
    required this.child,
    this.halfSize = 0.525,
    this.fullSize,
    this.initialState = GlassSheetState.half,
    this.topBorderRadius = 38,
    this.bottomBorderRadius,
    this.fullTopBorderRadius = 38,
    this.fullBottomBorderRadius,
    this.horizontalMargin = 8.0,
    this.bottomMargin = 8.0,
    this.fillThreshold = 0.60,
    this.interactionScale = 1.01,
    this.enableInteractionGlow = true,
    this.enableSaturationGlow = true,
    this.peekSettings,
    this.halfSettings,
    this.fullSettings,
    this.stretch = 0.5,
    this.resistance = 0.08,
    this.minDetentResistance,
    this.snapThreshold = 0.4,
    this.velocityThreshold = 700.0,
    this.settings,
    this.quality,
    this.platformViewBackdrop = false,
    this.expandedColor,
    this.expandedDarkColor,
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.controller,
    this.onStateChanged,
    this.mode = GlassSheetMode.dismissible,
    this.peekSize = 90.0,
    this.fillTransition = GlassFillTransition.fade,
    this.showDragIndicator = true,
    this.dragIndicatorColor,
    this.dragIndicatorSemanticLabel,
    this.dragIndicatorSemanticHint,
    this.dragIndicatorWidth,
    this.dragIndicatorHeight,
    this.dragIndicatorTopPadding,
    this.glowColor,
    this.glowRadius = 1.5,
    this.suppressInteractionOnChildren = false,
    this.padding,
    this.enableTopFade = false,
    this.topFadeHeight = 40.0,
    this.maintainContentGlass = true,
    this.fullStateContentSettings,
    Set<GlassSheetDetent>? detents,
    this.dismissible = true,
    this.canDismiss,
    this.peekHorizontalMargin,
    this.peekBottomMargin,
    this.peekWidth,
    this.peekTopBorderRadius,
    this.peekBottomRadius,
    this.placement = GlassSheetPlacement.automatic,
    this.sizing = GlassSheetSizing.automatic,
  })  : _detents = detents,
        assert(
            detents == null || detents.length > 0,
            'GlassModalSheet needs at least one detent — add medium and/or large, '
            'or fitted (small alone is a floor, not a resting height).');

  /// The width a sheet presented from [context] rests at, at [state].
  ///
  /// For a sheet that sizes itself to content measured before it is presented:
  /// measure at this width, or wrapping content gains a row the sheet's height
  /// does not allow for. Pass the [placement] and [horizontalMargin] the sheet
  /// is presented with; at [GlassSheetState.peek], pass its
  /// `peekHorizontalMargin` as [horizontalMargin] where it has one; one with
  /// a `peekWidth` rests at that instead.
  ///
  /// The screen's width less [horizontalMargin] on each side, and at
  /// [GlassSheetState.full] the whole width. In iPhone Duo's vertical bar strip
  /// layout the sheet keeps its margins at every detent, and in a window
  /// 800pt wide or more it is a card no wider than the display's shorter side.
  /// On a half-folded display it is measured in the side it is presented into;
  /// pass [anchorPoint] to match a sheet presented with an explicit fold side.
  static double restingWidthOf(
    BuildContext context, {
    GlassSheetState state = GlassSheetState.half,
    GlassSheetPlacement placement = GlassSheetPlacement.automatic,
    GlassSheetSizing sizing = GlassSheetSizing.automatic,
    double horizontalMargin = 8.0,
    Offset? anchorPoint,
  }) {
    final size = _subScreenFor(context, anchorPoint: anchorPoint)?.size ??
        MediaQuery.sizeOf(context);
    final hasVerticalBar = GlassVerticalBar.maybeOf(context) != null;
    if (!hasVerticalBar) {
      final sizingLayout = _resolveSheetSizing(
        sizing: sizing,
        screenSize: size,
        placement: placement,
        textDirection: Directionality.of(context),
        hasVerticalBar: false,
        isDismissibleMode: true,
        hasBottomOnlyDetents: state != GlassSheetState.full,
      );
      if (sizingLayout.active) {
        return sizingLayout.cardWidth;
      }
      return state == GlassSheetState.full
          ? size.width
          : size.width - 2 * horizontalMargin;
    }
    return size.width -
        _stripSheetInsets(
          screenSize: size,
          regularWidth: VerticalBarTitleRow.regularWidth(context),
          margin: horizontalMargin,
          placement: placement,
          textDirection: Directionality.of(context),
        ).horizontal;
  }

  /// Shows a high-fidelity glass modal sheet.
  ///
  /// The optional [routeSettings] are passed to the underlying dialog route,
  /// allowing [NavigatorObserver]s to identify the sheet by name and arguments.
  /// They are also available through [ModalRoute.of] in [builder].
  ///
  /// ## Foldable displays
  ///
  /// On a half-folded display, the route automatically presents the sheet into
  /// one side of the fold (via [DisplayFeatureSubScreen]) and re-evaluates
  /// display features on every build so opening, folding, or rotating the
  /// device while the sheet is presented updates the sheet's bounds without
  /// losing child state or the [morphFrom] button transition.
  ///
  /// Pass [anchorPoint] to pick a fixed side of the fold (as in `showDialog`),
  /// or [anchorPointBuilder] to compute the anchor point dynamically on every
  /// build from the live [MediaQuery] (for example, switching sides when the
  /// hinge orientation changes).
  ///
  /// ## Morphing from a trigger
  ///
  /// Wrap the trigger in a [GlassMorphTrigger] and hand its [GlassMorphAnchor]
  /// to [morphFrom] to present the sheet with the iOS 26 liquid morph instead
  /// of the default slide-up: the trigger empties, a glass droplet detaches and
  /// inflates as it travels, and lands as the sheet. Dismissing reverses it
  /// back into the trigger. This is the same [GlassMorphController] engine
  /// `GlassMenu` uses — see `docs/LIQUID_MORPH_ENGINE.md`.
  ///
  /// ```dart
  /// GlassMorphTrigger(
  ///   builder: (context, anchor) => GlassButton(
  ///     onTap: () => GlassModalSheet.show(
  ///       context: context,
  ///       morphFrom: anchor,
  ///       builder: (context) => const MySheetBody(),
  ///     ),
  ///     child: const Icon(CupertinoIcons.add),
  ///   ),
  /// )
  /// ```
  ///
  /// The wrapper is what makes the trigger *empty*: nothing in Flutter lets one
  /// widget hide another it doesn't own, and a trigger still painting under the
  /// droplet reads as a duplicated button rather than a morph.
  ///
  /// [morphFromRect] is the escape hatch for a trigger that can't be wrapped —
  /// an explicit global [Rect]. The morph still runs, but since the trigger
  /// stays painted the anchor blob is suppressed and the droplet blooms from
  /// the rect's centre instead of stretching a teardrop out of it. Pass at most
  /// one of [morphFrom] / [morphFromRect].
  ///
  /// Leave both null and the sheet presents exactly as it always has — the
  /// slide transition is untouched. [morphSpeed] tunes the spring profile; the
  /// default [MorphSpeed.normal] is the 375 ms native-parity profile.
  ///
  /// [morphFollowsFingerSideways] lets a morphed sheet being swiped away
  /// follow the finger left and right, as iOS 26 does. Pass false to keep the
  /// swipe-away on the vertical axis: the card only falls and shrinks.
  ///
  /// [sheetAnimationStyle] sets the slide's durations and curves; the slide
  /// otherwise takes 500 ms each way on [Curves.easeOutQuart]. A null
  /// `reverseDuration` takes `duration`, and a null `reverseCurve` takes
  /// `curve`. The morph runs on its own spring and ignores it.
  ///
  /// The morph needs the metaball blend that draws the teardrop neck, so it
  /// falls back to the slide transition when that is unavailable: on Skia/web
  /// (`ImageFilter.isShaderFilterSupported == false`), in
  /// [GlassQuality.minimal], and under [platformViewBackdrop]. Reduce Motion is
  /// honoured by the engine, which swaps in its instant spring so the sheet
  /// resolves straight away instead of travelling.
  ///
  /// Every dismissal morphs back into the trigger. One that leaves the sheet
  /// at rest — barrier tap, back gesture, [GlassModalSheetController] close —
  /// morphs from its resting frame. A swipe morphs from wherever the finger
  /// let go: below the lowest detent the sheet detaches from the bottom edge,
  /// follows the finger on both axes and shrinks uniformly with the *vertical*
  /// travel, and the release hands that exact frame to the morph. A swipe
  /// released short of the dismiss threshold springs back to the detent, at
  /// full size and centred.
  ///
  /// This interactive shrink belongs to the morph, not to the sheet — the same
  /// split iOS draws between its zoom transition and its detents. Present
  /// without [morphFrom] and the sheet keeps its plain slide-away dismissal.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    double halfSize = 0.525,
    double? fullSize,
    GlassSheetState initialState = GlassSheetState.half,
    double fillThreshold = 0.60,
    LiquidGlassSettings? settings,
    Color? expandedColor,
    Color? expandedDarkColor,
    GlassSurfaceStyle surfaceStyle = GlassSurfaceStyle.glass,
    ValueChanged<GlassSheetState>? onStateChanged,
    GlassSheetMode mode = GlassSheetMode.dismissible,
    double peekSize = 90.0,
    GlassQuality? quality,
    bool platformViewBackdrop = false,
    Color? barrierColor,
    bool isDismissible = true,
    bool useRootNavigator = false,
    RouteSettings? routeSettings,
    double interactionScale = 1.01,
    bool enableInteractionGlow = true,
    bool enableSaturationGlow = true,
    LiquidGlassSettings? peekSettings,
    LiquidGlassSettings? halfSettings,
    LiquidGlassSettings? fullSettings,
    double stretch = 0.5,
    GlassModalSheetController? controller,
    GlassFillTransition fillTransition = GlassFillTransition.fade,
    bool showDragIndicator = true,
    Color? dragIndicatorColor,
    String? dragIndicatorSemanticLabel,
    String? dragIndicatorSemanticHint,
    String? barrierLabel,
    double? dragIndicatorWidth,
    double? dragIndicatorHeight,
    double? dragIndicatorTopPadding,
    double? topBorderRadius = 38,
    double? bottomBorderRadius,
    double? fullTopBorderRadius = 38,
    double? fullBottomBorderRadius,
    double horizontalMargin = 8.0,
    double bottomMargin = 8.0,
    double resistance = 0.08,
    double? minDetentResistance,
    double snapThreshold = 0.4,
    double velocityThreshold = 700.0,
    Color? glowColor,
    double glowRadius = 1.5,
    bool suppressInteractionOnChildren = false,
    EdgeInsetsGeometry? padding,
    bool enableTopFade = false,
    double topFadeHeight = 40.0,
    bool maintainContentGlass = true,
    LiquidGlassSettings? fullStateContentSettings,
    Set<GlassSheetDetent>? detents,
    bool dismissible = true,
    double? peekHorizontalMargin,
    double? peekBottomMargin,
    double? peekWidth,
    double? peekTopBorderRadius,
    double? peekBottomRadius,
    GlassSheetPlacement placement = GlassSheetPlacement.automatic,
    GlassSheetSizing sizing = GlassSheetSizing.automatic,
    GlassMorphAnchor? morphFrom,
    Rect? morphFromRect,
    MorphSpeed morphSpeed = MorphSpeed.normal,
    bool morphFollowsFingerSideways = true,
    AnimationStyle? sheetAnimationStyle,
    Offset? anchorPoint,
    Offset? Function(BuildContext context)? anchorPointBuilder,
  }) {
    final effectiveDetents = detents ??
        (sizing._isAutomatic
            ? const {GlassSheetDetent.medium, GlassSheetDetent.large}
            : (sizing._isFitted && mode == GlassSheetMode.dismissible
                ? const {GlassSheetDetent.fitted}
                : const {GlassSheetDetent.large}));
    assert(anchorPoint == null || anchorPointBuilder == null,
        'Pass either anchorPoint or anchorPointBuilder — not both.');
    assert(
        !effectiveDetents.contains(GlassSheetDetent.fitted) ||
            SheetGeometry.resolveFitsContent(
                detents: effectiveDetents, mode: mode),
        _fittedDetentMessage);
    assert(
        morphFrom == null || morphFromRect == null,
        'Pass either morphFrom (the GlassMorphAnchor from a GlassMorphTrigger) '
        'or morphFromRect (an explicit global rect) — not both.');
    assert(
        effectiveDetents.isNotEmpty,
        'GlassModalSheet.show() needs at least one detent — add medium '
        'and/or large, or fitted (small alone is a floor, not a resting '
        'height).');
    assert(() {
      if (mode == GlassSheetMode.persistent &&
          barrierColor == const Color(0x00000000)) {
        debugPrint(
          '[GlassModalSheet] WARNING: show() with persistent mode and '
          'transparent barrier does NOT provide true hit-through interaction. '
          'Use GlassModalSheetScaffold directly for maps-style hit-through UI.',
        );
      }
      return true;
    }());

    // Fall back to an offered detent if the caller asked to open on one
    // that isn't in the set (the assert guarantees the set is non-empty).
    final resolvedInitialState = SheetGeometry.resolveInitialState(
      initialState,
      detents: effectiveDetents,
      mode: mode,
    );

    final effectiveController = controller ?? GlassModalSheetController();
    bool isClosing = false;

    // Resolved once, before the route is pushed: the trigger's rect has to be
    // read while the trigger is still laid out, and the render capabilities
    // decide which transition the route is built with in the first place.
    final morphTriggerRect = _resolveMorphTriggerRect(morphFrom, morphFromRect);
    final morphing = morphTriggerRect != null &&
        _supportsMorph(
          context,
          quality: quality,
          platformViewBackdrop: platformViewBackdrop,
        );

    // The morph owns its own spring clock; the route duration only has to be
    // long enough to keep the page mounted (and the barrier fading) for as long
    // as the morph runs — most visibly on the way out, where the route reverse
    // is the window the closing morph plays in.
    const slideDuration = Duration(milliseconds: 500);
    final transitionDuration = morphing
        ? _morphRouteDuration(morphSpeed)
        : sheetAnimationStyle?.duration ?? slideDuration;
    final reverseTransitionDuration = morphing
        ? transitionDuration
        : sheetAnimationStyle?.reverseDuration ??
            sheetAnimationStyle?.duration ??
            slideDuration;

    // Capture only subtree-local GlassTheme/CupertinoTheme overrides below the
    // target Navigator so app-level themes stay live on brightness changes.
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    final capturedThemes = CapturedModalThemes.capture(
      from: context,
      to: navigator.context,
    );
    final capturedStyle = GlassThemeHelpers.resolveStyle(context);
    final capturedDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final effectiveBarrierColor = barrierColor ??
        (capturedStyle == GlassStyle.classic
            ? GlassDefaults.barrierColor
            : (capturedDark
                ? const Color(0x6D000000)
                : const Color(0x2B000000)));

    // Named before it is pushed so its transition can ask it for the one
    // slide curve it keeps for its whole life.
    late final _GlassModalSheetRoute<T> route;
    route = _GlassModalSheetRoute<T>(
      dynamicAnchorPoint: anchorPoint,
      anchorPointBuilder: anchorPointBuilder,
      barrierDismissible: isDismissible,
      barrierLabel: barrierLabel ??
          Localizations.of<CupertinoLocalizations>(
            context,
            CupertinoLocalizations,
          )?.modalBarrierDismissLabel ??
          'Dismiss',
      barrierColor: morphing
          // When morphing, the presenter drives the scrim itself via the liquid
          // spring so it stays in lockstep with the blob. A route-level barrier
          // would fade linearly on an independent clock, creating the "two
          // separate things" visual that GlassMenu avoids by having no route
          // barrier at all. Pass transparent here so the route's built-in
          // linear fade does not run alongside the spring-driven scrim.
          ? const Color(0x00000000)
          : effectiveBarrierColor,
      settings: routeSettings,
      transitionDuration: transitionDuration,
      reverseTransitionDuration: reverseTransitionDuration,
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        // Morphing: the droplet IS the transition. Mapping the engine onto this
        // linear route animation would flatten the J-curve and the underdamped
        // catch, so the page passes straight through.
        if (morphing) return child;
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
              .animate(
            route.slideCurve(
              animation,
              curve: sheetAnimationStyle?.curve ?? Curves.easeOutQuart,
              reverseCurve: sheetAnimationStyle?.reverseCurve,
            ),
          ),
          child: child,
        );
      },
      sheetPageBuilder: (context, animation, secondaryAnimation) {
        final scaffold = GlassModalSheetScaffold(
          controller: effectiveController,
          halfSize: halfSize,
          fullSize: fullSize,
          initialState: resolvedInitialState,
          fillThreshold: fillThreshold,
          settings: settings,
          expandedColor: expandedColor,
          expandedDarkColor: expandedDarkColor,
          surfaceStyle: surfaceStyle,
          mode: mode,
          peekSize: peekSize,
          quality: quality,
          platformViewBackdrop: platformViewBackdrop,
          interactionScale: interactionScale,
          enableInteractionGlow: enableInteractionGlow,
          enableSaturationGlow: enableSaturationGlow,
          peekSettings: peekSettings,
          halfSettings: halfSettings,
          fullSettings: fullSettings,
          stretch: stretch,
          fillTransition: fillTransition,
          showDragIndicator: showDragIndicator,
          dragIndicatorColor: dragIndicatorColor,
          dragIndicatorSemanticLabel: dragIndicatorSemanticLabel,
          dragIndicatorSemanticHint: dragIndicatorSemanticHint,
          dragIndicatorWidth: dragIndicatorWidth,
          dragIndicatorHeight: dragIndicatorHeight,
          dragIndicatorTopPadding: dragIndicatorTopPadding,
          topBorderRadius: topBorderRadius,
          bottomBorderRadius: bottomBorderRadius,
          fullTopBorderRadius: fullTopBorderRadius,
          fullBottomBorderRadius: fullBottomBorderRadius,
          horizontalMargin: horizontalMargin,
          bottomMargin: bottomMargin,
          resistance: resistance,
          minDetentResistance: minDetentResistance,
          snapThreshold: snapThreshold,
          velocityThreshold: velocityThreshold,
          glowColor: glowColor,
          glowRadius: glowRadius,
          suppressInteractionOnChildren: suppressInteractionOnChildren,
          padding: padding,
          enableTopFade: enableTopFade,
          topFadeHeight: topFadeHeight,
          maintainContentGlass: maintainContentGlass,
          fullStateContentSettings: fullStateContentSettings,
          detents: effectiveDetents,
          dismissible: dismissible,
          // A sheet is the route's page, so it asks the route before it
          // goes, as Navigator.maybePop does: a PopScope that cannot pop
          // keeps it, and its onPopInvokedWithResult hears of the attempt.
          canDismiss: () {
            if (route.popDisposition != RoutePopDisposition.doNotPop) {
              return true;
            }
            route.onPopInvokedWithResult(false, null);
            return false;
          },
          barrierDismissible: isDismissible,
          peekHorizontalMargin: peekHorizontalMargin,
          peekBottomMargin: peekBottomMargin,
          peekWidth: peekWidth,
          peekTopBorderRadius: peekTopBorderRadius,
          peekBottomRadius: peekBottomRadius,
          placement: placement,
          sizing: sizing,
          onStateChanged: (state) {
            onStateChanged?.call(state);
            if (state == GlassSheetState.hidden && !isClosing) {
              if (!route.isActive) return;
              isClosing = true;
              if (route.isCurrent) {
                route.navigator?.pop();
              } else {
                route.navigator?.removeRoute(route);
              }
            }
          },
          body: const SizedBox.shrink(),
          sheet: Builder(builder: builder),
        );

        if (!morphing) return capturedThemes.wrap(scaffold);

        return capturedThemes.wrap(
          GlassSheetMorphPresenter(
            routeAnimation: animation,
            triggerRect: morphTriggerRect,
            anchor: morphFrom,
            speed: morphSpeed,
            followsFingerSideways: morphFollowsFingerSideways,
            restingState: resolvedInitialState,
            controller: effectiveController,
            // Built from the same inputs as the sheet's own _buildGeometry, so
            // the droplet aims at the detent the sheet will actually rest at.
            geometry: SheetGeometry(
              mode: mode,
              halfSize: halfSize,
              fullSize: fullSize ?? _stripFullSize(context),
              peekSize: peekSize,
              enablePeek: SheetGeometry.resolvePeek(
                detents: effectiveDetents,
                mode: mode,
              ),
              enableHalf: SheetGeometry.resolveHalf(detents: effectiveDetents),
              enableFull: SheetGeometry.resolveFull(detents: effectiveDetents),
              dismissible: dismissible,
              fitsContent: SheetGeometry.resolveFitsContent(
                detents: effectiveDetents,
                mode: mode,
              ),
            ),
            horizontalMargin: horizontalMargin,
            bottomMargin: bottomMargin,
            topBorderRadius: topBorderRadius,
            fullTopBorderRadius: fullTopBorderRadius,
            bottomBorderRadius: bottomBorderRadius,
            fullBottomBorderRadius: fullBottomBorderRadius,
            settings: settings,
            peekSettings: peekSettings,
            halfSettings: halfSettings,
            fullSettings: fullSettings,
            expandedColor: expandedColor,
            expandedDarkColor: expandedDarkColor,
            surfaceStyle: surfaceStyle,
            quality: quality,
            peekHorizontalMargin: peekHorizontalMargin,
            peekBottomMargin: peekBottomMargin,
            peekWidth: peekWidth,
            peekTopBorderRadius: peekTopBorderRadius,
            peekBottomRadius: peekBottomRadius,
            platformViewBackdrop: platformViewBackdrop,
            // The route-level barrier is transparent above; the presenter drives
            // the scrim itself via the liquid spring for single-unified-motion.
            barrierColor: effectiveBarrierColor,
            placement: placement,
            sizing: sizing,
            child: scaffold,
          ),
        );
      },
    );
    return navigator.push<T>(route);
  }

  /// Resolves the trigger's global rect from whichever of [morphFrom] /
  /// [morphFromRect] the caller supplied, or null when neither was given.
  ///
  /// An anchor whose trigger isn't laid out is a caller mistake, so it asserts
  /// in debug; in release it degrades to the slide transition rather than
  /// morphing out of a rect that doesn't exist.
  static Rect? _resolveMorphTriggerRect(
    GlassMorphAnchor? morphFrom,
    Rect? morphFromRect,
  ) =>
      resolveMorphTriggerRect(
        morphFrom,
        morphFromRect,
        callerName: 'GlassModalSheet.show',
      );

  /// Whether the current render path can draw the morph.
  ///
  /// The teardrop neck is an Impeller-only SDF metaball blend, and a degraded
  /// morph — two glass shapes with no bridge between them — reads worse than
  /// the slide it replaces. So anything that suppresses blending falls back
  /// wholesale: Skia/web, [GlassQuality.minimal], and the BackdropFilter path
  /// forced by [platformViewBackdrop] (both of which skip the
  /// [LiquidGlassBlendGroup] entirely — see #214).
  static bool _supportsMorph(
    BuildContext context, {
    required GlassQuality? quality,
    required bool platformViewBackdrop,
  }) {
    if (platformViewBackdrop) return false;
    final resolved = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: quality,
      fallback: GlassQuality.premium,
    );
    if (resolved == GlassQuality.minimal) return false;
    return debugMorphSupportsBlending ?? ImageFilter.isShaderFilterSupported;
  }

  /// Test-only override for the Impeller probe in [_supportsMorph].
  ///
  /// A headless test run reports `ImageFilter.isShaderFilterSupported == false`
  /// — correctly, since there is no Impeller — which makes the morph path
  /// unreachable from a widget test and would leave the route wiring untested.
  /// Set this to `true` to exercise it, and back to `null` in a `tearDown`.
  ///
  /// It stands in for the render-capability probe only; [platformViewBackdrop]
  /// and [GlassQuality.minimal] still disable the morph, so those fallbacks
  /// stay honest under the override.
  @visibleForTesting
  static bool? debugMorphSupportsBlending;

  /// The large detent's height in iPhone Duo's vertical bar strip layout, or
  /// null elsewhere, where [fullSize]'s default applies.
  ///
  /// The status bar is in the strip there, so natively a sheet rises to 8pt
  /// from the top of the screen instead of stopping short of the status bar.
  static double? _stripFullSize(BuildContext context) =>
      GlassVerticalBar.maybeOf(context) == null
          ? null
          : MediaQuery.sizeOf(context).height - _kStripSheetTop;

  /// Route transition duration that covers a morph at [speed].
  ///
  /// Sized to the droplet's journey — the moment it is caught by the trigger —
  /// and no longer. The route's modal barrier swallows every touch while it is
  /// mounted, so holding it open for the spring's full settle would leave the
  /// trigger visibly back but dead to the touch for a few hundred milliseconds.
  /// `GlassMenu` drops its own barrier 30 % into the close for the same reason.
  ///
  /// The tail of the bounce is not lost: [GlassMorphTrigger] continues the
  /// spring on its own ticker once the droplet is handed back, so it keeps
  /// easing home after this route is gone.
  ///
  /// Measured against the calibrated iOS 27 profiles in [GlassMorphController],
  /// with headroom:
  ///
  /// | speed   | droplet caught | route |
  /// |---------|----------------|-------|
  /// | slow    | ~437 ms        | 480   |
  /// | normal  | ~284 ms        | 380   |
  /// | fast    | ~210 ms        | 300   |
  /// | instant | ~145 ms        | 210   |
  static Duration _morphRouteDuration(MorphSpeed speed) {
    switch (speed) {
      case MorphSpeed.slow:
        return const Duration(milliseconds: 480);
      case MorphSpeed.normal:
        return const Duration(milliseconds: 380);
      case MorphSpeed.fast:
        return const Duration(milliseconds: 300);
      case MorphSpeed.instant:
        return const Duration(milliseconds: 210);
    }
  }

  /// The side of a half-folded display a sheet presented from [context]
  /// goes to, or null where nothing divides the screen.
  ///
  /// Picked as [DisplayFeatureSubScreen] picks it for a dialog: the side
  /// nearest [anchorPoint], or nearest the top-leading corner when
  /// [anchorPoint] is null.
  static Rect? _subScreenFor(BuildContext context, {Offset? anchorPoint}) {
    final mediaQuery = MediaQuery.of(context);
    final screen = Offset.zero & mediaQuery.size;
    final sides = DisplayFeatureSubScreen.subScreensInBounds(
      screen,
      DisplayFeatureSubScreen.avoidBounds(mediaQuery),
    ).toList();
    if (sides.length < 2) return null;
    final target = anchorPoint ??
        (Directionality.of(context) == TextDirection.rtl
            ? screen.topRight
            : screen.topLeft);
    double distance(Rect side) => (Offset(
                target.dx.clamp(side.left, side.right),
                target.dy.clamp(side.top, side.bottom)) -
            target)
        .distance;
    return sides.reduce((a, b) => distance(b) < distance(a) ? b : a);
  }

  @override
  State<GlassModalSheet> createState() => _GlassModalSheetState();
}

/// The side of a half-folded display a sheet is presented into, and the
/// screen it is a side of.
///
/// Kept mounted even when [rect] is `null` (flat display) so folding or
/// unfolding while a sheet is open preserves child widget state.
class _SheetSubScreen extends InheritedWidget {
  const _SheetSubScreen({
    required this.rect,
    required this.screenSize,
    required super.child,
  });

  final Rect? rect;
  final Size screenSize;

  static _SheetSubScreen? maybeOf(BuildContext context) {
    final sub = context.dependOnInheritedWidgetOfExactType<_SheetSubScreen>();
    return sub?.rect != null ? sub : null;
  }

  @override
  bool updateShouldNotify(_SheetSubScreen oldWidget) =>
      rect != oldWidget.rect || screenSize != oldWidget.screenSize;
}

/// The dialog route [GlassModalSheet.show] pushes: a [RawDialogRoute] whose
/// reverse duration can differ from its forward one, as a modal bottom
/// sheet's can, and whose [DisplayFeatureSubScreen] tracks live display
/// feature and [anchorPointBuilder] updates on every build.
class _GlassModalSheetRoute<T> extends RawDialogRoute<T> {
  _GlassModalSheetRoute({
    required RoutePageBuilder sheetPageBuilder,
    required this.reverseTransitionDuration,
    this.dynamicAnchorPoint,
    this.anchorPointBuilder,
    super.barrierDismissible,
    super.barrierColor,
    super.barrierLabel,
    super.transitionDuration,
    super.transitionBuilder,
    super.settings,
  })  : _pageBuilder = sheetPageBuilder,
        super(pageBuilder: sheetPageBuilder);

  final RoutePageBuilder _pageBuilder;
  final Offset? dynamicAnchorPoint;
  final Offset? Function(BuildContext context)? anchorPointBuilder;

  @override
  final Duration reverseTransitionDuration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final mediaQuery = MediaQuery.of(context);
    final anchor = anchorPointBuilder?.call(context) ?? dynamicAnchorPoint;
    final subScreen = GlassModalSheet._subScreenFor(
      context,
      anchorPoint: anchor,
    );
    final subMediaQuery = subScreen == null
        ? mediaQuery
        : mediaQuery
            .removeDisplayFeatures(subScreen)
            .copyWith(size: subScreen.size);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: DisplayFeatureSubScreen(
        anchorPoint: subScreen?.center ?? anchor,
        child: MediaQuery(
          data: subMediaQuery,
          child: _SheetSubScreen(
            rect: subScreen,
            screenSize: mediaQuery.size,
            child: Builder(
              builder: (subContext) =>
                  _pageBuilder(subContext, animation, secondaryAnimation),
            ),
          ),
        ),
      ),
    );
  }

  CurvedAnimation? _slideCurve;

  /// The slide transition's curve over [parent], the route's own animation.
  ///
  /// Made on the first build of the transition and kept, so a rebuild of
  /// the transition does not create a new [CurvedAnimation] that nothing
  /// disposes. Disposed with the route.
  CurvedAnimation slideCurve(
    Animation<double> parent, {
    required Curve curve,
    Curve? reverseCurve,
  }) =>
      _slideCurve ??= CurvedAnimation(
        parent: parent,
        curve: curve,
        reverseCurve: reverseCurve,
      );

  @override
  void dispose() {
    _slideCurve?.dispose();
    super.dispose();
  }
}

/// The colour of the sheet's opaque fill: [expandedDarkColor] in dark mode,
/// else [expandedColor], else the default for the brightness and style.
///
/// Shared by the sheet and the morph droplet, so both land on one colour.
Color _sheetFillColor(
  BuildContext context, {
  required Color? expandedColor,
  required Color? expandedDarkColor,
}) {
  final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
  final style = GlassThemeHelpers.resolveStyle(context);
  return (isDark ? expandedDarkColor : null) ??
      expandedColor ??
      (isDark
          // 0xFF1C1C1E is systemGray6 in dark mode.
          ? const Color(0xFF1C1C1E)
          : (style == GlassStyle.classic
              ? CupertinoColors.white
              : const Color(0xFFF2F2F7)));
}

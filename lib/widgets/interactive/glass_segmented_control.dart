import 'package:flutter/cupertino.dart';

import '../../constants/glass_defaults.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/types/glass_interaction_behavior.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../types/glass_quality.dart';
import '../../utils/indicator_jelly.dart';
import '../../utils/indicator_lens.dart';
import '../../types/glass_style.dart';
import '../shared/adaptive_liquid_glass_layer.dart';
import '../surfaces/shared/tab_bar_types.dart' show MaskingQuality;
import '../surfaces/glass_tab_bar.dart'
    show
        DividerSettings,
        GlassSegment,
        SegmentDragBehavior,
        SegmentSelectionAlignment;
import '../../src/widgets/interactive/scrollable_segment_content.dart';
import '../../src/widgets/interactive/segmented_control_internal.dart';

/// A glass morphism segmented control following Apple's design patterns.
///
/// [GlassSegmentedControl] provides a sophisticated segmented control with
/// an animated glass indicator, jelly physics, and smooth transitions between
/// segments. It matches iOS's UISegmentedControl appearance and behavior.
///
/// ## Key Features
///
/// - **Animated Glass Indicator**: Smoothly animates between segments
/// - **Jelly Physics**: Organic squash and stretch effects during movement
/// - **Drag Support**: Swipe between segments with velocity-based snapping
/// - **Sharp Text**: Selected text stays sharp above the glass
/// - **Flexible Sizing**: Automatically sizes segments evenly
/// - **Customizable Appearance**: Full control over colors, sizes, and effects
///
/// ## ⚠️ Do Not Wrap in a Refractive GlassContainer or GlassContainer.card
///
/// Placing this widget inside a default `glass` [GlassContainer] or
/// [GlassContainer.card] is an anti-pattern that causes two problems:
///
/// 1. **Visual degradation** — the glass container sets `avoidsRefraction: true`
///    on its children, causing the indicator's glass refraction to fall back
///    to a non-refracting path.
/// 2. **Jelly-physics clipping** — with `useOwnLayer: true` on the container,
///    the container's own-layer clip cuts the indicator's jelly overshoot
///    during drag animations.
///
/// Exception: inside a `surfaceStyle: GlassSurfaceStyle.solid` card or
/// `GlassGroupedSection` there is no glass layer and `avoidsRefraction` is not
/// set, so placing [GlassSegmentedControl] inside a `solid` card works normally.
///
/// The track background is already handled by [backgroundColor] — no outer
/// container is needed. For a standalone glass layer, use [useOwnLayer] on
/// this widget directly.
///

/// ## Usage
///
/// ### Basic Usage
/// ```dart
/// int selectedIndex = 0;
///
/// GlassSegmentedControl(
///   segments: const [
///     GlassSegment(label: 'Daily'),
///     GlassSegment(label: 'Weekly'),
///     GlassSegment(label: 'Monthly'),
///   ],
///   selectedIndex: selectedIndex,
///   onSegmentSelected: (index) {
///     setState(() => selectedIndex = index);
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
///       GlassSegmentedControl(
///         segments: const [
///           GlassSegment(label: 'One'),
///           GlassSegment(label: 'Two'),
///           GlassSegment(label: 'Three'),
///         ],
///         selectedIndex: _selectedIndex,
///         onSegmentSelected: (index) {
///           setState(() => _selectedIndex = index);
///         },
///       ),
///     ],
///   ),
/// )
/// ```
///
/// ### Standalone Mode
/// ```dart
/// GlassSegmentedControl(
///   segments: const [
///     GlassSegment(label: 'Option A'),
///     GlassSegment(label: 'Option B'),
///   ],
///   selectedIndex: _selectedIndex,
///   onSegmentSelected: (index) {
///     setState(() => _selectedIndex = index);
///   },
///   useOwnLayer: true,
///   settings: LiquidGlassSettings(
///     thickness: 30,
///     blur: 3,
///   ),
/// )
/// ```
///
/// ### Icons and labels
/// ```dart
/// GlassSegmentedControl(
///   segments: const [
///     GlassSegment(icon: Icon(Icons.photo),     label: 'Photos'),
///     GlassSegment(icon: Icon(Icons.videocam),  label: 'Videos'),
///     GlassSegment(icon: Icon(Icons.music_note),label: 'Music'),
///   ],
///   selectedIndex: _selectedIndex,
///   onSegmentSelected: (index) =>
///       setState(() => _selectedIndex = index),
///   height: 56,
/// )
/// ```
///
/// ### Custom Styling
/// ```dart
/// GlassSegmentedControl(
///   segments: const [
///     GlassSegment(label: 'Small'),
///     GlassSegment(label: 'Medium'),
///     GlassSegment(label: 'Large'),
///   ],
///   selectedIndex: _selectedIndex,
///   onSegmentSelected: (index) =>
///       setState(() => _selectedIndex = index),
///   height: 36,
///   borderRadius: 18,
///   selectedTextStyle: TextStyle(
///     fontSize: 14,
///     fontWeight: FontWeight.w600,
///     color: CupertinoColors.white,
///   ),
///   unselectedTextStyle: TextStyle(
///     fontSize: 14,
///     fontWeight: FontWeight.w500,
///     color: CupertinoColors.white.withOpacity(0.6),
///   ),
/// )
/// ```
///
/// ### Vertical icon control
/// ```dart
/// GlassSegmentedControl(
///   direction: Axis.vertical,
///   height: 44, // cross-axis width in vertical mode
///   segmentExtent: 52,
///   segments: const [
///     GlassSegment(
///       icon: Icon(CupertinoIcons.square_grid_2x2),
///       semanticLabel: 'Canvas',
///     ),
///     GlassSegment(
///       icon: Icon(CupertinoIcons.circle_grid_hex),
///       semanticLabel: 'Flow',
///     ),
///   ],
///   selectedIndex: selectedIndex,
///   onSegmentSelected: onSelected,
/// )
/// ```
class GlassSegmentedControl extends StatefulWidget {
  /// Sentinel value for [selectedIndex] indicating that no segment is
  /// currently selected.
  ///
  /// Passing `selectedIndex: GlassSegmentedControl.noSelection` (`-1`) renders
  /// the capsule track with all segments in their unselected style and no
  /// active selection pill. Tapping any enabled segment — including index `0` —
  /// invokes [onSegmentSelected] with that segment's index.
  static const int noSelection = -1;

  /// Creates a fixed-extent glass segmented control (iOS UISegmentedControl).
  ///
  /// All segments are equal-width. For a scrollable variant that mimics
  /// [GlassTabBar]`(isScrollable: true)`, use [GlassSegmentedControl.scrollable].
  const GlassSegmentedControl({
    required this.segments,
    required this.selectedIndex,
    required this.onSegmentSelected,
    super.key,
    this.height = GlassDefaults.heightControl,
    this.borderRadius = GlassDefaults.capsuleRadius,
    this.indicatorBorderRadius,
    this.padding = const EdgeInsets.all(2),
    this.selectedTextStyle,
    this.unselectedTextStyle,
    this.activeSelectedColor,
    this.backgroundColor,
    this.indicatorColor,
    this.indicatorSettings,
    this.indicatorPinchStrength = 0.4,
    this.indicatorJelly,
    this.indicatorLens,
    this.indicatorExpansion =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.backgroundKey,
    this.scrollController,
    this.selectionAlignment = SegmentSelectionAlignment.minimal,
    this.regridDuration = Duration.zero,
    this.dragBehavior = SegmentDragBehavior.selectIndicator,
    this.direction = Axis.horizontal,
    this.segmentExtent,
    // ── iOS 26 interaction ──────────────────────────────────────────────────
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.glowColor,
    this.glowRadius = 1.5,
    // Scrollable-mode fields — unused in fixed mode.
    this.isScrollable = false,
    this.iconSize = 24.0,
    this.labelPadding = const EdgeInsets.symmetric(horizontal: 16),
    this.selectedIconColor,
    this.unselectedIconColor,
    this.maskingQuality = MaskingQuality.high,
    this.dividerSettings,
    this.indicatorShadow,
    this.enabled = true,
  })  : assert(
          segments.length >= 2,
          'GlassSegmentedControl requires at least 2 segments',
        ),
        assert(
          segments.length <= 6,
          'GlassSegmentedControl works best with 2–5 segments. '
          'For 6+ items use GlassSegmentedControl.scrollable().',
        ),
        assert(
          selectedIndex >= noSelection && selectedIndex < segments.length,
          'selectedIndex must be GlassSegmentedControl.noSelection (-1) or '
          'within bounds of segments list',
        );

  /// Creates a scrollable glass segmented control that 100% mimics
  /// [GlassTabBar]`(isScrollable: true)` from the original API.
  ///
  /// Use this when you have many segments (typically 6+) that won’t fit in
  /// the available width. Segments have natural widths and scroll horizontally.
  ///
  /// ```dart
  /// GlassSegmentedControl.scrollable(
  ///   segments: [
  ///     GlassSegment(label: 'All'),
  ///     GlassSegment(label: 'Photos', icon: Icon(Icons.photo)),
  ///     GlassSegment(label: 'Videos'),
  ///     GlassSegment(label: 'Music'),
  ///     GlassSegment(label: 'Files'),
  ///   ],
  ///   selectedIndex: _selectedIndex,
  ///   onSegmentSelected: (i) => setState(() => _selectedIndex = i),
  /// )
  /// ```
  const GlassSegmentedControl.scrollable({
    required this.segments,
    required this.selectedIndex,
    required this.onSegmentSelected,
    super.key,
    this.height = 44.0,
    this.borderRadius = GlassDefaults.capsuleRadius,
    this.indicatorBorderRadius,
    this.padding = const EdgeInsets.all(2),
    this.selectedTextStyle,
    this.unselectedTextStyle,
    this.activeSelectedColor,
    this.backgroundColor,
    this.indicatorColor,
    this.indicatorSettings,
    this.indicatorPinchStrength = 0.4,
    this.indicatorLens,
    this.indicatorExpansion =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.backgroundKey,
    // Scrollable-specific params
    this.scrollController,
    this.selectionAlignment = SegmentSelectionAlignment.minimal,
    this.regridDuration = Duration.zero,
    this.dragBehavior = SegmentDragBehavior.selectIndicator,
    this.iconSize = 24.0,
    this.labelPadding = const EdgeInsets.symmetric(horizontal: 16),
    this.selectedIconColor,
    this.unselectedIconColor,
    this.maskingQuality = MaskingQuality.high,
    this.dividerSettings,
    this.indicatorShadow,
    this.enabled = true,
  })  : isScrollable = true,
        indicatorJelly = null,
        direction = Axis.horizontal,
        segmentExtent = null,
        interactionBehavior = GlassInteractionBehavior.full,
        glowColor = null,
        glowRadius = 1.5,
        assert(segments.length >= 1,
            'GlassSegmentedControl.scrollable requires at least 1 segment'),
        assert(
          selectedIndex >= noSelection && selectedIndex < segments.length,
          'selectedIndex must be GlassSegmentedControl.noSelection (-1) or '
          'within bounds of segments list',
        );

  // ===========================================================================
  // Segment Configuration
  // ===========================================================================

  /// List of segments to display.
  ///
  /// Each [GlassSegment] may have a [GlassSegment.label], a [GlassSegment.icon], or both.
  /// In fixed mode (default), all segments are equal-width. In scrollable mode
  /// segments have natural widths and scroll horizontally.
  ///
  /// Minimum 2 segments required (fixed mode), 1 segment (scrollable mode).
  final List<GlassSegment> segments;

  /// Whether this control scrolls horizontally.
  ///
  /// When `false` (default), uses equal-width segments with [SegmentedControlContent].
  /// When `true`, uses [ScrollableSegmentContent] with natural widths — identical to
  /// [GlassTabBar]`(isScrollable: true)` from the original API.
  final bool isScrollable;

  /// Index of the currently selected segment, or [noSelection] (`-1`) when no
  /// segment is selected.
  ///
  /// Must be [noSelection] (`-1`) or between `0` and `segments.length - 1`.
  final int selectedIndex;

  /// Called when a segment is selected.
  ///
  /// Provides the index of the newly selected segment.
  ///
  /// > **Note (iOS-style behaviour):** This callback may fire during a
  /// > *cancelled* gesture if the drag indicator travelled far enough to
  /// > snap to a different segment before the cancel arrived. This matches
  /// > `UISegmentedControl` semantics. If you need strict tap-only selection,
  /// > compare the received index against `selectedIndex` before acting.
  final ValueChanged<int> onSegmentSelected;

  /// The axis along which fixed-mode segments are laid out.
  ///
  /// Scrollable controls remain horizontal.
  final Axis direction;

  /// Main-axis size of each segment in vertical mode.
  ///
  /// Defaults to [height], producing square segments.
  final double? segmentExtent;

  // ===========================================================================
  // Layout Properties
  // ===========================================================================

  /// Height of the segmented control.
  ///
  /// In vertical mode this is the control's cross-axis width. The total height
  /// is ([segmentExtent] ?? [height]) × the number of segments.
  ///
  /// Defaults to 32 (matching iOS UISegmentedControl).
  final double height;

  /// Border radius of the segmented control.
  ///
  /// Defaults to `9999.0` — a capsule that matches the iOS 26 UISegmentedControl
  /// appearance regardless of bar height. Set to a finite value (e.g. 16) to
  /// produce rounded-rectangle corners.
  final double borderRadius;

  /// Optional override for the active indicator's corner radius.
  ///
  /// The radius is resolved in priority order:
  /// 1. **Manual override** (this value) — always wins.
  /// 2. **Capsule guard** — if [borderRadius] ≥ 9999.0 the indicator also
  ///    receives 9999.0, keeping the glass shader in true-capsule mode even
  ///    during jelly-bloom expansion where the pill canvas grows beyond its
  ///    rest size.
  /// 3. **Concentric math** — otherwise `(borderRadius − 2).clamp(0, 9999)`
  ///    so the indicator arcs nest concentrically inside the container.
  final double? indicatorBorderRadius;

  /// Padding around the indicator inside the background.
  ///
  /// Defaults to 2 pixels on all sides.
  final EdgeInsetsGeometry padding;

  // ===========================================================================
  // Style Properties
  // ===========================================================================

  /// Text style for the selected segment.
  ///
  /// If null, uses default style with fontSize 13, fontWeight w600,
  /// and white color.
  final TextStyle? selectedTextStyle;

  /// Text style for unselected segments.
  ///
  /// If null, uses default style with fontSize 13, fontWeight w500,
  /// and white color at 60% opacity.
  final TextStyle? unselectedTextStyle;

  /// Optional foreground color (text and icon) for the selected segment while
  /// the active liquid-glass lens is lifted (pressed or dragged).
  ///
  /// Because the solid resting [indicatorColor] pill fades out to 0% opacity as
  /// the interactive glass lens blooms (`thickness: 0.0 → 0.15`), a
  /// high-contrast inverted resting pill (e.g. a dark pill in Light Mode with
  /// white selected text, or a white pill in Dark Mode with dark selected text)
  /// would otherwise leave its resting foreground color over the clear glass
  /// lens.
  ///
  /// When `null` (default), [GlassSegmentedControl] automatically interpolates
  /// the active segment's text and icon color to the theme's primary label
  /// color whenever [indicatorColor] has inverted luminance relative to the
  /// ambient [GlassTheme] brightness (and keeps the resting color unchanged
  /// when [indicatorColor] is not inverted).
  final Color? activeSelectedColor;

  /// Background color of the segmented control.
  ///
  /// If null, uses a semi-transparent fill depending on brightness.
  final Color? backgroundColor;

  /// Color of the indicator when not being dragged.
  ///
  /// If null, uses a semi-transparent color from the theme.
  final Color? indicatorColor;

  /// Glass settings for the draggable indicator.
  ///
  /// If null, uses optimized defaults for the indicator:
  /// - glassColor: Color.from(alpha: 0.1, red: 1, green: 1, blue: 1)
  /// - saturation: 1.5
  /// - refractiveIndex: 1.15
  /// - thickness: 20
  /// - lightIntensity: 2
  /// - chromaticAberration: 0.5
  /// - blur: 0
  final LiquidGlassSettings? indicatorSettings;

  /// Maximum concave lens pinch strength for the sliding indicator pill.
  ///
  /// - `1.0` (default) — full Apple-calibrated pinch
  /// - `0.0` — pinch fully disabled
  /// Maximum concave lens pinch strength. Forwarded to [AnimatedGlassIndicator].
  ///
  /// Defaults to `0.4` — the iOS 26-calibrated gentle concave lens warp, matching
  /// [GlassTabBar] for a consistent feel across all
  /// interactive indicator widgets. Set to `0.0` to disable, `1.0` to restore
  /// the original full-strength warp.
  final double indicatorPinchStrength;

  /// Physics of the native iOS jelly that stretches the indicator while it
  /// travels and squishes it when it lands.
  ///
  /// Defaults to [IndicatorJellyPhysics.native], measured from UIKit. Change
  /// single values with [IndicatorJellyPhysics.copyWith], or pass
  /// [IndicatorJellyPhysics.disabled] for the classic velocity squash.
  /// Applies to horizontal controls; not used when [direction] is
  /// [Axis.vertical] or on [GlassSegmentedControl.scrollable].
  final IndicatorJellyPhysics? indicatorJelly;

  /// Optics of the lifted native lens: how it bends the selected content and
  /// backdrop under it (see [IndicatorLensOptics]).
  ///
  /// Defaults to [IndicatorLensOptics.segmentedControl], calibrated against
  /// native iOS 27 `UISegmentedControl`. Runs on Impeller at
  /// [GlassQuality.premium] (and when [maskingQuality] is
  /// [MaskingQuality.high] in scrollable mode); elsewhere, or with
  /// [IndicatorLensOptics.disabled], the indicator keeps its single-pass
  /// refraction.
  final IndicatorLensOptics? indicatorLens;

  /// Expansion padding applied to the active indicator pill during interaction.
  ///
  /// The pill grows by this amount beyond its segment boundary as the user drags,
  /// creating the iOS 26 "jelly" overshoot. Defaults to
  /// `EdgeInsets.symmetric(horizontal: 12, vertical: 8)` matching
  /// [GlassTabBar].
  final EdgeInsetsGeometry indicatorExpansion;

  // ===========================================================================
  // Glass Effect Properties
  // ===========================================================================

  /// Glass effect settings (only used when [useOwnLayer] is true).
  ///
  /// If null when [useOwnLayer] is true, uses optimized defaults:
  /// - thickness: 30
  /// - blur: 3
  /// - chromaticAberration: 0.5
  /// - lightIntensity: 2
  /// - refractiveIndex: 1.15
  final LiquidGlassSettings? settings;

  /// Whether to create its own layer or use grouped glass.
  ///
  /// - `false` (default): Uses grouped glass, must be inside [LiquidGlassLayer]
  /// - `true`: Creates own layer with [LiquidGlass.withOwnLayer]
  ///
  /// Defaults to false.
  final bool useOwnLayer;

  /// Rendering quality for the glass effect.
  ///
  /// Defaults to [GlassQuality.premium] on [GlassStyle.ios27] / [GlassStyle.ios26]
  /// ([GlassStyle.classic] keeps [GlassQuality.standard]), which renders the
  /// calibrated 3D paraxial liquid lens while the indicator is pressed or
  /// dragged (and mounts zero shader layers at rest).
  final GlassQuality? quality;

  /// Optional background key for Skia/Web refraction.
  final GlobalKey? backgroundKey;

  // ── iOS 26 interaction ────────────────────────────────────────────────────

  /// Controls which iOS 26 interaction effects are active on the indicator.
  ///
  /// | Value | Glow on press/drag |
  /// |---|---|
  /// | `none` | ✗ |
  /// | `glowOnly` | ✓ |
  /// | `scaleOnly` | ✗ |
  /// | `full` *(default)* | ✓ |
  ///
  /// Set to [GlassInteractionBehavior.none] to suppress the glow entirely.
  final GlassInteractionBehavior interactionBehavior;

  /// Colour of the press/drag glow on the indicator pill.
  ///
  /// Only active when [interactionBehavior] includes glow. Defaults to a
  /// soft white (~12% opacity) — same as [GlassTextField].
  final Color? glowColor;

  /// Spread radius of the glow relative to the indicator's shorter dimension.
  ///
  /// Defaults to `1.5` (150%), matching [GlassTextField].
  final double glowRadius;

  // ===========================================================================
  // Scrollable-mode params (used only when isScrollable: true)
  // ===========================================================================

  /// External scroll controller for the scrollable variant. Scrollable
  /// mode only.
  ///
  /// Lets the host read and position the viewport — for example, keeping
  /// the selected segment at an exact screen position while the segment
  /// list is reconfigured around it (a picker changing its granularity).
  /// When null the control manages its own. Provide it from the first
  /// build; swapping between external and internal after mount is not
  /// supported.
  final ScrollController? scrollController;

  /// Where the scrollable variant keeps its selected segment. Scrollable
  /// mode only.
  ///
  /// [SegmentSelectionAlignment.minimal] (default) scrolls just enough for
  /// the selection to be visible; [SegmentSelectionAlignment.center] keeps
  /// it centered whenever the list allows — the picker behavior.
  final SegmentSelectionAlignment selectionAlignment;

  /// Duration of the re-grid morph when the segment LIST changes around a
  /// surviving selection (scrollable mode only): entering segments grow in
  /// (width, with a slight scale and fade riding it), leaving segments
  /// shrink out, and the survivors glide — anchored so the selected
  /// segment does not move on screen.
  ///
  /// Defaults to [Duration.zero] — the list snaps, and the morph is
  /// opt-in. There is no platform behavior to mirror here (native
  /// segmented controls do not scroll), so a host's control should not
  /// start animating just because the package was upgraded.
  /// Reduce Motion always snaps.
  final Duration regridDuration;

  /// What a horizontal drag means. Scrollable mode only — the fixed
  /// control always drags its indicator (`UISegmentedControl` parity).
  ///
  /// Defaults to [SegmentDragBehavior.selectIndicator] (unchanged
  /// behavior). Use [SegmentDragBehavior.scroll] for picker-style strips
  /// where a drag should navigate the list and selection is tap-only.
  final SegmentDragBehavior dragBehavior;

  /// Icon size in logical pixels. Used in scrollable mode only.
  /// Defaults to 24.0 — matching [GlassTabBar].
  final double iconSize;

  /// Horizontal padding inside each tab label cell. Scrollable mode only.
  final EdgeInsetsGeometry labelPadding;

  /// Icon color for the selected segment. Scrollable mode only.
  /// Defaults to the primary label color.
  final Color? selectedIconColor;

  /// Icon color for unselected segments. Scrollable mode only.
  /// Defaults to the secondary label color.
  final Color? unselectedIconColor;

  /// Masking quality for the dual-layer icon rendering. Scrollable mode only.
  final MaskingQuality maskingQuality;

  /// Optional divider settings between segments. Scrollable mode only.
  final DividerSettings? dividerSettings;

  /// Optional box shadows on the pill indicator. Scrollable mode only.
  final List<BoxShadow>? indicatorShadow;

  /// Whether the control responds to taps, drags, and keyboard activation.
  ///
  /// When `false`, interaction is blocked across all segments, the track
  /// background stays opaque (matching native disabled `UISegmentedControl`),
  /// and interior segment content and the resting indicator pill dim to 50%
  /// opacity without wrapping glass shaders in an ancestor [Opacity] layer.
  /// Defaults to `true`.
  final bool enabled;

  @override
  State<GlassSegmentedControl> createState() => _GlassSegmentedControlState();
}

class _GlassSegmentedControlState extends State<GlassSegmentedControl> {
  ScrollController? _ownedScrollController;
  final List<ScrollController> _pendingDisposeControllers = [];

  ScrollController get _effectiveScrollController =>
      widget.scrollController ??
      (_ownedScrollController ??= ScrollController());

  void _retireOwnedController() {
    final retired = _ownedScrollController;
    if (retired == null) return;
    _ownedScrollController = null;
    // Defer disposal until after child SingleChildScrollView and
    // ScrollableSegmentContent detach during this frame's tree update.
    _pendingDisposeControllers.add(retired);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pendingDisposeControllers.remove(retired)) {
        retired.dispose();
      }
    });
  }

  @override
  void didUpdateWidget(covariant GlassSegmentedControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    final needsOwned = widget.isScrollable && widget.scrollController == null;
    if (!needsOwned && _ownedScrollController != null) {
      _retireOwnedController();
    }
  }

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    _ownedScrollController = null;
    for (final controller in _pendingDisposeControllers) {
      controller.dispose();
    }
    _pendingDisposeControllers.clear();
    super.dispose();
  }

  // Default track background colors — match native UISegmentedControl on
  // iOS 26 and iOS 27 (CupertinoColors.tertiarySystemFill: rgba(120,120,128,0.12)
  // in light mode, rgba(120,120,128,0.24) in dark mode; #EEEEEF under explicit
  // GlassStyle.ios27 theme).
  static const _defaultLightBg = Color(0x1F787880);
  static const _ios27LightBg = Color(0x21767680);
  static const _defaultDarkBg = Color(0x3D787880);

  @override
  Widget build(BuildContext context) {
    final themeStyle = GlassTheme.maybeOf(context)?.data.style;
    final isNativeTheme =
        themeStyle == GlassStyle.ios27 || themeStyle == GlassStyle.ios26;
    final lightBg = isNativeTheme ? _ios27LightBg : _defaultLightBg;
    final effectiveQuality = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: widget.quality,
      fallback: GlassThemeHelpers.nativeStyleQuality(context),
    );

    final effectiveSettings = GlassThemeHelpers.resolveSettings(
      context,
      explicit: widget.settings,
      fallback: const LiquidGlassSettings(
        thickness: GlassDefaults.thickness,
        blur: GlassDefaults.blur,
        chromaticAberration: GlassDefaults.chromaticAberration,
        lightIntensity: GlassDefaults.lightIntensity,
        refractiveIndex: GlassDefaults.refractiveIndex,
        lightAngle: GlassDefaults.lightAngle,
      ),
    );

    // ── Scrollable mode: 100% mirrors GlassTabBar(isScrollable: true) ────────
    if (widget.isScrollable) {
      final isLight = GlassTheme.brightnessOf(context) == Brightness.light;
      final bg = widget.backgroundColor ?? (isLight ? lightBg : _defaultDarkBg);
      final borderRadius = GlassDefaults.safeBorderRadius(widget.borderRadius);

      final content = Container(
        height: widget.height,
        // No clipBehavior: glass pill expansion must not be clipped.
        // SingleChildScrollView's own Clip.hardEdge clips scroll content.
        decoration: BoxDecoration(color: bg, borderRadius: borderRadius),
        padding: widget.padding,
        child: ScrollableSegmentContent(
          tabs: widget.segments,
          selectedIndex: widget.selectedIndex,
          onTabSelected: widget.onSegmentSelected,
          isScrollable: true,
          scrollController: _effectiveScrollController,
          selectionAlignment: widget.selectionAlignment,
          regridDuration: widget.regridDuration,
          dragBehavior: widget.dragBehavior,
          indicatorColor: widget.indicatorColor,
          selectedLabelStyle: widget.selectedTextStyle,
          unselectedLabelStyle: widget.unselectedTextStyle,
          activeSelectedColor: widget.activeSelectedColor,
          selectedIconColor: widget.selectedIconColor,
          unselectedIconColor: widget.unselectedIconColor,
          iconSize: widget.iconSize,
          labelPadding: widget.labelPadding,
          quality: effectiveQuality,
          indicatorBorderRadius: widget.indicatorBorderRadius,
          indicatorSettings: widget.indicatorSettings,
          indicatorPinchStrength: widget.indicatorPinchStrength,
          indicatorLens: widget.indicatorLens,
          indicatorExpansion: widget.indicatorExpansion,
          backgroundKey: widget.backgroundKey,
          maskingQuality: widget.maskingQuality,
          dividerSettings: widget.dividerSettings,
          indicatorShadow: widget.indicatorShadow,
          tabBarBorderRadius: borderRadius,
          enabled: widget.enabled,
        ),
      );

      if (widget.useOwnLayer) {
        return AdaptiveLiquidGlassLayer(
          settings: effectiveSettings,
          quality: effectiveQuality,
          child: content,
        );
      }
      return content;
    }

    // ── Fixed mode: equal-width SegmentedControlContent ───────────────────────
    final backgroundColor = widget.backgroundColor ??
        (GlassTheme.brightnessOf(context) == Brightness.light
            ? lightBg
            : _defaultDarkBg);

    // SizedBox sets the height without clipping. DecoratedBox paints the
    // background without enforcing a clip — jelly expansion can overflow freely.
    final isVertical = widget.direction == Axis.vertical;
    final control = SizedBox(
      width: isVertical ? widget.height : null,
      height: isVertical
          ? (widget.segmentExtent ?? widget.height) * widget.segments.length
          : widget.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: GlassDefaults.safeBorderRadius(widget.borderRadius),
        ),
        child: Padding(
          padding: widget.padding,
          child: SegmentedControlContent(
            segments: widget.segments,
            direction: widget.direction,
            selectedIndex: widget.selectedIndex,
            onSegmentSelected: widget.onSegmentSelected,
            selectedTextStyle: widget.selectedTextStyle,
            unselectedTextStyle: widget.unselectedTextStyle,
            activeSelectedColor: widget.activeSelectedColor,
            selectedIconColor: widget.selectedIconColor,
            unselectedIconColor: widget.unselectedIconColor,
            indicatorColor: widget.indicatorColor,
            indicatorSettings: widget.indicatorSettings,
            indicatorPinchStrength: widget.indicatorPinchStrength,
            indicatorJelly: widget.indicatorJelly,
            indicatorLens: widget.indicatorLens,
            indicatorExpansion: widget.indicatorExpansion,
            borderRadius: widget.borderRadius,
            indicatorBorderRadius: widget.indicatorBorderRadius,
            quality: effectiveQuality,
            backgroundKey: widget.backgroundKey,
            interactionBehavior: widget.interactionBehavior,
            glowColor: widget.glowColor,
            glowRadius: widget.glowRadius,
            enabled: widget.enabled,
          ),
        ),
      ),
    );

    if (widget.useOwnLayer) {
      return AdaptiveLiquidGlassLayer(
        settings: effectiveSettings,
        quality: effectiveQuality,
        child: control,
      );
    }
    return control;
  }
}

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../constants/glass_defaults.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/widgets/surfaces/app_bar_scroll_under_surface.dart';
import '../../src/widgets/surfaces/large_title_handover.dart';
import '../../src/widgets/surfaces/nav_text_style_resolver.dart';
import '../../src/widgets/surfaces/status_bar_row.dart';
import '../../src/widgets/surfaces/vertical_bar_title_row.dart';
import '../../theme/glass_theme.dart' show GlassTheme;
import '../../theme/glass_theme_data.dart';
import '../../types/glass_style.dart';
import '../interactive/glass_button.dart';
import '../shared/glass_accessibility_scope.dart';
import 'glass_bar_item.dart';
import 'glass_large_title.dart' show GlassLargeTitleController;
import 'glass_navigation_shell.dart';
import 'glass_navigation_stack.dart' show GlassNavigationTitleScope;
import 'glass_pinned_bar_chrome.dart';
import 'glass_scaffold.dart' show GlassScaffold;
import 'glass_vertical_bar.dart';
import 'shared/glass_bar_minimize_behavior.dart';

export 'shared/glass_bar_minimize_behavior.dart'
    show GlassBarMinimizeBehavior, GlassBarMinimizationRestoration;

/// Surface material style for [GlassAppBar] and [GlassAppBar.pinned].
///
/// Controls whether the navigation bar itself stays completely transparent
/// (delegating edge treatment to [GlassScaffold.edgeStyle]) or paints an
/// iOS 27 scroll-under blurred surface with a hairline bottom border behind
/// its title and glass buttons.
enum GlassAppBarSurfaceStyle {
  /// Adapts automatically to the active [GlassStyle] and host scaffold.
  ///
  /// - Under [GlassStyle.ios27], resolves to [fullBlur] when
  ///   [GlassAppBar.backgroundColor] is transparent, the bar is not rendered
  ///   inside iPhone Duo's vertical strip or status row, and any enclosing
  ///   [GlassScaffold] extends its body behind the bar without explicitly
  ///   customizing top scroll-edge fading. When an enclosing
  ///   `GlassAdaptiveScope` steps down to `GlassQuality.minimal`, yields to
  ///   [GlassScaffold]'s lightweight `.soft` top fade (when edge fading is
  ///   enabled) or skips the [BackdropFilter] blur in favour of a translucent
  ///   tint and hairline.
  /// - Under [GlassStyle.ios26] and [GlassStyle.classic], resolves to
  ///   [transparent], matching native iOS 26 where top scroll edges stay soft
  ///   and borderless.
  automatic,

  /// Transparent bar surface (iOS 26 pattern).
  ///
  /// Pairs with [GlassScaffold.edgeStyle] (`.soft`, `.blur`, or `.hard`)
  /// while keeping glass exclusively on the individual bar buttons.
  transparent,

  /// iOS 27 scroll-under full-width Gaussian blur with a 1-physical-pixel
  /// hairline bottom border.
  ///
  /// The surface paints as a sibling behind the bar's title and glass buttons
  /// (never wrapping the buttons in a backdrop filter), spans the status bar
  /// and the 54 pt of a native iOS 27 navigation bar (10 pt more than the
  /// default toolbar row, without moving the content), respects [GlassAccessibilityData.reduceTransparency],
  /// and skips its [BackdropFilter] (falling back to a translucent tint and
  /// hairline) when an enclosing `GlassAdaptiveScope` steps down to
  /// `GlassQuality.minimal`.
  ///
  /// When [GlassAppBar.automaticSurfaceVisibility] is `true` (the default),
  /// the surface stays completely invisible at scroll offset 0 (zero backdrop
  /// filter cost) and fades in smoothly over
  /// [GlassAppBar.surfaceAppearanceExtent] logical pixels as vertical content
  /// scrolls beneath the bar.
  fullBlur,
}

/// A navigation bar layout widget following Apple's iOS 26 / iOS 27 design patterns.
///
/// [GlassAppBar] renders a navigation bar with leading widget, centered title,
/// and trailing actions. Refractive liquid glass effects belong on the
/// individual interactive elements (buttons, pills) — never wrapping those
/// buttons inside another refractive glass layer.
///
/// Under [GlassStyle.ios27] (the default), [surfaceStyle] defaults to
/// [GlassAppBarSurfaceStyle.automatic], which renders the native iOS 27
/// scroll-under blurred bar surface with a 1-physical-pixel hairline bottom
/// border as a sibling behind the bar's content and glass buttons — completely
/// transparent at scroll offset 0 (zero backdrop filter cost) and fading in as
/// vertical content scrolls underneath. Under [GlassStyle.ios26] and
/// [GlassStyle.classic] — or when `surfaceStyle: GlassAppBarSurfaceStyle.transparent`
/// is passed — the bar stays completely transparent and defers edge treatment
/// to [GlassScaffold.edgeStyle].
///
/// ## Large-title collapse (iOS 26 pattern)
///
/// Pair with [GlassLargeTitle] and [GlassLargeTitleController] to get
/// automatic cross-fade between the large title (in the scroll view) and the
/// inline bar title — with zero boilerplate:
///
/// ```dart
/// final _titleController = GlassLargeTitleController();
///
/// GlassScaffold(
///   appBar: GlassAppBar(
///     title: Text('Chats'),
///     largeTitleController: _titleController,   // ← fades in as user scrolls
///   ),
///   body: CustomScrollView(
///     controller: _titleController.scrollController,
///     slivers: [
///       GlassLargeTitle(text: 'Chats', controller: _titleController),
///       // ... content slivers
///     ],
///   ),
/// )
/// ```
///
/// ## Transparent (default — iOS 26 style)
///
/// ```dart
/// GlassAppBar(
///   title: Text('Messages'),
///   leading: GlassButton(
///     icon: Icon(CupertinoIcons.back),
///     onTap: () => Navigator.pop(context),
///   ),
/// )
/// ```
///
/// ## Solid background (WhatsApp / Player style)
///
/// ```dart
/// GlassAppBar(
///   backgroundColor: Color(0xFF2C2C2E),
///   title: Text('Now Playing'),
///   leading: GlassButton(
///     icon: Icon(CupertinoIcons.back),
///     onTap: () => Navigator.pop(context),
///   ),
/// )
/// ```
///
/// ## Custom button settings (all buttons inherit)
///
/// ```dart
/// GlassAppBar(
///   buttonSettings: LiquidGlassSettings(
///     glassColor: Color(0x33FFFFFF),
///     thickness: 20,
///   ),
///   leading: GlassButton(...),   // inherits buttonSettings
///   actions: [GlassButton(...)], // inherits buttonSettings
/// )
/// ```
///
/// This widget implements [ObstructingPreferredSizeWidget] for use in both
/// [Scaffold.appBar] and [CupertinoPageScaffold.navigationBar].
class GlassAppBar extends StatelessWidget
    implements ObstructingPreferredSizeWidget {
  /// Creates a glass app bar with widget-based [leading] and [actions].
  ///
  /// The bar itself is a simple layout container with a [backgroundColor].
  /// Glass effects are rendered by individual child widgets (e.g. [GlassButton])
  /// inside the bar — not by the bar surface.
  ///
  /// A bar built this way never participates in navigation pinning: its
  /// widgets live in the route and slide with the page. Use
  /// [GlassAppBar.pinned] for the iOS 26 behaviour where the back button and
  /// actions stay put across route transitions.
  const GlassAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.centerTitle = true,
    // Whitelisted: Structural transparent default, not a Material colour.
    this.backgroundColor = const Color(0x00000000),
    this.surfaceStyle = GlassAppBarSurfaceStyle.automatic,
    this.automaticSurfaceVisibility = true,
    this.surfaceAppearanceExtent = kGlassAppBarSurfaceAppearanceExtent,
    this.backdropBlurSigma = kGlassAppBarBackdropBlurSigma,
    this.backdropTint,
    this.bottomBorder,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.scrollController,
    this.minimizationBehavior = GlassBarMinimizeBehavior.automatic,
    this.minimizationRestoration = GlassBarMinimizationRestoration.automatic,
    this.minimized,
    this.onMinimizedChanged,
    this.toolbarHeight = 44.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 8),
    this.buttonSettings,
    this.largeTitleController,
    this.bottom,
    this.groupBackdrop = true,
  })  : assert(
          surfaceAppearanceExtent >= 0 &&
              surfaceAppearanceExtent < double.infinity,
        ),
        assert(backdropBlurSigma >= 0 && backdropBlurSigma < double.infinity),
        pinnedActions = null,
        _explicitPinnedPadding = null,
        pinnedLeading = const <GlassBarItem>[],
        pinnedBackButton = true,
        pinnedLeadingItemsSupplementBackButton = false,
        onBack = null,
        backButtonColor = null,
        buttonSize = null,
        routeTitle = null;

  /// Creates a glass app bar whose chrome pins above the [Navigator].
  ///
  /// Inside a [GlassNavigationShell], the automatic back button and the
  /// [actions] capsule stay put while the page slides during push and pop,
  /// morphing in place into the next route's items — the iOS 26 navigation
  /// bar behaviour. Without a shell (or where the effect cannot render) the
  /// same items render inside this bar, so screens work either way.
  ///
  /// [leading] and [actions] are declared as data ([GlassBarItem]), mirroring
  /// `UIBarButtonItem` — there is no widget-based `leading`/`actions` in this
  /// mode, because arbitrary widgets cannot be hoisted to the shell. Items
  /// sharing an id across routes morph as the same item; see
  /// [GlassBarItem.icon].
  ///
  /// The back button appears whenever the route can be popped and never on a
  /// root route. A non-empty [leading] **replaces** it — UIKit's rule for
  /// `leftBarButtonItems`, and Flutter's for [AppBar.leading], which implies a
  /// leading only when none was given. Set
  /// [leadingItemsSupplementBackButton] to show both, mirroring
  /// `UINavigationItem.leftItemsSupplementBackButton`. Set [backButton] to
  /// false to suppress the back button outright, and [onBack] to replace its
  /// default `Navigator.maybePop()` — for example with go_router's
  /// `context.pop()`.
  const GlassAppBar.pinned({
    super.key,
    this.title,
    List<GlassBarItem> leading = const [],
    List<GlassBarItem> actions = const [],
    bool backButton = true,
    bool leadingItemsSupplementBackButton = false,
    this.onBack,
    this.backButtonColor,
    this.routeTitle,
    this.buttonSize,
    this.centerTitle = true,
    // Whitelisted: Structural transparent default, not a Material colour.
    this.backgroundColor = const Color(0x00000000),
    this.surfaceStyle = GlassAppBarSurfaceStyle.automatic,
    this.automaticSurfaceVisibility = true,
    this.surfaceAppearanceExtent = kGlassAppBarSurfaceAppearanceExtent,
    this.backdropBlurSigma = kGlassAppBarBackdropBlurSigma,
    this.backdropTint,
    this.bottomBorder,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.scrollController,
    this.minimizationBehavior = GlassBarMinimizeBehavior.automatic,
    this.minimizationRestoration = GlassBarMinimizationRestoration.automatic,
    this.minimized,
    this.onMinimizedChanged,
    this.toolbarHeight = 44.0,
    EdgeInsetsGeometry? padding,
    this.buttonSettings,
    this.largeTitleController,
    this.bottom,
    this.groupBackdrop = true,
  })  : assert(buttonSize == null || buttonSize > 0),
        assert(
          surfaceAppearanceExtent >= 0 &&
              surfaceAppearanceExtent < double.infinity,
        ),
        assert(backdropBlurSigma >= 0 && backdropBlurSigma < double.infinity),
        padding = padding ?? const EdgeInsets.symmetric(horizontal: 8),
        _explicitPinnedPadding = padding,
        pinnedActions = actions,
        pinnedLeading = leading,
        pinnedBackButton = backButton,
        pinnedLeadingItemsSupplementBackButton =
            leadingItemsSupplementBackButton,
        leading = null,
        actions = null;

  // ===========================================================================
  // Properties
  // ===========================================================================

  /// The primary content of the app bar, typically a [Text] widget.
  final Widget? title;

  /// Plain-text title of this route for the back-button navigation history
  /// menu of subsequent routes pushed above it.
  ///
  /// Only used by [GlassAppBar.pinned]. When null, [GlassAppBar.pinned]
  /// automatically extracts text from a [Text] or [RichText] [title] widget,
  /// and otherwise falls back to [GlassNavigationTitleScope]
  /// (`.navigationTitle(...)`) or `CupertinoPageRoute.title`.
  final String? routeTitle;

  /// A widget to display before the title, typically a back button.
  final Widget? leading;

  /// A list of widgets to display after the title.
  final List<Widget>? actions;

  /// Whether the [title] should be centered.
  final bool centerTitle;

  /// The background color of the app bar.
  ///
  /// Defaults to `const Color(0x00000000)`. When transparent under
  /// [GlassStyle.ios27], [surfaceStyle] defaults to
  /// [GlassAppBarSurfaceStyle.automatic], painting the scroll-under blur
  /// surface behind the bar as content scrolls underneath. Use an opaque
  /// colour for solid bars (e.g. WhatsApp conversation, music player); a
  /// non-transparent [backgroundColor] automatically disables the scroll-under
  /// blur when [surfaceStyle] is [GlassAppBarSurfaceStyle.automatic].
  final Color backgroundColor;

  /// Surface material treatment for the navigation bar.
  ///
  /// Defaults to [GlassAppBarSurfaceStyle.automatic], which resolves to
  /// [GlassAppBarSurfaceStyle.fullBlur] on [GlassStyle.ios27] (unless
  /// [backgroundColor] is non-transparent, the bar is hosted inside iPhone
  /// Duo's vertical strip or status row, or an enclosing [GlassScaffold]
  /// explicitly customized its top scroll-edge effect) and to
  /// [GlassAppBarSurfaceStyle.transparent] on [GlassStyle.ios26] and
  /// [GlassStyle.classic].
  final GlassAppBarSurfaceStyle surfaceStyle;

  /// Whether [GlassAppBarSurfaceStyle.fullBlur] fades in automatically as
  /// vertical scroll content moves beneath the bar.
  ///
  /// Mirrors `CupertinoNavigationBar.automaticBackgroundVisibility`. Defaults
  /// to `true`: completely invisible at scroll offset 0 (zero backdrop filter
  /// cost), fading smoothly to full strength over [surfaceAppearanceExtent]
  /// logical pixels via [ScrollNotificationObserver]. Set to `false` to keep
  /// the blurred surface and hairline border permanently visible.
  final bool automaticSurfaceVisibility;

  /// Scroll distance (in logical pixels) over which
  /// [GlassAppBarSurfaceStyle.fullBlur] interpolates from transparent to full
  /// strength when [automaticSurfaceVisibility] is `true`.
  ///
  /// Defaults to `10.0`, matching Flutter's `CupertinoNavigationBar`. Pass
  /// `0.0` to snap the surface visible immediately once scroll offset exceeds
  /// zero.
  final double surfaceAppearanceExtent;

  /// Maximum Gaussian blur sigma (in logical pixels) for
  /// [GlassAppBarSurfaceStyle.fullBlur] when fully scrolled under.
  ///
  /// Defaults to `20.0`. Set to `0.0` to render only [backdropTint] and
  /// [bottomBorder] without a [BackdropFilter]. Automatically bypassed when
  /// [GlassAccessibilityData.reduceTransparency] is active.
  final double backdropBlurSigma;

  /// Optional translucent tint painted over the backdrop blur for
  /// [GlassAppBarSurfaceStyle.fullBlur].
  ///
  /// Supports [CupertinoDynamicColor], resolved against the active
  /// [GlassTheme.brightnessOf] brightness. When null, uses a light airy frost
  /// tint (`#38FFFFFF` light / `#4D1C1C1E` dark) that preserves vivid
  /// wallpapers while matching native iOS 27 separation, and upgrades to a
  /// high-opacity fill under [GlassAccessibilityData.reduceTransparency].
  final Color? backdropTint;

  /// Optional bottom border for [GlassAppBarSurfaceStyle.fullBlur].
  ///
  /// Supports [CupertinoDynamicColor] on [BorderSide.color]. When null,
  /// defaults to a 1-physical-pixel (`1 / devicePixelRatio`) hairline matching
  /// iOS 27's `UIKit.ScrollEdgeEffectView` (`#1A000000` light / `#1AFFFFFF`
  /// dark; higher contrast under [GlassAccessibilityData.reduceTransparency]).
  /// Pass [BorderSide.none] to omit the bottom hairline.
  final BorderSide? bottomBorder;

  /// Predicate filtering which [ScrollNotification]s drive
  /// [automaticSurfaceVisibility] when neither [scrollController] nor
  /// [largeTitleController] is provided.
  ///
  /// Defaults to [defaultScrollNotificationPredicate] (`notification.depth == 0`).
  /// Override when wrapping the body in a nested scroll container such as a
  /// `TabBarView` or `NestedScrollView`, or supply [scrollController] directly
  /// to bind the bar to a specific [Scrollable].
  final ScrollNotificationPredicate notificationPredicate;

  /// Optional [ScrollController] that drives [GlassAppBarSurfaceStyle.fullBlur]
  /// when [automaticSurfaceVisibility] is `true`.
  ///
  /// When provided (or when [largeTitleController] is provided, whose
  /// [GlassLargeTitleController.scrollController] is used by default), the
  /// scroll-under surface reads the controller's live scroll extent immediately
  /// on mount and update — restoring the blurred bar on frame 0 when remounting
  /// over an already-scrolled view (such as kept-alive [IndexedStack] tabs) —
  /// and ignores scroll notifications from unrelated scrollables (sibling tabs,
  /// nested lists, or overlays).
  ///
  /// When both [scrollController] and [largeTitleController] are `null`, the
  /// bar observes the enclosing [ScrollNotificationObserver] filtered by
  /// [notificationPredicate].
  final ScrollController? scrollController;

  /// The height of the toolbar row (excluding [bottom]).
  ///
  /// Defaults to `44.0`, the height of the native bar buttons. The scroll-under
  /// surface reaches down to 54 pt, where the native bar ends. When
  /// [buttonSize] exceeds [toolbarHeight], the effective toolbar height
  /// expands to [buttonSize] so buttons are never clipped.
  final double toolbarHeight;

  /// Diameter of standalone bar buttons (the automatic back button and
  /// non-shared items) and height of shared capsules on a [GlassAppBar.pinned]
  /// bar, in logical pixels.
  ///
  /// Defaults to `44.0` when null. Custom items ([GlassBarItem.custom]) are
  /// constrained to this height in a horizontal bar. When [buttonSize] exceeds [toolbarHeight], the toolbar row and
  /// [preferredSize] expand to accommodate it.
  final double? buttonSize;

  double get _effectiveToolbarHeight =>
      math.max(toolbarHeight, buttonSize ?? 0.0);

  /// A widget to display at the bottom of the app bar, below the title row.
  ///
  /// Typically a [TabBar]. Must implement [PreferredSizeWidget] so the
  /// scaffold can measure the total bar height correctly.
  ///
  /// When non-null, [preferredSize] is `toolbarHeight + bottom.preferredSize.height`.
  final PreferredSizeWidget? bottom;

  /// Trailing bar items declared as data, pinned above the [Navigator] by an
  /// enclosing [GlassNavigationShell].
  ///
  /// Set by [GlassAppBar.pinned] (its `actions` parameter, defaulting to
  /// empty) and always null for the widget-based constructor — the
  /// constructor choice is what decides whether the bar participates in
  /// pinning. When a shell is present these items stay put during push and
  /// pop while the page slides beneath them, morphing in place into the next
  /// route's items; without a shell they render inside this bar as a normal
  /// glass capsule.
  final List<GlassBarItem>? pinnedActions;

  /// Leading bar items declared as data, pinned above the [Navigator] by an
  /// enclosing [GlassNavigationShell].
  ///
  /// Set by [GlassAppBar.pinned] (its `leading` parameter, defaulting to
  /// empty); always empty on the plain constructor, which uses the
  /// widget-based [leading] instead.
  final List<GlassBarItem> pinnedLeading;

  /// Whether a [GlassAppBar.pinned] bar shows the automatic back button when
  /// the route can be popped.
  ///
  /// The button is never shown on a root route, matching
  /// [ModalRoute.impliesAppBarDismissal], and a non-empty [pinnedLeading]
  /// replaces it unless [pinnedLeadingItemsSupplementBackButton] is set.
  final bool pinnedBackButton;

  /// Whether [pinnedLeading] appears in addition to the automatic back button
  /// rather than instead of it.
  ///
  /// Mirrors `UINavigationItem.leftItemsSupplementBackButton`, which is
  /// likewise false by default.
  final bool pinnedLeadingItemsSupplementBackButton;

  /// Overrides the automatic back button's action on a [GlassAppBar.pinned]
  /// bar.
  ///
  /// Defaults to `Navigator.maybePop`, which routers built on the Pages API
  /// (go_router, auto_route, beamer) handle correctly. Supply this to use a
  /// router-specific pop instead, such as `context.pop()`.
  final VoidCallback? onBack;

  /// Colour of the automatic back button's chevron on a [GlassAppBar.pinned]
  /// bar.
  ///
  /// Defaults to [CupertinoColors.label] when null. Set it where the chevron
  /// should follow the content behind the bar rather than the app's
  /// brightness. Supports [CupertinoDynamicColor].
  final Color? backButtonColor;

  /// The total preferred size of the app bar (toolbar + bottom widget).
  @override
  Size get preferredSize => Size.fromHeight(
        _effectiveToolbarHeight + (bottom?.preferredSize.height ?? 0.0),
      );

  /// Whether this app bar fully obstructs the content behind it.
  ///
  /// Returns `true` only when [backgroundColor] is fully opaque (alpha = 1.0).
  /// With the default transparent background, this returns `false`, which
  /// tells [CupertinoPageScaffold] to extend the body behind the bar —
  /// matching the iOS 26 transparent navigation bar pattern.
  @override
  bool shouldFullyObstruct(BuildContext context) => backgroundColor.a >= 1.0;

  /// Padding around the app bar content.
  ///
  /// A [GlassAppBar.pinned] bar in iPhone Duo's vertical bar strip lays its
  /// title row out to [GlassVerticalBarMetrics] instead, so it lines up with
  /// the chrome the shell draws there.
  final EdgeInsetsGeometry padding;

  /// The [padding] a [GlassAppBar.pinned] caller passed explicitly, or null
  /// when the default applies. Only an explicit value overrides the shell's
  /// own horizontal inset for the pinned chrome.
  final EdgeInsetsGeometry? _explicitPinnedPadding;

  /// Default glass settings for buttons inside this app bar.
  ///
  /// When provided, all [GlassButton] descendants that don't specify their
  /// own `settings` will inherit these. This avoids repeating the same
  /// settings on every button in the bar.
  ///
  /// Individual buttons can still override this with their own `settings`.
  ///
  /// ```dart
  /// GlassAppBar(
  ///   buttonSettings: LiquidGlassSettings(
  ///     glassColor: Color(0x33FFFFFF),
  ///     thickness: 20,
  ///   ),
  ///   leading: GlassButton(...),   // uses buttonSettings
  ///   actions: [
  ///     GlassButton(
  ///       settings: myCustomSettings, // overrides buttonSettings
  ///       ...
  ///     ),
  ///   ],
  /// )
  /// ```
  final LiquidGlassSettings? buttonSettings;

  /// Whether the bar's glass, its leading and action buttons and the glass
  /// in [bottom], reads the backdrop together in one [GlassBackdropGroup].
  /// On Impeller with premium glass that saves a full-screen backdrop copy
  /// per button. Inside a [GlassBackdropGroup] of your own the bar joins
  /// that group instead of starting one. Defaults to true; set false to keep
  /// the bar out of any group, e.g. when glass in the bar lies over other
  /// glass of the bar.
  final bool groupBackdrop;

  /// Optional controller that drives the inline title opacity.
  ///
  /// When provided, the [title] widget is automatically wrapped in a
  /// [ListenableBuilder] that fades it **in** as [GlassLargeTitle]
  /// (the large title in the scroll view) fades **out**.
  ///
  /// Screen readers find one title at a time: the large title until the bar
  /// title starts to fade in, halfway through the collapse, and the bar title
  /// from then on. Both are level-1 headings.
  ///
  /// This replicates iOS 26's `UINavigationBar.prefersLargeTitles` collapse
  /// behaviour with zero boilerplate. See [GlassLargeTitle] and
  /// [GlassLargeTitleController] for full usage.
  final GlassLargeTitleController? largeTitleController;

  /// How this navigation bar minimizes in response to vertical scrolling.
  ///
  /// Mirrors iOS 27.0's `UINavigationItem.navigationBarMinimization`
  /// (`UIBarMinimization.minimizationBehavior`) and SwiftUI's
  /// `.toolbarMinimizationBehavior(_:for: .navigationBar)`.
  ///
  /// Defaults to [GlassBarMinimizeBehavior.automatic] (which resolves to
  /// [GlassBarMinimizeBehavior.never] so existing bars do not unexpectedly
  /// hide). Pass [GlassBarMinimizeBehavior.onScrollDown] or
  /// [GlassBarMinimizeBehavior.onScrollUp] to opt in; observes
  /// [scrollController] (or [largeTitleController]'s scroll controller, or the
  /// enclosing `ScrollNotificationObserver` inside [GlassScaffold]).
  final GlassBarMinimizeBehavior minimizationBehavior;

  /// Controls when a scroll-minimized navigation bar restores.
  ///
  /// Mirrors iOS 27.0's `UIBarMinimization.restorationBehavior` and SwiftUI's
  /// `.toolbarMinimizationRestoration(_:for: .navigationBar)`. Defaults to
  /// [GlassBarMinimizationRestoration.automatic] (restores on reverse scroll
  /// or at scroll edge). Set to [GlassBarMinimizationRestoration.atScrollEdge]
  /// alongside [GlassBarMinimizeBehavior.onScrollDown] to restore only when
  /// scrolling back to the top edge.
  final GlassBarMinimizationRestoration minimizationRestoration;

  /// Optional explicit override for whether the bar is currently minimized.
  ///
  /// When non-null, bypasses scroll tracking and animates directly to the
  /// requested state (respecting Reduce Motion).
  final bool? minimized;

  /// Called whenever scroll-driven minimization toggles between expanded
  /// (`false`) and minimized (`true`).
  final ValueChanged<bool>? onMinimizedChanged;

  bool get _hasMinimization =>
      minimized != null ||
      minimizationBehavior == GlassBarMinimizeBehavior.onScrollDown ||
      minimizationBehavior == GlassBarMinimizeBehavior.onScrollUp;

  Widget _buildResolvedBar(
    BuildContext context, {
    ValueListenable<double>? minimizationProgress,
  }) {
    // Pinned items are registered with the shell, which decides whether it can
    // host them. Until then — and whenever there is no shell — this bar draws
    // them itself, so a screen renders correctly either way.
    if (pinnedActions != null) {
      final explicit = _explicitPinnedPadding;
      final double? customInset;
      if (explicit == null) {
        customInset = null;
      } else {
        // The chrome insets both sides equally; the leading edge wins so an
        // asymmetric padding still lines the back button up where asked.
        final resolved = explicit.resolve(Directionality.of(context));
        customInset = Directionality.of(context) == TextDirection.rtl
            ? resolved.right
            : resolved.left;
      }
      return GlassPinnedBarChrome(
        leading: pinnedLeading,
        actions: pinnedActions!,
        backButton: pinnedBackButton,
        leadingItemsSupplementBackButton:
            pinnedLeadingItemsSupplementBackButton,
        onBack: onBack,
        backButtonColor: backButtonColor,
        routeTitle: routeTitle ?? _extractPlainTitle(title),
        buttonSize: buttonSize,
        toolbarHeight: _effectiveToolbarHeight,
        buttonSettings: buttonSettings,
        horizontalInset: customInset,
        largeTitleController: largeTitleController,
        minimizationProgress: minimizationProgress,
        builder: (context, chrome) => _buildBar(
          context,
          chrome: chrome,
          minimizationProgress: minimizationProgress,
        ),
      );
    }
    return _buildBar(
      context,
      minimizationProgress: minimizationProgress,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasMinimization) {
      return _buildResolvedBar(context);
    }
    final effectiveScrollController =
        scrollController ?? largeTitleController?.scrollController;
    return GlassAppBarMinimizationHost(
      behavior: minimizationBehavior,
      restoration: minimizationRestoration,
      notificationPredicate: notificationPredicate,
      scrollController: effectiveScrollController,
      minimized: minimized,
      onMinimizedChanged: onMinimizedChanged,
      builder: (context, progress) => _buildResolvedBar(
        context,
        minimizationProgress: progress,
      ),
    );
  }

  static String? _extractPlainTitle(Widget? titleWidget) {
    if (titleWidget is Text) {
      final text = titleWidget.data ?? titleWidget.textSpan?.toPlainText();
      final trimmed = text?.trim();
      return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
    }
    if (titleWidget is RichText) {
      final trimmed = titleWidget.text.toPlainText().trim();
      return trimmed.isNotEmpty ? trimmed : null;
    }
    return null;
  }

  /// Builds the bar itself.
  ///
  /// A pinned bar takes its slots from [chrome], which holds real buttons
  /// until the shell has taken them and same-sized placeholders after — so the
  /// centred title is constrained identically either way and keeps sliding
  /// with the page. A widget-based bar uses its own [leading] and [actions].
  Widget _buildBar(
    BuildContext context, {
    GlassPinnedBarChromeData? chrome,
    ValueListenable<double>? minimizationProgress,
  }) {
    final Widget? effectiveLeading = chrome == null ? leading : chrome.leading;
    final List<Widget>? effectiveActions = chrome == null
        ? actions
        : (chrome.actions.isEmpty ? null : chrome.actions);

    // In iPhone Duo's vertical bar strip only the title stays behind, leading
    // in a row at the top of the content, beside whatever items stay
    // horizontal. Only a pinned bar moves: UIKit moves the bars a container
    // owns, and the shell is this bar's container.
    final verticalBar =
        chrome == null ? null : GlassVerticalBar.maybeOf(context);
    // On iPhone Duo's inner display held upright it moves up into the status
    // bar's row instead, beside the status cluster, the title leading.
    final statusRow = chrome == null ? null : StatusBarRow.of(context);
    final inRow = verticalBar != null || statusRow != null;

    final double rowHeight =
        inRow ? GlassVerticalBarMetrics.rowHeight : _effectiveToolbarHeight;

    Widget toolbarContent = Padding(
      padding: statusRow != null
          ? EdgeInsets.only(
              left: statusRow.left,
              right: statusRow.right,
              top: statusRow.top,
            )
          : verticalBar == null
              ? padding
              : verticalBar.edge == GlassVerticalBarEdge.trailing
                  ? EdgeInsetsDirectional.only(
                      start: verticalBar.titleInset,
                      end: GlassVerticalBarMetrics.rowInset,
                      top: verticalBar.rowTop,
                    )
                  : EdgeInsetsDirectional.only(
                      start: GlassVerticalBarMetrics.rowInset,
                      end: verticalBar.titleInset,
                      top: verticalBar.rowTop,
                    ),
      child: SizedBox(
        height: rowHeight,
        child: CustomMultiChildLayout(
          delegate: _ToolbarLayout(
            centerTitle: centerTitle && !inRow,
            textDirection: Directionality.of(context),
            pinned: chrome != null,
          ),
          children: [
            if (effectiveLeading != null)
              LayoutId(
                id: _ToolbarSlot.leading,
                child: effectiveLeading,
              ),
            LayoutId(
              id: _ToolbarSlot.title,
              child: _buildTitle(context, inStrip: verticalBar != null),
            ),
            if (effectiveActions != null)
              LayoutId(
                id: _ToolbarSlot.actions,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: effectiveActions,
                ),
              ),
          ],
        ),
      ),
    );

    // Clip and glide strictly inside SafeArea so minimized toolbar chrome
    // never paints over the status bar or Dynamic Island.
    if (minimizationProgress != null) {
      toolbarContent = ValueListenableBuilder<double>(
        valueListenable: minimizationProgress,
        child: toolbarContent,
        builder: (context, progress, child) {
          final clamped = progress.clamp(0.0, 1.0);
          return ClipRect(
            clipBehavior: clamped > 0.001 ? Clip.hardEdge : Clip.none,
            child: Transform.translate(
              offset: Offset(0.0, -clamped * rowHeight),
              child: child,
            ),
          );
        },
      );
    }

    Widget toolbarRow = SafeArea(
      top: statusRow == null,
      bottom: false,
      child: toolbarContent,
    );

    // A large title in the strip's row takes the row with it as the content
    // scrolls, and hides it while its search is open.
    if (verticalBar != null) {
      toolbarRow = VerticalBarTitleRow(
        controller: largeTitleController,
        child: toolbarRow,
      );
    }

    Widget? effectiveBottom = bottom;
    if (effectiveBottom != null && minimizationProgress != null) {
      final bottomHeight = bottom!.preferredSize.height;
      effectiveBottom = ValueListenableBuilder<double>(
        valueListenable: minimizationProgress,
        child: effectiveBottom,
        builder: (context, progress, child) {
          final clamped = progress.clamp(0.0, 1.0);
          return ClipRect(
            clipBehavior: clamped > 0.001 ? Clip.hardEdge : Clip.none,
            child: Transform.translate(
              offset: Offset(0.0, -clamped * bottomHeight),
              child: child,
            ),
          );
        },
      );
    }

    final Widget barBody = effectiveBottom != null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [toolbarRow, effectiveBottom],
          )
        : toolbarRow;

    Widget content = (minimizationProgress != null && backgroundColor.a > 0)
        ? ValueListenableBuilder<double>(
            valueListenable: minimizationProgress,
            child: barBody,
            builder: (context, progress, child) {
              final visible = (1.0 - progress.clamp(0.0, 1.0)).clamp(0.0, 1.0);
              return ColoredBox(
                color: backgroundColor.withValues(
                  alpha: backgroundColor.a * visible,
                ),
                child: child,
              );
            },
          )
        : ColoredBox(
            color: backgroundColor,
            child: barBody,
          );

    // Wrap with default button settings if provided.
    if (buttonSettings != null) {
      content = DefaultButtonSettings(
        settings: buttonSettings!,
        child: content,
      );
    }

    final bool usesFullBlur = resolveGlassAppBarUsesFullBlur(
      surfaceStyle: surfaceStyle,
      backgroundColor: backgroundColor,
      glassStyle: GlassThemeData.of(context).style,
      inDuoStripOrStatusRow: inRow,
      scaffoldExplicitTopEdge:
          GlassScaffoldTopEdgePolicy.suppressesAutomaticFullBlurOf(context),
    );

    final ScrollController? effectiveScrollController =
        scrollController ?? largeTitleController?.scrollController;

    // Coordinate the optional iOS 27 scroll-under blurred surface with the
    // bar's GlassBackdropGroup and scoped Pass-1 hoisting: at scroll offset 0
    // (or non-fullBlur styles) bar buttons join an enclosing GlassScaffold
    // group and hoist into its single 2-copy slot; once the scroll-under blur
    // becomes visible (or when standalone), GlassAppBar isolates into its own
    // local hoisted GlassBackdropGroup above the blurred surface so buttons
    // sample the live blur AND still share 1 Pass-1 + 1 Pass-2 copy.
    return GlassAppBarBackdropHost(
      usesFullBlur: usesFullBlur,
      surfaceOverhang: resolveGlassAppBarSurfaceOverhang(
        toolbarHeight: _effectiveToolbarHeight,
        hasBottom: bottom != null,
        alwaysVisible: !automaticSurfaceVisibility,
      ),
      automaticSurfaceVisibility: automaticSurfaceVisibility,
      surfaceAppearanceExtent: surfaceAppearanceExtent,
      backdropBlurSigma: backdropBlurSigma,
      backdropTint: backdropTint,
      bottomBorder: bottomBorder,
      notificationPredicate: notificationPredicate,
      scrollController: effectiveScrollController,
      groupBackdrop: groupBackdrop,
      hasOpaqueBackground: backgroundColor.a > 0,
      content: content,
    );
  }

  /// Builds the title widget, optionally driven by [largeTitleController].
  ///
  /// Applies [CupertinoThemeData.navTitleTextStyle] and a [Semantics] header
  /// node — matching [CupertinoNavigationBar]'s internal behaviour so a plain
  /// [Text] widget automatically picks up correct Cupertino typography.
  ///
  /// Alignment (centred vs. leading) is handled by the caller ([build]), not
  /// here. This method is responsible only for styling and the optional
  /// collapse-controller opacity animation.
  ///
  /// With a controller the result is wrapped in an internal reveal widget so
  /// only the title's opacity, vertical offset, and blur animate when the
  /// collapse handover threshold is crossed, without rebuilding the bar or the
  /// title widget itself during scroll.
  ///
  /// In iPhone Duo's vertical bar strip ([inStrip]) a large title is drawn
  /// here rather than in the scroll view, in the large title's weight at
  /// [VerticalBarTitleRow.largeTitleFontSize], and there is no inline title to
  /// fade in: natively the row scrolls away with the content and nothing
  /// replaces it.
  Widget _buildTitle(BuildContext context, {bool inStrip = false}) {
    final largeInStrip = inStrip && largeTitleController != null;
    final textTheme = CupertinoTheme.of(context).textTheme;

    Widget styleTitleWidget(Widget? resolvedTitle) {
      if (resolvedTitle == null) return const SizedBox.shrink();
      const stockTextTheme = CupertinoTextThemeData();
      final resolvedTitleStyle = largeInStrip
          ? resolveCupertinoChromeTextStyle(
              context,
              stock: stockTextTheme.navLargeTitleTextStyle,
              themeStyle: textTheme.navLargeTitleTextStyle,
              fontSizeOverride: VerticalBarTitleRow.largeTitleFontSize,
            )
          : resolveCupertinoChromeTextStyle(
              context,
              stock: stockTextTheme.navTitleTextStyle,
              themeStyle: textTheme.navTitleTextStyle,
            );
      return DefaultTextStyle(
        style: resolvedTitleStyle,
        // iOS navigation titles are a single truncated line — they never
        // wrap, however little room the bar items leave them.
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        // A level-1 heading: iOS reads the header trait from `headingLevel`
        // only, and macOS and Android from `header`.
        child: Semantics(header: true, headingLevel: 1, child: resolvedTitle),
      );
    }

    final Widget styledTitle;
    if (title != null) {
      styledTitle = styleTitleWidget(title);
    } else {
      final ancestorTitle = GlassNavigationTitleScope.maybeTitleOf(context);
      if (ancestorTitle != null) {
        styledTitle = styleTitleWidget(Text(ancestorTitle));
      } else {
        final scopeNotifier =
            GlassNavigationTitleScope.maybeNotifierOf(context);
        if (scopeNotifier != null) {
          styledTitle = ValueListenableBuilder<String?>(
            valueListenable: scopeNotifier,
            builder: (context, scopedTitle, _) => styleTitleWidget(
              scopedTitle != null ? Text(scopedTitle) : null,
            ),
          );
        } else {
          styledTitle = const SizedBox.shrink();
        }
      }
    }

    final Widget materializedTitle = Builder(
      builder: (titleContext) => GlassMaterializeScope.wrapContent(
        titleContext,
        styledTitle,
      ),
    );

    if (largeTitleController == null || largeInStrip) return materializedTitle;

    return _LargeTitleInlineReveal(
      controller: largeTitleController!,
      child: materializedTitle,
    );
  }
}

/// Animates the inline navigation bar title in and out when the paired
/// [GlassLargeTitle] crosses the collapse handover threshold.
///
/// Mirrors live iOS 27.0 UIKit (`HostedViewWrapper`): crossing the threshold
/// triggers a critically damped spring (`440 ms` reveal / `670 ms` dismiss)
/// that drives opacity (`0 ↔ 1`), vertical glide (`+15 pt ↔ 0 pt`), and
/// gaussian blur (`4.0 ↔ 0.0` sigma) in lockstep. At rest (`0.0` or `1.0`),
/// the ticker is idle and no offscreen `OpacityLayer` or `ImageFilterLayer` is
/// composited.
class _LargeTitleInlineReveal extends StatefulWidget {
  const _LargeTitleInlineReveal({
    required this.controller,
    required this.child,
  });

  final GlassLargeTitleController controller;
  final Widget child;

  @override
  State<_LargeTitleInlineReveal> createState() =>
      _LargeTitleInlineRevealState();
}

class _LargeTitleInlineRevealState extends State<_LargeTitleInlineReveal>
    with SingleTickerProviderStateMixin {
  late bool _visible;
  late int _seenResetEpoch;
  late final AnimationController _anim;
  bool _reduceMotion = false;
  bool _snapScheduled = false;

  @override
  void initState() {
    super.initState();
    _seenResetEpoch = largeTitleResetEpoch(widget.controller);
    _visible = isLargeTitleInlineVisible(
      widget.controller,
      widget.controller.collapseProgress,
    );
    _anim = AnimationController.unbounded(
      vsync: this,
      value: _visible ? 1.0 : 0.0,
    );
    widget.controller.addListener(_onControllerChanged);
    addLargeTitleAttachmentListener(widget.controller, _onAttachmentChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
  }

  @override
  void didUpdateWidget(_LargeTitleInlineReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      removeLargeTitleAttachmentListener(
        oldWidget.controller,
        _onAttachmentChanged,
      );
      widget.controller.addListener(_onControllerChanged);
      addLargeTitleAttachmentListener(widget.controller, _onAttachmentChanged);
      _seenResetEpoch = largeTitleResetEpoch(widget.controller);
      final next = isLargeTitleInlineVisible(
        widget.controller,
        widget.controller.collapseProgress,
      );
      _visible = next;
      _anim.stop();
      _anim.value = next ? 1.0 : 0.0;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    removeLargeTitleAttachmentListener(widget.controller, _onAttachmentChanged);
    _anim.dispose();
    super.dispose();
  }

  void _onAttachmentChanged() {
    if (!mounted) return;
    if (widget.controller.showInlineTitleWhenDetached &&
        !hasLargeTitleAttached(widget.controller) &&
        _anim.isAnimating) {
      // Stop the spring ticker immediately so it never ticks invisibly while
      // the detached override is showing the inline title at full opacity,
      // then snap _anim.value to rest so re-attaching later cannot resume
      // stale mid-flight values.
      _anim.stop();
      _scheduleAnimSnapToRest();
    }
  }

  void _scheduleAnimSnapToRest() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_snapScheduled) return;
      _snapScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _snapScheduled = false;
        if (!mounted || _anim.isAnimating) return;
        final rest = _visible ? 1.0 : 0.0;
        if (_anim.value != rest) {
          _anim.value = rest;
        }
      });
    } else {
      if (_anim.isAnimating) return;
      final rest = _visible ? 1.0 : 0.0;
      if (_anim.value != rest) {
        _anim.value = rest;
      }
    }
  }

  void _onControllerChanged() {
    final next = isLargeTitleInlineVisible(
      widget.controller,
      widget.controller.collapseProgress,
    );
    final currentEpoch = largeTitleResetEpoch(widget.controller);
    if (widget.controller.showInlineTitleWhenDetached &&
        !hasLargeTitleAttached(widget.controller)) {
      final wasAnimating = _anim.isAnimating;
      if (wasAnimating) _anim.stop();
      final changed =
          currentEpoch != _seenResetEpoch || next != _visible || wasAnimating;
      _seenResetEpoch = currentEpoch;
      _visible = next;
      final rest = next ? 1.0 : 0.0;
      if (_anim.value != rest) {
        _anim.value = rest;
      }
      if (changed && mounted) setState(() {});
      return;
    }
    if (currentEpoch != _seenResetEpoch) {
      _seenResetEpoch = currentEpoch;
      _visible = next;
      _anim.stop();
      _anim.value = next ? 1.0 : 0.0;
      if (mounted) setState(() {});
      return;
    }
    if (next == _visible) return;
    final start = _anim.isAnimating ? _anim.value : (_visible ? 1.0 : 0.0);
    final velocity = _anim.isAnimating ? _anim.velocity : 0.0;
    _visible = next;
    if (!mounted) return;
    // Update semantics visibility synchronously so the single-heading invariant
    // with GlassLargeTitle holds on the exact threshold-crossing frame.
    setState(() {});
    final target = next ? 1.0 : 0.0;
    if (_reduceMotion) {
      _anim.value = start.clamp(0.0, 1.0);
      _anim.animateTo(
        target,
        duration: GlassDefaults.animationDurationFast,
        curve: Curves.easeOut,
      );
      return;
    }
    final spring =
        next ? largeTitleInlineRevealSpring : largeTitleInlineDismissSpring;
    _anim.animateWith(
      SpringSimulation(
        spring,
        start,
        target,
        velocity,
        tolerance: largeTitleInlineSpringTolerance,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    return AnimatedBuilder(
      animation: _anim,
      child: widget.child,
      builder: (context, child) {
        final t = _anim.isAnimating
            ? _anim.value.clamp(0.0, 1.0)
            : (_visible ? 1.0 : 0.0);
        final dy = reduceMotion || t == 0.0 || t == 1.0
            ? 0.0
            : largeTitleInlineOffsetY * (1.0 - t);
        final sigma = reduceMotion || t == 0.0 || t == 1.0
            ? 0.0
            : largeTitleInlineBlurSigma * (1.0 - t);
        return _LargeTitleInlineRenderGate(
          controller: widget.controller,
          syncedResetEpoch: _seenResetEpoch,
          visible: _visible,
          opacity: t,
          offsetY: dy,
          blurSigma: sigma,
          child: child,
        );
      },
    );
  }
}

/// Single-child render-object gate that synchronously reconciles inline title
/// visibility, scroll-handover paint effects, hit-testing, and heading
/// semantics when [GlassLargeTitle] mounts, unmounts, or resets on remount.
///
/// Mounting the title widget once preserves [GlobalKey]s and child [State]
/// across detached ↔ attached transitions and controller swaps while preventing
/// any 1-frame duplicate-heading or blank-bar flash without calling `setState`
/// during the build phase.
class _LargeTitleInlineRenderGate extends SingleChildRenderObjectWidget {
  const _LargeTitleInlineRenderGate({
    required this.controller,
    required this.syncedResetEpoch,
    required this.visible,
    required this.opacity,
    required this.offsetY,
    required this.blurSigma,
    super.child,
  });

  final GlassLargeTitleController controller;
  final int syncedResetEpoch;
  final bool visible;
  final double opacity;
  final double offsetY;
  final double blurSigma;

  @override
  _RenderLargeTitleInlineGate createRenderObject(BuildContext context) =>
      _RenderLargeTitleInlineGate(
        controller: controller,
        syncedResetEpoch: syncedResetEpoch,
        visible: visible,
        opacity: opacity,
        offsetY: offsetY,
        blurSigma: blurSigma,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLargeTitleInlineGate renderObject,
  ) {
    renderObject
      ..controller = controller
      ..syncedResetEpoch = syncedResetEpoch
      ..visible = visible
      ..opacity = opacity
      ..offsetY = offsetY
      ..blurSigma = blurSigma;
  }
}

class _RenderLargeTitleInlineGate extends RenderProxyBox {
  _RenderLargeTitleInlineGate({
    required GlassLargeTitleController controller,
    required int syncedResetEpoch,
    required bool visible,
    required double opacity,
    required double offsetY,
    required double blurSigma,
  })  : _controller = controller,
        _syncedResetEpoch = syncedResetEpoch,
        _visible = visible,
        _opacity = opacity,
        _offsetY = offsetY,
        _blurSigma = blurSigma;

  final LayerHandle<OpacityLayer> _opacityLayer = LayerHandle<OpacityLayer>();
  final LayerHandle<ImageFilterLayer> _filterLayer =
      LayerHandle<ImageFilterLayer>();

  GlassLargeTitleController _controller;
  int _syncedResetEpoch;
  bool _visible;
  double _opacity;
  double _offsetY;
  double _blurSigma;

  set controller(GlassLargeTitleController value) {
    if (identical(_controller, value)) return;
    if (attached) {
      removeLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    }
    _controller = value;
    if (attached) {
      addLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    }
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  set syncedResetEpoch(int value) {
    if (_syncedResetEpoch == value) return;
    _syncedResetEpoch = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  set visible(bool value) {
    if (_visible == value) return;
    _visible = value;
    markNeedsSemanticsUpdate();
  }

  set opacity(double value) {
    if (_opacity == value) return;
    final hadLayers = _needsEffectLayers;
    _opacity = value;
    if (hadLayers != _needsEffectLayers) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  set offsetY(double value) {
    if (_offsetY == value) return;
    _offsetY = value;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  set blurSigma(double value) {
    if (_blurSigma == value) return;
    final hadLayers = _needsEffectLayers;
    _blurSigma = value;
    if (hadLayers != _needsEffectLayers) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    addLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
  }

  @override
  void detach() {
    removeLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    super.detach();
  }

  @override
  void dispose() {
    _opacityLayer.layer = null;
    _filterLayer.layer = null;
    super.dispose();
  }

  void _onAttachmentChanged() {
    if (_isDetached) {
      // Snap cached mid-spring fields to rest so re-attaching later without a
      // rebuild never exposes frozen mid-flight opacity, offset, or blur.
      final restVisible = _hasPendingReset
          ? isLargeTitleInlineVisible(_controller, _controller.collapseProgress)
          : _visible;
      _opacity = restVisible ? 1.0 : 0.0;
      _offsetY = 0.0;
      _blurSigma = 0.0;
    }
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  bool get _isDetached =>
      _controller.showInlineTitleWhenDetached &&
      !hasLargeTitleAttached(_controller);

  bool get _hasPendingReset =>
      largeTitleResetEpoch(_controller) != _syncedResetEpoch;

  bool get _effectiveVisible {
    if (_isDetached) return true;
    if (_hasPendingReset) {
      return isLargeTitleInlineVisible(
        _controller,
        _controller.collapseProgress,
      );
    }
    return _visible;
  }

  double get _effectiveOpacity {
    if (_isDetached) return 1.0;
    if (_hasPendingReset) return _effectiveVisible ? 1.0 : 0.0;
    return _opacity;
  }

  double get _effectiveOffsetY =>
      (_isDetached || _hasPendingReset) ? 0.0 : _offsetY;

  double get _effectiveBlurSigma =>
      (_isDetached || _hasPendingReset) ? 0.0 : _blurSigma;

  int get _alpha =>
      _isDetached ? 255 : (_effectiveOpacity * 255.0).round().clamp(0, 255);

  bool get _needsEffectLayers {
    if (_isDetached || _hasPendingReset) return false;
    final alpha = _alpha;
    if (alpha <= 0) return false;
    return alpha < 255 || _effectiveBlurSigma > largeTitleInlineBlurThreshold;
  }

  @override
  bool get alwaysNeedsCompositing => _needsEffectLayers;

  @override
  bool paintsChild(RenderObject child) => _alpha > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_isDetached) {
      _opacityLayer.layer = null;
      _filterLayer.layer = null;
      context.paintChild(child, offset);
      return;
    }
    final alpha = _alpha;
    if (alpha <= 0) {
      _opacityLayer.layer = null;
      _filterLayer.layer = null;
      return;
    }
    final paintOffset = offset + Offset(0.0, _effectiveOffsetY);
    final sigma = _effectiveBlurSigma;
    final blurActive = sigma > largeTitleInlineBlurThreshold;

    void paintContent(PaintingContext ctx, Offset off) {
      if (blurActive) {
        final blurLayer = _filterLayer.layer ??= ImageFilterLayer();
        blurLayer.imageFilter = ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.decal,
        );
        ctx.pushLayer(blurLayer, (c, o) => c.paintChild(child, o), off);
      } else {
        _filterLayer.layer = null;
        ctx.paintChild(child, off);
      }
    }

    if (alpha >= 255) {
      _opacityLayer.layer = null;
      paintContent(context, paintOffset);
    } else {
      _opacityLayer.layer = context.pushOpacity(
        paintOffset,
        alpha,
        paintContent,
        oldLayer: _opacityLayer.layer,
      );
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_alpha <= 0) return false;
    return super.hitTest(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final dy = _effectiveOffsetY;
    if (dy == 0.0) return super.hitTestChildren(result, position: position);
    return result.addWithPaintOffset(
      offset: Offset(0.0, dy),
      position: position,
      hitTest: (result, transformed) {
        return super.hitTestChildren(result, position: transformed);
      },
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final dy = _effectiveOffsetY;
    if (dy != 0.0) {
      transform.translateByDouble(0.0, dy, 0.0, 1.0);
    }
    super.applyPaintTransform(child, transform);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_effectiveVisible) return;
    super.visitChildrenForSemantics(visitor);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(FlagProperty(
      'effectiveVisible',
      value: _effectiveVisible,
      ifTrue: 'visible',
      ifFalse: 'hidden',
    ));
    properties.add(DoubleProperty('effectiveOpacity', _effectiveOpacity));
    properties.add(DoubleProperty('effectiveOffsetY', _effectiveOffsetY));
    properties.add(DoubleProperty('effectiveBlurSigma', _effectiveBlurSigma));
  }
}

/// An [InheritedWidget] that provides default [LiquidGlassSettings] for
/// descendant glass buttons.
///
/// Used by [GlassAppBar] to pass `buttonSettings` down the tree. Buttons
/// that don't specify their own `settings` can inherit these defaults.
///
/// To read the nearest ancestor's settings:
/// ```dart
/// final settings = DefaultButtonSettings.of(context);
/// ```
class DefaultButtonSettings extends InheritedWidget {
  /// Creates a default button settings scope.
  const DefaultButtonSettings({
    super.key,
    required this.settings,
    required super.child,
  });

  /// The default glass settings for descendant buttons.
  final LiquidGlassSettings settings;

  /// Returns the settings from the nearest [DefaultButtonSettings] ancestor,
  /// or `null` if none exists.
  static LiquidGlassSettings? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DefaultButtonSettings>()
        ?.settings;
  }

  @override
  bool updateShouldNotify(DefaultButtonSettings oldWidget) =>
      settings != oldWidget.settings;
}

// ─────────────────────────────────────────────────────────────────────────────
// Toolbar layout
// ─────────────────────────────────────────────────────────────────────────────

/// Identifies each child slot in [_ToolbarLayout].
enum _ToolbarSlot { leading, title, actions }

/// A [MultiChildLayoutDelegate] that matches Apple's
/// `_CupertinoNavigationBarLayout` semantics:
///
/// * **Leading** — laid out at its natural size, pinned to the logical-start
///   edge (left in LTR, right in RTL).
/// * **Actions** — laid out at their natural size, pinned to the logical-end
///   edge.
/// * **Title (centred)** — constrained to
///   `barWidth − 2 × max(leadingWidth, actionsWidth)`, then positioned so its
///   centre coincides with `barWidth / 2`.  The equal-margin constraint
///   guarantees the title cannot overlap either button even when the sides
///   are asymmetric.
/// * **Title (leading-aligned)** — constrained to the space between the
///   leading widget and the actions widget (with an 8 px logical-start gap),
///   then pinned to the logical-start edge of that space.
///
/// RTL is handled explicitly via [textDirection]; no assumptions are made
/// about screen vs. logical coordinates.
class _ToolbarLayout extends MultiChildLayoutDelegate {
  _ToolbarLayout({
    required this.centerTitle,
    required this.textDirection,
    this.pinned = false,
  });

  final bool centerTitle;
  final TextDirection textDirection;
  final bool pinned;

  /// Horizontal gap between the leading widget and the title.
  static const double _titleGap = 8.0;

  bool get _isLTR => textDirection == TextDirection.ltr;

  /// Returns the y-offset that vertically centres [child] inside [parent].
  static double _centreY(Size parent, Size child) =>
      ((parent.height - child.height) / 2.0).clamp(0.0, parent.height);

  @override
  void performLayout(Size size) {
    double leadingWidth = 0.0;
    double actionsWidth = 0.0;
    final slotConstraints = pinned
        ? BoxConstraints(maxWidth: size.width)
        : BoxConstraints.loose(size);

    // ── Leading ──────────────────────────────────────────────────────────────
    if (hasChild(_ToolbarSlot.leading)) {
      final Size ls = layoutChild(
        _ToolbarSlot.leading,
        slotConstraints,
      );
      leadingWidth = ls.width;
      positionChild(
        _ToolbarSlot.leading,
        Offset(
          _isLTR ? 0.0 : size.width - ls.width,
          _centreY(size, ls),
        ),
      );
    }

    // ── Actions ──────────────────────────────────────────────────────────────
    if (hasChild(_ToolbarSlot.actions)) {
      final Size as = layoutChild(
        _ToolbarSlot.actions,
        slotConstraints,
      );
      actionsWidth = as.width;
      positionChild(
        _ToolbarSlot.actions,
        Offset(
          _isLTR ? size.width - as.width : 0.0,
          _centreY(size, as),
        ),
      );
    }

    // ── Title ─────────────────────────────────────────────────────────────────
    if (!hasChild(_ToolbarSlot.title)) return;

    if (centerTitle) {
      // Equal-margin constraint: widen the narrower side so both margins
      // equal the larger one.  This prevents the centred title from ever
      // reaching either button group.
      final double sideWidth = math.max(leadingWidth, actionsWidth);
      final double maxWidth = math.max(0.0, size.width - 2.0 * sideWidth);

      final Size ts = layoutChild(
        _ToolbarSlot.title,
        BoxConstraints(maxWidth: maxWidth, maxHeight: size.height),
      );

      // Centre on the full bar width (not just the constrained zone).
      positionChild(
        _ToolbarSlot.title,
        Offset(
          (size.width - ts.width) / 2.0,
          _centreY(size, ts),
        ),
      );
    } else {
      // Leading-aligned: title occupies the space between the two side widgets
      // with an 8 px gap when adjacent to a leading or action widget.
      //
      // In both LTR and RTL:
      //   - leading is positioned at the logical-start edge (0 in LTR, width - leadingWidth in RTL).
      //   - actions is positioned at the logical-end edge (width - actionsWidth in LTR, 0 in RTL).
      final double startOccupied = leadingWidth;
      final double endOccupied = actionsWidth;
      final double startGap = startOccupied > 0 ? _titleGap : 0.0;
      final double endGap = endOccupied > 0 ? _titleGap : 0.0;
      final double maxWidth = math.max(
        0.0,
        size.width - startOccupied - startGap - endOccupied - endGap,
      );

      final Size ts = layoutChild(
        _ToolbarSlot.title,
        BoxConstraints(maxWidth: maxWidth, maxHeight: size.height),
      );

      // Pin to logical-start edge (left in LTR, right in RTL).
      final double titleX = _isLTR
          ? startOccupied + startGap
          : size.width - startOccupied - startGap - ts.width;

      positionChild(
        _ToolbarSlot.title,
        Offset(titleX, _centreY(size, ts)),
      );
    }
  }

  @override
  bool shouldRelayout(_ToolbarLayout old) =>
      old.centerTitle != centerTitle ||
      old.textDirection != textDirection ||
      old.pinned != pinned;
}

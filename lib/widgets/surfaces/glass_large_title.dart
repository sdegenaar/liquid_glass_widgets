import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../constants/glass_defaults.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/widgets/surfaces/large_title_handover.dart';
import '../../src/widgets/surfaces/nav_text_style_resolver.dart';
import '../../src/widgets/surfaces/vertical_bar_reservation.dart';
import '../../src/widgets/surfaces/vertical_bar_title_row.dart';
import '../../types/glass_quality.dart';
import '../interactive/glass_button.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_isolation_scope.dart';
import 'glass_app_bar.dart';
import 'glass_vertical_bar.dart';

// =============================================================================
// GlassLargeTitleController
// =============================================================================

/// Coordinates the large-title + search-bar collapse animation between
/// [GlassLargeTitle] and [GlassAppBar].
///
/// Create one instance per screen, pass it to both widgets, and dispose it in
/// your `State.dispose()`. The controller owns the [ScrollController] — callers
/// attach it to their [CustomScrollView] via [scrollController].
///
/// ## Two-phase iOS 26 collapse
///
/// **Phase 1** — large title fades out over the first `~52pt` of scroll.
/// Driven by [collapseProgress].
///
/// **Phase 2** — search bar (when provided to [GlassLargeTitle]) collapses
/// immediately after the title, over the next `~44pt`. Driven by
/// [searchBarCollapseProgress].
///
/// ```dart
/// class _MyScreenState extends State<MyScreen> {
///   final _titleController = GlassLargeTitleController();
///
///   @override
///   void dispose() {
///     _titleController.dispose();
///     super.dispose();
///   }
///
///   @override
///   Widget build(BuildContext context) => GlassScaffold(
///     appBar: GlassAppBar(
///       title: Text('Chats'),
///       largeTitleController: _titleController,
///     ),
///     body: CustomScrollView(
///       controller: _titleController.scrollController,
///       slivers: [
///         GlassLargeTitle(
///           text: 'Chats',
///           controller: _titleController,
///           searchBar: GlassSearchBar(placeholder: 'Search'),
///         ),
///         // ... content slivers
///       ],
///     ),
///   );
/// }
/// ```
class GlassLargeTitleController extends ChangeNotifier {
  /// Creates a controller.
  ///
  /// [collapseTitleHeight] — scroll distance (logical pixels) over which the
  /// large title fully collapses. Defaults to `52.0` (iOS 26 spec). Overridden
  /// automatically by [GlassLargeTitle] after its first layout.
  ///
  /// [searchBarHeight] — scroll distance over which the search bar collapses
  /// after the title collapse completes. Defaults to `44.0` (standard iOS
  /// search bar height). Overridden automatically by [GlassLargeTitle] after
  /// first layout when a `searchBar` is provided.
  ///
  /// [showInlineTitleWhenDetached] — when `true`, a paired [GlassAppBar]
  /// shows its inline title (and heading semantics) whenever no
  /// [GlassLargeTitle] is mounted for this controller, such as while the page
  /// shows a loading or empty state. Defaults to `false`.
  GlassLargeTitleController({
    double collapseTitleHeight = 52.0,
    double searchBarHeight = 44.0,
    this.showInlineTitleWhenDetached = false,
  })  : _collapseTitleHeight = collapseTitleHeight,
        _searchBarHeight = searchBarHeight {
    _scrollController = ScrollController(
      onAttach: _onPositionAttached,
      onDetach: _onPositionDetached,
    );
    _scrollController.addListener(_onScroll);
  }

  /// Whether a paired [GlassAppBar] shows its inline title when no
  /// [GlassLargeTitle] is currently mounted for this controller.
  final bool showInlineTitleWhenDetached;

  late final ScrollController _scrollController;
  bool _disposed = false;

  void _notifyAttachmentListeners() {
    if (_disposed) return;
    notifyLargeTitleAttachmentListeners(this);
  }

  void _attachTitle(Object owner) {
    if (_disposed) return;
    if (attachLargeTitle(this, owner)) _notifyAttachmentListeners();
  }

  void _detachTitle(Object owner) {
    if (_disposed) return;
    if (detachLargeTitle(this, owner)) _notifyAttachmentListeners();
  }

  // Both mutable — overridden by self-measurement from GlassLargeTitle.
  double _collapseTitleHeight;
  double _searchBarHeight;

  double _collapseProgress = 0.0;
  double _searchBarCollapseProgress = 0.0;

  // Raw offset for overscroll rubber-band stretch. May be negative on iOS.
  double _rawScrollOffset = 0.0;

  bool _searchPresented = false;

  /// The [ScrollController] to attach to your [CustomScrollView].
  ScrollController get scrollController => _scrollController;

  /// Title collapse progress in the range `[0.0, 1.0]`.
  ///
  /// - `0.0` — large title fully visible, bar title invisible.
  /// - `1.0` — large title fully hidden, bar title fully visible (Phase 1 done).
  double get collapseProgress => _collapseProgress;

  /// Search bar collapse progress in the range `[0.0, 1.0]`.
  ///
  /// Starts from `0.0` only **after** [collapseProgress] reaches `1.0`
  /// (Phase 2 begins after Phase 1 completes).
  ///
  /// - `0.0` — search bar fully visible.
  /// - `1.0` — search bar fully collapsed behind the navigation bar.
  ///
  /// Only meaningful when a `searchBar` is provided to [GlassLargeTitle].
  double get searchBarCollapseProgress => _searchBarCollapseProgress;

  /// Raw scroll offset including negative values during iOS rubber-band overscroll.
  ///
  /// Used internally by [GlassLargeTitle] to drive the stretch scale animation
  /// when the user pulls down past the top of the list.
  double get rawScrollOffset => _rawScrollOffset;

  /// Calibrates the title collapse distance to the actual rendered height.
  ///
  /// Called automatically by [GlassLargeTitle] after first layout. You do not
  /// normally need to call this yourself.
  void reportMeasuredHeight(double height) {
    if (!height.isFinite || height <= 0) return;
    if (height != _collapseTitleHeight) {
      _collapseTitleHeight = height;
      _updateState();
    } else if (_scrollController.positions.length == 1) {
      _updateState();
    }
  }

  /// Whether [GlassLargeTitle]'s search field is open in iPhone Duo's vertical
  /// bar strip.
  ///
  /// In the strip the search bar leaves the scroll view for a magnifier at the
  /// bottom of the strip, and opening it hides the navigation bar — the title
  /// row and the pinned chrome — for as long as it is open, as `searchable`
  /// does natively. Always false outside the strip.
  bool get isSearchPresented => _searchPresented;

  /// Records whether the search field is open in the vertical bar strip.
  ///
  /// Called by [GlassLargeTitle] as its magnifier and ✕ are tapped. You do not
  /// normally need to call this yourself.
  void reportSearchPresented(bool presented) {
    if (presented == _searchPresented) return;
    _searchPresented = presented;
    notifyListeners();
  }

  /// Calibrates the search bar collapse distance to the actual rendered height.
  ///
  /// Called automatically by [GlassLargeTitle] after first layout when a
  /// `searchBar` widget is provided. You do not normally need to call this.
  void reportSearchBarHeight(double height) {
    if (!height.isFinite || height <= 0) return;
    if (height != _searchBarHeight) {
      _searchBarHeight = height;
      _updateState();
    }
  }

  void _onPositionAttached(ScrollPosition position) {
    if (_disposed || _scrollController.positions.length != 1) return;
    _syncFromSolePosition(position);
  }

  void _onPositionDetached(ScrollPosition position) {
    if (_disposed) return;
    // ScrollController.detach invokes onDetach BEFORE removing `position`
    // from `positions`, so a 2 -> 1 transition observes 2 positions here.
    final remaining = [
      for (final p in _scrollController.positions)
        if (!identical(p, position)) p,
    ];
    if (remaining.length != 1) return;
    _syncFromSolePosition(remaining.single);
  }

  void _syncFromSolePosition(ScrollPosition position) {
    final offset = position.hasPixels
        ? position.pixels
        : _scrollController.initialScrollOffset;
    final newTitleProgress = (offset / _collapseTitleHeight).clamp(0.0, 1.0);
    final searchOffset = offset - _collapseTitleHeight;
    final newSearchProgress = _searchBarHeight > 0
        ? (searchOffset / _searchBarHeight).clamp(0.0, 1.0)
        : 0.0;
    resetLargeTitleInlineVisible(this, newTitleProgress);
    _rawScrollOffset = offset;
    _collapseProgress = newTitleProgress;
    _searchBarCollapseProgress = newSearchProgress;
    bumpLargeTitleResetEpoch(this);
    _notifyAttachmentListeners();
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  void _onScroll() {
    // Fires in the gesture/animation phase — always before the build phase.
    // Safe to call notifyListeners() synchronously here.
    _updateState();
  }

  void _updateState() {
    if (_scrollController.positions.length != 1) return;
    _updateStateForPosition(_scrollController.positions.single);
  }

  void _updateStateForPosition(ScrollPosition position) {
    if (!position.hasPixels) return;
    final offset = position.pixels;

    // Phase 1: large title collapses over first window.
    final newTitleProgress = (offset / _collapseTitleHeight).clamp(0.0, 1.0);

    // Phase 2: search bar collapses in the second window,
    // starting exactly where Phase 1 ends.
    final searchOffset = offset - _collapseTitleHeight;
    final newSearchProgress = _searchBarHeight > 0
        ? (searchOffset / _searchBarHeight).clamp(0.0, 1.0)
        : 0.0;

    // Notify on collapseProgress change, searchBar change, or overscroll
    // (negative offsets keep collapseProgress at 0 but change stretch scale).
    final overscrollChanged = offset < 0 && offset != _rawScrollOffset;
    final changed = newTitleProgress != _collapseProgress ||
        newSearchProgress != _searchBarCollapseProgress ||
        overscrollChanged;

    _rawScrollOffset = offset;
    _collapseProgress = newTitleProgress;
    _searchBarCollapseProgress = newSearchProgress;
    updateLargeTitleInlineVisible(this, newTitleProgress);

    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    disposeLargeTitleHandoverState(this);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }
}

// =============================================================================
// GlassLargeTitle
// =============================================================================

/// A sliver widget that renders a large 34pt iOS 26 navigation title (and
/// optionally an inline search bar) which collapse smoothly as the user scrolls.
///
/// Drop it as the **first sliver** in your [CustomScrollView]. Pair with
/// [GlassLargeTitleController] and pass the same controller to
/// [GlassAppBar.largeTitleController] to automatically cross-fade the
/// inline bar title.
///
/// ## iOS 26 fidelity
///
/// - **Typography:** 34pt, w700, -0.5 letter-spacing — exact iOS 26 spec.
/// - **Two-phase collapse:** Large title fades first (Phase 1), then the
///   search bar collapses under the nav bar (Phase 2) — matching iOS 26's
///   `UINavigationItem.searchController` behaviour.
/// - **Fade curve:** `Curves.easeIn` on title, `Curves.easeIn` on search bar.
/// - **Overscroll stretch:** Title scales up slightly on rubber-band pull,
///   matching iOS 26's `UINavigationBar` large-title elastic stretch.
/// - **Accessibility:** The title is a level-1 heading, so VoiceOver's
///   headings rotor finds it, and it wraps at large text sizes rather than
///   being cut off. Halfway through the collapse, as the bar title of a
///   [GlassAppBar] sharing the [controller] starts to fade in, the large title
///   leaves the semantics tree, so the title is read once, from the bar.
/// - **Self-measuring:** Reports rendered heights to the controller after
///   first layout — correct collapse timing under all Dynamic Type settings.
/// - **iPhone Duo:** In the vertical bar strip ([GlassVerticalBar]) the title
///   leaves the scroll view for the title row at the top of the content, at
///   28pt in its large weight, where the [GlassAppBar.pinned] sharing the
///   [controller] draws it. This sliver keeps its place, so the content below starts where
///   it does natively, and the row scrolls away with it. A [searchBar] becomes
///   a magnifier at the bottom of the strip; see [searchBar].
///
/// ## Basic usage — title only
///
/// ```dart
/// GlassLargeTitle(
///   text: 'Chats',
///   controller: _titleController,
/// )
/// ```
///
/// ## With search bar — two-phase iOS 26 collapse
///
/// ```dart
/// GlassLargeTitle(
///   text: 'Messages',
///   controller: _titleController,
///   searchBar: GlassSearchBar(
///     placeholder: 'Search',
///     onChanged: (v) => _filter(v),
///   ),
/// )
/// ```
///
/// ## With trailing widget (avatar, action button)
///
/// ```dart
/// GlassLargeTitle(
///   text: 'Listen Now',
///   controller: _titleController,
///   trailing: CircleAvatar(child: Text('SD')),
/// )
/// ```
class GlassLargeTitle extends StatefulWidget {
  /// Creates a large-title sliver.
  ///
  /// [text] is the navigation title displayed using
  /// [CupertinoTextThemeData.navLargeTitleTextStyle] from the enclosing
  /// [CupertinoTheme] (`CupertinoSystemDisplay`, `34.0` pt, [FontWeight.w700],
  /// `+0.38` pt tracking, and [CupertinoColors.label] by default).
  /// [controller] coordinates the collapse animation with [GlassAppBar].
  /// [searchBar] is an optional search widget (e.g. `GlassSearchBar`) that
  /// collapses in Phase 2, after the large title is fully scrolled away.
  const GlassLargeTitle({
    required this.text,
    required this.controller,
    this.searchBar,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    this.padding = const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 8),
    this.searchBarPadding =
        const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 4),
    this.color,
    this.trailing,
    super.key,
  })  : _fontSize = fontSize,
        _fontWeight = fontWeight,
        _letterSpacing = letterSpacing;

  /// The navigation title text — should match the `title` passed to
  /// [GlassAppBar].
  final String text;

  /// The controller that drives the collapse animation and provides the
  /// [ScrollController] for your [CustomScrollView].
  final GlassLargeTitleController controller;

  /// Optional search widget displayed below the large title.
  ///
  /// Typically a [GlassSearchBar]. When provided, the widget collapses in
  /// **Phase 2** — after the large title has fully scrolled away — matching
  /// iOS 26's two-phase UINavigationBar search collapse behaviour.
  ///
  /// In iPhone Duo's vertical bar strip it leaves the scroll view, as
  /// `searchable` does natively: a magnifier sits at the bottom of the strip,
  /// and a tap on it opens this widget along the bottom of the content, with a
  /// ✕ in the strip that closes it again. The navigation bar hides while it is
  /// open ([GlassLargeTitleController.isSearchPresented]), and the field takes
  /// focus. The strip's field is 48pt tall, so a [GlassSearchBar] there
  /// should set its `height` to match.
  final Widget? searchBar;

  final double? _fontSize;
  final FontWeight? _fontWeight;
  final double? _letterSpacing;

  /// Font size of the large title.
  ///
  /// Returns the explicit constructor value when provided, or `34.0` (the
  /// stock [CupertinoTextThemeData.navLargeTitleTextStyle] size) when omitted.
  /// At build time, an omitted value resolves from the enclosing
  /// [CupertinoTheme]'s [CupertinoTextThemeData.navLargeTitleTextStyle].
  double get fontSize => _fontSize ?? 34.0;

  /// Font weight of the large title.
  ///
  /// Returns the explicit constructor value when provided, or
  /// [FontWeight.w700] when omitted. At build time, an omitted value resolves
  /// from the enclosing [CupertinoTheme]'s
  /// [CupertinoTextThemeData.navLargeTitleTextStyle].
  FontWeight get fontWeight => _fontWeight ?? FontWeight.w700;

  /// Letter spacing of the large title.
  ///
  /// Returns the explicit constructor value when provided, or `0.38` (Apple
  /// HIG's SF Pro Display tracking at 34pt) when omitted. At build time, an
  /// omitted value resolves from the enclosing [CupertinoTheme]'s
  /// [CupertinoTextThemeData.navLargeTitleTextStyle].
  double get letterSpacing => _letterSpacing ?? 0.38;

  /// Padding around the title row.
  ///
  /// Accepts any [EdgeInsetsGeometry] — pass [EdgeInsetsDirectional] for
  /// correct RTL mirroring (e.g. `EdgeInsetsDirectional.only(start: 32)`).
  /// Horizontal safe-area insets from [MediaQuery.paddingOf] (such as
  /// landscape notch or Dynamic Island margins) are added automatically on top
  /// of this value.
  ///
  /// Defaults to `EdgeInsetsDirectional.fromSTEB(24, 0, 24, 8)`, matching
  /// the iOS 26 large-title insets (start=24, end=24, bottom=8).
  final EdgeInsetsGeometry padding;

  /// Padding around the search bar, when [searchBar] is provided.
  ///
  /// Accepts any [EdgeInsetsGeometry] — pass [EdgeInsetsDirectional] for
  /// correct RTL mirroring. Horizontal safe-area insets from
  /// [MediaQuery.paddingOf] are added automatically on top of this value.
  ///
  /// Defaults to `EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 4)`,
  /// matching iOS 26's search bar insets under a large title.
  final EdgeInsetsGeometry searchBarPadding;

  /// Optional title text colour override.
  ///
  /// When `null`, resolves [CupertinoTextThemeData.navLargeTitleTextStyle]'s
  /// colour (defaulting to [CupertinoColors.label]) against the current
  /// [BuildContext], supporting [CupertinoDynamicColor] automatically.
  final Color? color;

  /// Optional widget at the trailing edge of the title row.
  ///
  /// Use for an avatar or action button (Apple Music / Podcasts pattern).
  /// Fades out with the same curve as the title text.
  final Widget? trailing;

  @override
  State<GlassLargeTitle> createState() => _GlassTitleSliverState();
}

class _GlassTitleSliverState extends State<GlassLargeTitle>
    with SingleTickerProviderStateMixin {
  // GlobalKeys for self-measuring both the title row and the search bar.
  final _titleKey = GlobalKey();
  final _searchBarKey = GlobalKey();
  bool _pendingMeasure = false;

  late bool _inlineVisible;
  late int _seenResetEpoch;
  late final AnimationController _handoverFade;

  /// Height of the search field the strip's magnifier opens, and of its ✕.
  static const double _stripSearchHeight =
      GlassVerticalBarMetrics.controlExtent;

  /// Width the open search field is capped at in a regular width, where
  /// natively it ends at the strip rather than spanning the content.
  static const double _stripSearchMaxWidth = 372.0;

  /// Sizes of the magnifier and ✕ glyphs, at which [CupertinoIcons.search]
  /// and [CupertinoIcons.xmark] span the native glyphs' 21pt and 17pt.
  static const double _stripSearchIconSize = 27.0;
  static const double _stripCloseIconSize = 25.5;

  /// Shows the strip's magnifier and search field in the route's overlay.
  final OverlayPortalController _stripSearch = OverlayPortalController()
    ..show();

  /// The field the strip's magnifier opens, focused as it opens.
  final FocusScopeNode _stripFieldScope =
      FocusScopeNode(debugLabel: 'GlassLargeTitle strip search');

  /// The strip, or null where the bars are horizontal.
  GlassVerticalBarData? _bar;

  @override
  void initState() {
    super.initState();
    widget.controller._attachTitle(this);
    _seenResetEpoch = largeTitleResetEpoch(widget.controller);
    _inlineVisible = isLargeTitleInlineVisible(
      widget.controller,
      widget.controller.collapseProgress,
    );
    _handoverFade = AnimationController(
      vsync: this,
      value: _inlineVisible ? 0.0 : 1.0,
      duration: largeTitleHandoverFadeDuration,
    );
    widget.controller.addListener(_onProgressChanged);
    _scheduleMeasure();
  }

  @override
  void activate() {
    super.activate();
    widget.controller._attachTitle(this);
  }

  @override
  void deactivate() {
    widget.controller._detachTitle(this);
    super.deactivate();
  }

  @override
  void didUpdateWidget(GlassLargeTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detachTitle(this);
      oldWidget.controller.removeListener(_onProgressChanged);
      widget.controller._attachTitle(this);
      widget.controller.addListener(_onProgressChanged);
      _seenResetEpoch = largeTitleResetEpoch(widget.controller);
      final next = isLargeTitleInlineVisible(
        widget.controller,
        widget.controller.collapseProgress,
      );
      _inlineVisible = next;
      _handoverFade.stop();
      _handoverFade.value = next ? 0.0 : 1.0;
      _scheduleMeasure();
    }
    if (oldWidget.text != widget.text ||
        oldWidget._fontSize != widget._fontSize ||
        oldWidget._fontWeight != widget._fontWeight ||
        oldWidget._letterSpacing != widget._letterSpacing ||
        oldWidget.padding != widget.padding ||
        oldWidget.trailing != widget.trailing ||
        oldWidget.searchBar != widget.searchBar) {
      _scheduleMeasure();
    }
  }

  bool _reduceMotion = false;
  TextScaler? _lastTextScaler;
  TextStyle? _lastNavLargeTitleStyle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    final scaler = MediaQuery.textScalerOf(context);
    final navStyle =
        CupertinoTheme.of(context).textTheme.navLargeTitleTextStyle;
    if (_lastTextScaler != null &&
        (scaler != _lastTextScaler || navStyle != _lastNavLargeTitleStyle)) {
      _scheduleMeasure();
    }
    _lastTextScaler = scaler;
    _lastNavLargeTitleStyle = navStyle;
    final bar = GlassVerticalBar.maybeOf(context);
    if (bar == _bar) return;
    // Moving in or out of the strip changes what the collapse measures, and
    // leaves any search the strip had open behind — closed after the frame,
    // as the controller's listeners rebuild.
    if ((bar == null) != (_bar == null)) {
      if (widget.controller.isSearchPresented) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.controller.reportSearchPresented(false);
        });
      }
      _scheduleMeasure();
    }
    _bar = bar;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onProgressChanged);
    _handoverFade.dispose();
    _stripFieldScope.dispose();
    super.dispose();
  }

  void _onProgressChanged() {
    if (!mounted) return;
    final currentEpoch = largeTitleResetEpoch(widget.controller);
    final resetChanged = currentEpoch != _seenResetEpoch;
    _seenResetEpoch = currentEpoch;
    final next = isLargeTitleInlineVisible(
      widget.controller,
      widget.controller.collapseProgress,
    );
    if (resetChanged) {
      _inlineVisible = next;
      _handoverFade.stop();
      _handoverFade.value = next ? 0.0 : 1.0;
    } else if (next != _inlineVisible) {
      _inlineVisible = next;
      if (_bar != null) {
        _handoverFade.stop();
        _handoverFade.value = next ? 0.0 : 1.0;
      } else {
        _handoverFade.animateTo(
          next ? 0.0 : 1.0,
          duration: _reduceMotion
              ? GlassDefaults.animationDurationFast
              : largeTitleHandoverFadeDuration,
          curve: _reduceMotion ? Curves.easeOut : Curves.easeInOut,
        );
      }
    }
    setState(() {});
  }

  void _scheduleMeasure() {
    if (_pendingMeasure) return;
    _pendingMeasure = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingMeasure = false;
      _measureAndReport();
    });
  }

  void _measureAndReport() {
    if (!mounted) return;
    // In the strip the collapse is the row scrolling away, whatever the title
    // measures.
    if (_bar != null) {
      widget.controller
          .reportMeasuredHeight(VerticalBarTitleRow.collapseExtent);
      return;
    }

    // Measure title row height.
    final titleBox = _titleKey.currentContext?.findRenderObject() as RenderBox?;
    if (titleBox != null && titleBox.hasSize) {
      final h = titleBox.size.height;
      if (h > 0) widget.controller.reportMeasuredHeight(h);
    }

    // Measure search bar height (only when a searchBar is provided).
    if (widget.searchBar != null) {
      final searchBox =
          _searchBarKey.currentContext?.findRenderObject() as RenderBox?;
      if (searchBox != null && searchBox.hasSize) {
        final h = searchBox.size.height;
        if (h > 0) widget.controller.reportSearchBarHeight(h);
      }
    }
  }

  void _openStripSearch() {
    widget.controller.reportSearchPresented(true);
    // The field is only built once the overlay rebuilds; focus it after.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.controller.isSearchPresented) return;
      _stripFieldScope.requestFocus();
      _stripFieldScope.nextFocus();
    });
  }

  void _closeStripSearch() {
    _stripFieldScope.unfocus();
    widget.controller.reportSearchPresented(false);
  }

  /// The sliver in iPhone Duo's vertical bar strip.
  ///
  /// The title is drawn by the [GlassAppBar] in the row at the top of the
  /// content, so this keeps only its place: enough height that the content
  /// after it starts [VerticalBarTitleRow.contentTop] below the strip's
  /// [GlassVerticalBarData.rowTop] margin, however much the app has put above
  /// it.
  Widget _buildVertical(BuildContext context, GlassVerticalBarData bar) {
    final searchBar = widget.searchBar;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        // While the search is open the navigation bar is hidden, and the
        // content moves up into the row's place, as natively.
        final top = widget.controller.isSearchPresented
            ? bar.rowTop
            : bar.rowTop +
                VerticalBarTitleRow.contentTop -
                GlassVerticalBarMetrics.edgeMargin;
        Widget place = AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          height: math.max(0.0, top - constraints.precedingScrollExtent),
        );
        if (searchBar != null) {
          place = OverlayPortal(
            controller: _stripSearch,
            overlayChildBuilder: (context) => ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) =>
                  _buildStripSearch(context, bar, searchBar),
            ),
            child: place,
          );
        }
        return SliverToBoxAdapter(child: place);
      },
    );
  }

  /// The magnifier at the bottom of the strip, or the field it opens along
  /// the bottom of the content with a ✕ in its place.
  Widget _buildStripSearch(
    BuildContext context,
    GlassVerticalBarData bar,
    Widget searchBar,
  ) {
    const extent = _stripSearchHeight;
    final presented = widget.controller.isSearchPresented;
    final trailingStrip = bar.edge == GlassVerticalBarEdge.trailing;
    final outerInset = bar.width - GlassVerticalBarMetrics.inset - extent;
    final label = CupertinoColors.label.resolveFrom(context);
    final regular = VerticalBarTitleRow.regularWidth(context);
    // Isolated and premium, as the bars are: the overlay sits outside the
    // scaffold's bar scopes, and the iOS 27 material only renders at premium.
    return Positioned.fill(
      child: GlassIsolationScope(
        isolated: true,
        defaultQuality: GlassQuality.premium,
        child: Stack(
          children: [
            if (presented)
              PositionedDirectional(
                start: trailingStrip
                    ? (regular ? null : GlassVerticalBarMetrics.titleInset)
                    : bar.width,
                end: trailingStrip
                    ? bar.width
                    : (regular ? null : GlassVerticalBarMetrics.titleInset),
                width: regular ? _stripSearchMaxWidth : null,
                bottom: bar.bottom,
                height: extent,
                child: FocusScope(
                  node: _stripFieldScope,
                  child: Center(child: searchBar),
                ),
              ),
            PositionedDirectional(
              start: trailingStrip ? null : outerInset,
              end: trailingStrip ? outerInset : null,
              bottom: bar.bottom,
              child: VerticalBarBottomReservation(
                child: GlassButton(
                  onTap: presented ? _closeStripSearch : _openStripSearch,
                  label: presented ? 'Cancel' : 'Search',
                  width: extent,
                  height: extent,
                  shape: const LiquidOval(),
                  iconSize:
                      presented ? _stripCloseIconSize : _stripSearchIconSize,
                  icon: Icon(
                    presented ? CupertinoIcons.xmark : CupertinoIcons.search,
                    color: label,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextStyle _resolveTitleStyle(BuildContext context) =>
      resolveCupertinoChromeTextStyle(
        context,
        stock: const CupertinoTextThemeData().navLargeTitleTextStyle,
        themeStyle: CupertinoTheme.of(context).textTheme.navLargeTitleTextStyle,
        fontSizeOverride: widget._fontSize,
        fontWeightOverride: widget._fontWeight,
        letterSpacingOverride: widget._letterSpacing,
        colorOverride: widget.color,
        defaultHeight: 1.1,
      );

  @override
  Widget build(BuildContext context) {
    final bar = _bar;
    if (bar != null) return _buildVertical(context, bar);

    final progress = widget.controller.collapseProgress;
    final searchProgress = widget.controller.searchBarCollapseProgress;
    final rawOffset = widget.controller.rawScrollOffset;
    final effectiveTitleStyle = _resolveTitleStyle(context);

    // ── iOS 26 ease-in fade (Phase 1) ─────────────────────────────────────
    // Large title stays opaque longer, drops off quickly — matching UIKit.
    final titleFadeOut =
        Curves.easeIn.transform((1.0 - progress).clamp(0.0, 1.0));

    // ── iOS 26 overscroll rubber-band stretch ──────────────────────────────
    // Title grows slightly on rubber-band pull, matching UINavigationBar.
    final stretchScale =
        rawOffset < 0 ? 1.0 + (-rawOffset / 300.0).clamp(0.0, 0.12) : 1.0;

    // ── iOS 26 search bar ease-in fade (Phase 2) ──────────────────────────
    // Collapses height to zero and fades out after the title is gone.
    final searchFadeOut =
        Curves.easeIn.transform((1.0 - searchProgress).clamp(0.0, 1.0));
    final searchHeightFactor = (1.0 - searchProgress).clamp(0.0, 1.0);

    final horizontalSafe = MediaQuery.paddingOf(context);
    final horizontalSafeInsets = EdgeInsets.only(
      left: horizontalSafe.left,
      right: horizontalSafe.right,
    );
    final effectivePadding = widget.padding.add(horizontalSafeInsets);
    final effectiveSearchBarPadding =
        widget.searchBarPadding.add(horizontalSafeInsets);

    return SliverToBoxAdapter(
      child: Transform.scale(
        scale: stretchScale,
        alignment: AlignmentDirectional.bottomStart,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Large title row ────────────────────────────────────────────
            Padding(
              key: _titleKey,
              padding: effectivePadding,
              child: AnimatedBuilder(
                animation: _handoverFade,
                child: widget.trailing,
                builder: (context, trailingChild) {
                  final effectiveAlpha =
                      (titleFadeOut * _handoverFade.value).clamp(0.0, 1.0);
                  return _LargeTitlePaintGate(
                    controller: widget.controller,
                    syncedResetEpoch: _seenResetEpoch,
                    opacity: effectiveAlpha,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          // The page's heading, as UIKit's large title is. Once the
                          // bar title starts to fade in, the bar's title is the one
                          // read, so a screen reader neither reads the title twice
                          // nor stops on it after it has faded out behind the bar.
                          child: _LargeTitleSemanticsGate(
                            controller: widget.controller,
                            excluding: isLargeTitleInlineVisible(
                              widget.controller,
                              progress,
                            ),
                            child: Semantics(
                              header: true,
                              headingLevel: 1,
                              child: Text(
                                widget.text,
                                style: effectiveTitleStyle,
                              ),
                            ),
                          ),
                        ),
                        if (trailingChild != null) ...[
                          const SizedBox(width: 8),
                          trailingChild,
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),

            // ── Search bar (Phase 2 collapse) ──────────────────────────────
            // Collapses height to zero via ClipRect + Align(heightFactor),
            // then fades out — replicating UISearchController's collapse
            // under the navigation bar after the large title scrolls away.
            if (widget.searchBar != null)
              ClipRect(
                child: Align(
                  heightFactor: searchHeightFactor,
                  alignment: Alignment.topCenter,
                  child: Opacity(
                    opacity: searchFadeOut,
                    child: Padding(
                      key: _searchBarKey,
                      padding: effectiveSearchBarPadding,
                      child: widget.searchBar,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Keeps the large title's heading semantics synchronously complementary to
/// [GlassAppBar]'s inline title gate across sole-position attach/detach resets
/// that happen during `finalizeTree` (before `flushSemantics`).
class _LargeTitleSemanticsGate extends SingleChildRenderObjectWidget {
  const _LargeTitleSemanticsGate({
    required this.controller,
    required this.excluding,
    super.child,
  });

  final GlassLargeTitleController controller;
  final bool excluding;

  @override
  _RenderLargeTitleSemanticsGate createRenderObject(BuildContext context) =>
      _RenderLargeTitleSemanticsGate(
        controller: controller,
        excluding: excluding,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLargeTitleSemanticsGate renderObject,
  ) {
    renderObject
      ..controller = controller
      ..excluding = excluding;
  }
}

class _RenderLargeTitleSemanticsGate extends RenderProxyBox {
  _RenderLargeTitleSemanticsGate({
    required GlassLargeTitleController controller,
    required bool excluding,
  })  : _controller = controller,
        _excluding = excluding;

  GlassLargeTitleController _controller;
  bool _excluding;

  set controller(GlassLargeTitleController value) {
    if (identical(_controller, value)) return;
    if (attached) {
      removeLargeTitleAttachmentListener(_controller, markNeedsSemanticsUpdate);
    }
    _controller = value;
    if (attached) {
      addLargeTitleAttachmentListener(_controller, markNeedsSemanticsUpdate);
    }
    markNeedsSemanticsUpdate();
  }

  set excluding(bool value) {
    if (_excluding == value) return;
    _excluding = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    addLargeTitleAttachmentListener(_controller, markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    removeLargeTitleAttachmentListener(_controller, markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (isLargeTitleInlineVisible(_controller, _controller.collapseProgress)) {
      return;
    }
    super.visitChildrenForSemantics(visitor);
  }
}

/// Applies the large title's collapse/handover opacity at paint time and
/// reconciles it synchronously on sole-position reset (such as a `2 -> 1`
/// detach from a scrolled primary to an expanded secondary) so neither title
/// flashes blank for a frame while waiting for the deferred post-frame rebuild.
class _LargeTitlePaintGate extends SingleChildRenderObjectWidget {
  const _LargeTitlePaintGate({
    required this.controller,
    required this.syncedResetEpoch,
    required this.opacity,
    super.child,
  });

  final GlassLargeTitleController controller;
  final int syncedResetEpoch;
  final double opacity;

  @override
  _RenderLargeTitlePaintGate createRenderObject(BuildContext context) =>
      _RenderLargeTitlePaintGate(
        controller: controller,
        syncedResetEpoch: syncedResetEpoch,
        opacity: opacity,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLargeTitlePaintGate renderObject,
  ) {
    renderObject
      ..controller = controller
      ..syncedResetEpoch = syncedResetEpoch
      ..opacity = opacity;
  }
}

class _RenderLargeTitlePaintGate extends RenderProxyBox {
  _RenderLargeTitlePaintGate({
    required GlassLargeTitleController controller,
    required int syncedResetEpoch,
    required double opacity,
  })  : _controller = controller,
        _syncedResetEpoch = syncedResetEpoch,
        _opacity = opacity {
    _lastNeedsCompositing = _needsOpacityLayer;
    _lastExcludesSemantics = _alpha <= 0;
  }

  final LayerHandle<OpacityLayer> _opacityLayer = LayerHandle<OpacityLayer>();

  GlassLargeTitleController _controller;
  int _syncedResetEpoch;
  double _opacity;
  late bool _lastNeedsCompositing;
  late bool _lastExcludesSemantics;

  set controller(GlassLargeTitleController value) {
    if (identical(_controller, value)) return;
    if (attached) {
      removeLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    }
    _controller = value;
    if (attached) {
      addLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    }
    _syncCompositingAndRepaint();
  }

  set syncedResetEpoch(int value) {
    if (_syncedResetEpoch == value) return;
    _syncedResetEpoch = value;
    _syncCompositingAndRepaint();
  }

  set opacity(double value) {
    if (_opacity == value) return;
    _opacity = value;
    _syncCompositingAndRepaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    addLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    _lastNeedsCompositing = _needsOpacityLayer;
    _lastExcludesSemantics = _alpha <= 0;
  }

  @override
  void detach() {
    removeLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    super.detach();
  }

  @override
  void dispose() {
    _opacityLayer.layer = null;
    super.dispose();
  }

  void _onAttachmentChanged() {
    _syncCompositingAndRepaint();
  }

  void _syncCompositingAndRepaint() {
    final nextNeeds = _needsOpacityLayer;
    if (nextNeeds != _lastNeedsCompositing) {
      _lastNeedsCompositing = nextNeeds;
      markNeedsCompositingBitsUpdate();
    }
    final nextExcludes = _alpha <= 0;
    if (nextExcludes != _lastExcludesSemantics) {
      _lastExcludesSemantics = nextExcludes;
      markNeedsSemanticsUpdate();
    }
    markNeedsPaint();
  }

  bool get _hasPendingReset =>
      largeTitleResetEpoch(_controller) != _syncedResetEpoch;

  double get _effectiveOpacity {
    if (_hasPendingReset) {
      final progress = _controller.collapseProgress;
      if (isLargeTitleInlineVisible(_controller, progress)) {
        return 0.0;
      }
      return Curves.easeIn.transform((1.0 - progress).clamp(0.0, 1.0));
    }
    return _opacity;
  }

  int get _alpha => (_effectiveOpacity * 255.0).round().clamp(0, 255);

  bool get _needsOpacityLayer {
    final alpha = _alpha;
    return alpha > 0 && alpha < 255;
  }

  @override
  bool get alwaysNeedsCompositing => _needsOpacityLayer;

  @override
  bool paintsChild(RenderObject child) => _alpha > 0;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_alpha <= 0) return;
    super.visitChildrenForSemantics(visitor);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final alpha = _alpha;
    if (alpha <= 0) {
      _opacityLayer.layer = null;
      return;
    }
    if (alpha >= 255) {
      _opacityLayer.layer = null;
      context.paintChild(child, offset);
    } else {
      _opacityLayer.layer = context.pushOpacity(
        offset,
        alpha,
        (ctx, off) => ctx.paintChild(child, off),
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
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('effectiveOpacity', _effectiveOpacity));
  }
}

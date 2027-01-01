import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../src/renderer/glass_backdrop_group.dart';
import '../../../src/renderer/glass_backdrop_group_boundary.dart'
    show GlassBackdropHoistSlot;
import '../../../src/renderer/liquid_glass_renderer.dart';
import '../../../src/widgets/surfaces/bar_item_style_resolver.dart';
import '../../../src/widgets/surfaces/status_bar_row.dart';
import '../../../src/widgets/surfaces/vertical_bar_title_row.dart';
import '../../../theme/glass_theme_helpers.dart';
import '../../../types/glass_quality.dart';
import '../../effects/glass_materialize.dart';
import '../../effects/shared/glass_materialize_effect.dart';
import '../../interactive/glass_button.dart';
import '../../overlays/glass_menu.dart';
import '../../overlays/glass_menu_item.dart';
import '../../overlays/glass_modal_sheet.dart';
import '../../shared/adaptive_liquid_glass_layer.dart';
import '../../shared/glass_accessibility_scope.dart';
import '../../shared/glass_isolation_scope.dart';
import '../glass_app_bar.dart';
import '../glass_bar_item.dart';
import '../glass_navigation_shell.dart';
import '../glass_vertical_bar.dart';

/// Geometry and timing constants for the pinned chrome.
///
/// Grouped here so the choreography can be tuned in one place.
///
/// The geometry members are exported so a bar that is not a [GlassAppBar] can
/// draw its in-route chrome to the same numbers; without that, the chrome
/// resizes at the moment the shell takes it over. The timing members
/// ([crossFadeStart], [crossFadeEnd], [swapAt], [capsuleStretch]) and the
/// helpers that read them describe the shell's own choreography and may be
/// retuned — align to the geometry, not to these.
abstract final class GlassNavPinnedMetrics {
  /// Width and height of one icon slot inside the actions capsule, and so the
  /// height of the capsule.
  static const double slot = 44.0;

  /// Space between two neighbouring icon slots inside the actions capsule.
  ///
  /// A `UINavigationBar` capsule is 101pt wide with two symbols, 158pt with
  /// three and 215pt with four (iOS 27.0 and 27.3).
  static const double slotGap = 13.0;

  /// Corner radius of the actions capsule.
  static const double capsuleRadius = 22.0;

  /// Diameter of the circular back button.
  static const double backDiameter = 44.0;

  /// Icon size inside both clusters in a horizontal bar, which draws
  /// [CupertinoIcons] as large as `UINavigationBar` draws the matching
  /// symbols.
  static const double iconSize = 26.0;

  /// Icon size of the automatic back button in a horizontal bar, which draws
  /// [CupertinoIcons.back] as large as the `UINavigationBar` back chevron.
  static const double backIconSize = 30.0;

  /// Distance of the automatic back button's chevron from the centre of its
  /// circle in a horizontal bar: towards the leading edge, and down.
  ///
  /// `UINavigationBar` draws its chevron off-centre by the same amount
  /// (iOS 27.0 and 27.3). Mirrored in a right-to-left layout.
  static const Offset backIconOffset = Offset(-4.0 / 3.0, 2.0 / 3.0);

  /// Horizontal padding on each side of a [GlassBarItem.text] label inside its
  /// capsule in a horizontal bar.
  static const double textHorizontalPadding = kBarItemTextHorizontalPadding;

  /// Default translucent glass fill alpha for [GlassBarItemStyle.prominent]
  /// bar capsules when the resolved fill colour is fully opaque.
  static const double prominentTintAlpha = kBarItemProminentTintAlpha;

  /// Height of the toolbar row, matching [GlassAppBar.toolbarHeight].
  static const double toolbarHeight = 44.0;

  /// Horizontal inset, matching [GlassAppBar.padding].
  static const double horizontalPadding = 8.0;

  /// Stretch factor of the capsule shell, matching `GlassButtonGroup.icons`.
  static const double capsuleStretch = 0.15;

  /// Stretch factor of a shell that shares with nothing, matching the
  /// [GlassButton] default a lone circular button has always used.
  static const double buttonStretch = 0.5;

  /// Gap between two shells within one cluster.
  ///
  /// Matches the gap the bar itself leaves between its leading and actions
  /// slots, so a split cluster reads the same in-route and pinned.
  static const double groupGap = 8.0;

  /// Start of the cluster morph, as a fraction of the route transition.
  ///
  /// The cluster rides the whole transition: natively its spring settles in
  /// the same breath the page lands, which is what keeps the bounce in sync
  /// with the slide — the bar and the page are on the same clock. The tiny
  /// lead-in keeps the first moving frame from reading as a jump.
  static const double morphStart = 0.03;

  /// End of the cluster morph, as a fraction of the route transition.
  static const double morphEnd = 1.0;

  /// Progress through the [morphStart]..[morphEnd] window at route [progress].
  static double morphProgressAt(double progress) =>
      ((progress - morphStart) / (morphEnd - morphStart)).clamp(0.0, 1.0);

  /// Window during which a matched item's icon cross-fades, as a fraction of
  /// the [morphStart]..[morphEnd] morph window.
  ///
  /// Calibrated to live iOS 27.0 UIKit (`_UIInheritedView` entering/exiting
  /// items ride the damped morph spring immediately with the capsule expansion
  /// and settle by ~55% of the transition, zero bounce).
  static const double crossFadeStart = 0.0;

  /// End of the icon cross-fade window.
  static const double crossFadeEnd = 0.55;

  /// Peak of the vertical gel swell, as a fraction of the shell's resting
  /// cross extent.
  ///
  /// Calibrated against 120 Hz live iOS 27.0 UIKit `UIPlatformGlassInteractionView`
  /// traces (`sy` peaks at `1.2009`, `+8.84 pt` on a `44 pt` capsule).
  static const double swellAmount = 0.20;

  /// Portion of the morph over which the swell rises and returns to resting
  /// height before entering the gentle settle squeeze.
  static const double swellWindow = 0.56;

  /// Skew exponent that places [swellPulseAt]'s peak at `morphT = 0.25`
  /// (`~110–125 ms` into a `500 ms` transition), matching live iOS 27.0's
  /// `sy(u)` peak at `u = 0.223` (`RMSE = 0.0072`).
  static const double _swellSkew =
      0.8594257774383882; // ln(0.5) / ln(0.25 / 0.56)

  /// Maximum main-axis outward inflation in logical pixels during a capsule
  /// swell.
  ///
  /// Live iOS 27.0 caps horizontal capsule swell at `+17.8 pt` (`~+8.9 pt` per
  /// side across 1-, 2-, and 3-item capsules: `dw = +17.59..+17.78 pt`), so
  /// single circular buttons inflate uniformly (`+20%`) while wide multi-item
  /// and text capsules stay composed instead of ballooning sideways.
  static const double maxHorizontalSwell = 17.8;

  /// Maximum main-axis inward squeeze in logical pixels during the settle
  /// trough (`dw = -2.79 pt` on live iOS 27.0 across capsule widths).
  static const double maxHorizontalSqueeze = 2.8;

  /// How much of the spring's overshoot squeezes the shell on landing.
  ///
  /// Paired with the calibrated `0.40 s / bounce 0.23` spring (`+2.05%` peak
  /// overshoot), this produces a gentle `-2.15%` (`sy ≈ 0.9785`) settle trough
  /// matching live iOS 27.0 (`sy = 0.9765`).
  static const double squeezeScale = 1.05;

  /// The gel swell at [morphT] through the morph window.
  ///
  /// Uses a zero-slope squared-sine envelope skewed to peak at `morphT = 0.25`
  /// so the capsule lifts smoothly out of rest and relaxes cleanly into the
  /// settle trough (`RMSE = 0.0072` vs. live iOS 27.0).
  static double swellPulseAt(double morphT) {
    final x = (morphT / swellWindow).clamp(0.0, 1.0);
    if (x <= 0.0 || x >= 1.0) return 0.0;
    final s = math.sin(math.pi * math.pow(x, _swellSkew));
    return swellAmount * s * s;
  }

  /// Peak gaussian blur sigma applied to an exiting glyph inside a morphing
  /// capsule (maps live iOS 27.0 `gaussianBlur.inputRadius = 10.0 pt` to
  /// Flutter blur sigma, matching `GlassMaterializeEffect.contentSigma`).
  static const double morphBlurSigma = 8.0;

  /// Initial gaussian blur sigma applied to an entering glyph inside a
  /// morphing capsule (symmetric with [morphBlurSigma], matching live iOS 27.0
  /// `10.0 * (1 - p)`).
  static const double glyphArriveSigma = 8.0;

  /// Minimum glyph scale at full fade-out / fade-in inside a morphing capsule.
  ///
  /// Live iOS 27.0 scales every entering item `0.20 → 1.00` and every exiting
  /// item `1.00 → 0.20` in exact lockstep with opacity and blur, creating a
  /// smooth blurred fade-bloom reveal with zero bounce on the glyph.
  static const double itemRevealMinScale = 0.20;

  /// Window over which an incoming glyph sharpens, as a fraction of the
  /// [morphStart]..[morphEnd] morph window.
  static const double glyphSharpenStart = 0.0;

  /// End of the incoming glyph's sharpening window.
  static const double glyphSharpenEnd = 0.55;

  /// Blur of an outgoing glyph at [morphT] through the morph window.
  static double outgoingSigmaAt(double morphT) {
    final p = GlassNavMorphCurve.instance.transform(morphT).clamp(0.0, 1.0);
    return morphBlurSigma * p;
  }

  /// Blur of an incoming glyph at [morphT] through the morph window.
  static double incomingSigmaAt(double morphT) {
    final p = GlassNavMorphCurve.instance.transform(morphT).clamp(0.0, 1.0);
    return glyphArriveSigma * (1.0 - p);
  }

  /// Point in the transition at which the chrome switches from showing the
  /// outgoing route's configuration to the incoming one.
  static const double swapAt = 0.5;

  /// Start of the window over which an appearing cluster materializes, in
  /// route progress. The window ends at 1.0.
  ///
  /// Live iOS 27.0 pure cluster reveals (`0 → N` and back button `0 → 1`)
  /// begin ~26–35% into the push and glide smoothly to rest on a damped
  /// spring with zero visible bounce.
  static const double materializeStart = 0.35;

  /// Scale a standalone appearing/disappearing cluster settles from while
  /// dematerialized, matching live iOS 27.0 (`1.20 → 1.00` on entrance,
  /// `1.00 → 1.20` on exit).
  static const double materializeScaleFrom = 1.20;

  /// End of the window over which a disappearing cluster dematerializes, in
  /// route progress. The window starts at 0.0.
  static const double dematerializeEnd = 0.65;

  /// Start of a budding separate capsule's emergence inside [morphStart]..[morphEnd].
  ///
  /// Live iOS 27.0 keeps a budding capsule tucked at `0.20×` scale and `0.0`
  /// opacity inside its partner during the initial swell before smoothly
  /// blooming it out (`scale 0.20 → 1.00`, `opacity 0 → 1`, `blur 8 → 0`).
  static const double budRevealStart = 0.18;

  /// End of a budding separate capsule's emergence window.
  static const double budRevealEnd = 0.83;

  /// Starting scale of a budding separate capsule before it emerges from its
  /// partner, matching live iOS 27.0 (`s = 0.200 → 1.000`).
  static const double budScaleFrom = 0.20;

  /// Duration window (seconds) over which [revealCurveAt] samples the iOS 27.0
  /// damped reveal spring (`RMSE = 0.012` vs. live `0 → 2` pure reveal).
  static const double _revealWindowSeconds = 0.35;

  /// Smooth zero-bounce damped reveal curve calibrated to live iOS 27.0 pure
  /// cluster and budding reveals (`Spring(0.40 s, bounce: 0.23)` clamped to
  /// `[0.0, 1.0]`).
  static double revealCurveAt(double t) {
    final x = t.clamp(0.0, 1.0);
    if (x <= 0.0) return 0.0;
    if (x >= 1.0) return 1.0;
    return GlassNavMorphCurve._simulation
        .x(x * _revealWindowSeconds)
        .clamp(0.0, 1.0);
  }

  /// The materialize phase of a cluster at transition [progress]:
  /// 0.0 = fully dematerialized (not built), 1.0 = settled glass.
  ///
  /// A cluster only the incoming route has materializes over the tail of the
  /// transition; one only the outgoing route has dematerializes over the
  /// head. Both are pure functions of [progress], so a pop — which runs the
  /// same value backwards — plays each window in reverse and the exit still
  /// leads the entrance in both directions, with no direction to get wrong.
  ///
  /// [progress] is not raw route progress during an interactive back-swipe:
  /// the shell holds it still until the gesture commits and then re-times it
  /// over the remaining travel, so the chrome never dissolves under a finger
  /// that may yet be lifted. See `GlassNavigationShellState._holdForGesture`.
  ///
  /// The windows are symmetric on purpose. The native asymmetry — an exit
  /// that lingers past its entrance — lives in the effect's own sub-curves,
  /// where it survives a reversed transition; encoding it here as
  /// direction-aware windows would snap when a swipe reverses mid-flight,
  /// for the same reason the capsule's geometry curve is symmetric.
  static double clusterPhaseAt({
    required bool inFrom,
    required bool inTo,
    required double progress,
  }) {
    if (inFrom && inTo) return 1.0;
    if (!inFrom && !inTo) return 0.0;
    if (inTo) {
      return ((progress - materializeStart) / (1.0 - materializeStart))
          .clamp(0.0, 1.0);
    }
    return 1.0 - (progress / dematerializeEnd).clamp(0.0, 1.0);
  }

  /// Which side's configuration is showing at transition [progress].
  static bool showsIncomingAt(double progress) => progress >= swapAt;
}

/// The motion of a morphing cluster: live iOS 27.0's damped bar-morph spring
/// sampled as a pure [Curve].
///
/// Calibrated against 120 Hz live iOS 27.0 UIKit/SwiftUI navigation bar traces
/// (`response = 0.40 s`, `bounce = 0.23`, `+2.05%` peak overshoot, `RMSE =
/// 0.008–0.012` across pure reveal, entering/exiting items, and capsule width).
/// Sampling the spring over a fixed window rather than running a live ticker
/// keeps the morph strictly coupled to interactive back-swipe scrubbing.
///
/// Public for testing; held back from the barrel's `show` clause.
@visibleForTesting
class GlassNavMorphCurve extends Curve {
  const GlassNavMorphCurve._();

  /// The shared instance; the underlying simulation is stateless.
  static const GlassNavMorphCurve instance = GlassNavMorphCurve._();

  /// The route transition sample window (`500 ms` matching `CupertinoPageRoute`).
  static const double _settleSeconds = 0.5;

  static final SpringSimulation _simulation = SpringSimulation(
    SpringDescription.withDurationAndBounce(
      duration: const Duration(milliseconds: 400),
      bounce: 0.23,
    ),
    0.0,
    1.0,
    0.0,
  );

  /// The residual at the end of the sample window, divided out so the curve
  /// honours the Curve contract of ending exactly at 1.
  static final double _terminal = _simulation.x(_settleSeconds);

  @override
  double transformInternal(double t) =>
      _simulation.x(t * _settleSeconds) / _terminal;
}

/// One ancestor route entry shown in the back-button long-press history menu.
@immutable
class GlassNavBackHistoryEntry {
  /// Creates a back-history entry for [route] with display [title].
  const GlassNavBackHistoryEntry({
    required this.route,
    required this.title,
  });

  /// The ancestor route to pop back to when selected.
  final ModalRoute<dynamic> route;

  /// The resolved display title for [route].
  final String title;
}

/// The chrome to render for the current frame.
///
/// [progress] is the top route's own entrance animation: 1 at rest, running
/// 0 to 1 on a push and scrubbing 1 to 0 during a pop or back-swipe. The host
/// renders a straight interpolation from [from] to [to] over it, which makes
/// every case — push, pop, cancelled swipe, interrupted transition — fall out
/// of one formula.
@immutable
class GlassNavPinnedState {
  /// Creates a description of the chrome for one frame.
  const GlassNavPinnedState({
    required this.from,
    required this.to,
    required this.progress,
    required this.coverage,
    required this.settled,
    this.inPlace = false,
    this.popping = false,
    required this.topRoute,
    this.transition = GlassEffectTransition.materialize,
    this.crossFade = false,
    this.presenting,
    this.holdForSheet,
    this.backHistory = const <GlassNavBackHistoryEntry>[],
  });

  /// Chrome of the route beneath the top one.
  final GlassNavBarRegistration from;

  /// Chrome of the topmost registered route.
  final GlassNavBarRegistration to;

  /// The top route's entrance progress, 0 to 1.
  final double progress;

  /// How much the top route is covered by an unregistered route, 0 to 1.
  ///
  /// Drives the chrome out of the way when a plain route or a modal sheet is
  /// presented above the pinned bar.
  final double coverage;

  /// Whether the chrome is at rest (no route transition or in-place morph is
  /// currently animating).
  final bool settled;

  /// Whether this frame belongs to an in-place pinned bar morph (`setState` /
  /// Edit-mode mutation on the same settled route) rather than a route
  /// transition.
  ///
  /// When true, the capsule plays its full visual morph choreography while
  /// keeping persistent and incoming bar items immediately tappable and
  /// keeping any open [GlassBarItem.menu] alive.
  final bool inPlace;

  /// Whether bar buttons and menus may be interacted with on this frame.
  ///
  /// True at rest and during in-place bar mutations; false during route
  /// transitions, pops, and interactive back-swipes.
  bool get interactive => settled || inPlace;

  /// Whether the transition is a pop — an animated pop, a back-swipe, or the
  /// exit a committed swipe plays out.
  ///
  /// A pop plays the same forward choreography as a push, toward the other
  /// target: [flowProgress] mirrors the clock and [flowFrom]/[flowTo] swap
  /// the roles, so the swell leads and the bounce lands with the page in
  /// both directions. Rendering the push in reverse instead put all the
  /// motion at the wrong end of a pop.
  final bool popping;

  /// [progress] along the forward choreography — mirrored on a pop.
  double get flowProgress => popping ? 1.0 - progress : progress;

  /// The chrome the forward choreography leaves, honouring [popping].
  GlassNavBarRegistration get flowFrom => popping ? to : from;

  /// The chrome the forward choreography arrives at, honouring [popping].
  GlassNavBarRegistration get flowTo => popping ? from : to;

  /// The topmost registered route, used for the default back action.
  final ModalRoute<dynamic> topRoute;

  /// How clusters that appear or disappear outright transition.
  ///
  /// Set from [GlassNavigationShell.effectTransition]; the host downgrades
  /// it to [GlassEffectTransition.identity] under reduce motion.
  final GlassEffectTransition transition;

  /// Whether this frame belongs to [GlassSwipeCommitTransition.crossFade].
  final bool crossFade;

  /// The [GlassBarItem.sheet] whose sheet is up out of the hoisted chrome, or
  /// null.
  ///
  /// Set while a presentation has handed the rest of the chrome back to the
  /// route: only the group holding this item is drawn, and the morph has
  /// emptied its capsule. See [GlassNavigationShellState.holdForSheet].
  final GlassBarSheetItem? presenting;

  /// Keeps a tapped sheet item's capsule hoisted through its presentation.
  ///
  /// Called with the item and its group's anchor before the item presents.
  /// Null leaves the tap to present without the hold, which hands the capsule
  /// back with the rest of the chrome.
  final void Function(GlassBarSheetItem item, GlassMorphAnchor anchor)?
      holdForSheet;

  /// Ancestor routes available in the back-button long-press history menu,
  /// ordered nearest ancestor first.
  ///
  /// Empty when the back-button history menu is disabled, a custom `onBack`
  /// callback overrides the back button, no ancestor routes exist, or no
  /// ancestor route carries a resolvable title.
  final List<GlassNavBackHistoryEntry> backHistory;
}

/// Renders the pinned leading and trailing clusters above the [Navigator].
///
/// A surviving cluster keeps one persistent glass shell whose geometry
/// animates; its element is never remounted mid-morph, because a glass
/// surface's backdrop pass renders fully or not at all and a shell that
/// remounts pops. Clusters that appear or disappear outright materialize
/// instead, over the windows in [GlassNavPinnedMetrics.clusterPhaseAt] — the
/// effect dissolves the cluster's *composited own layer* through the shader's
/// own visibility uniform, which is a fade the backdrop pass does honour.
class GlassNavPinnedHost extends StatelessWidget {
  /// Creates the pinned host for the given frame [state].
  const GlassNavPinnedHost({super.key, required this.state});

  /// The chrome to render.
  final GlassNavPinnedState state;

  /// The phase an appearing or disappearing cluster is at, honouring the
  /// shell's [GlassEffectTransition] and the user's reduce-motion setting.
  ///
  /// [GlassEffectTransition.identity] collapses the window back to the single
  /// switch at [GlassNavPinnedMetrics.swapAt] this chrome used before the
  /// effect existed, which is also what reduce motion selects — the effect's
  /// own reduce-motion path drops the scale and blur but still cross-fades,
  /// and a bar that dissolves on every push is the motion being asked about.
  static double phaseFor(
    BuildContext context,
    GlassNavPinnedState state, {
    required bool inFrom,
    required bool inTo,
  }) {
    final identity = state.transition == GlassEffectTransition.identity ||
        GlassAccessibilityData.of(context).reduceMotion;
    if (identity) {
      if (inFrom && inTo) return 1.0;
      if (!inFrom && !inTo) return 0.0;
      final showsIncoming =
          GlassNavPinnedMetrics.showsIncomingAt(state.flowProgress);
      return (inTo ? showsIncoming : !showsIncoming) ? 1.0 : 0.0;
    }
    return GlassNavPinnedMetrics.clusterPhaseAt(
      inFrom: inFrom,
      inTo: inTo,
      progress: state.flowProgress,
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    final settings =
        state.flowTo.buttonSettings ?? state.flowFrom.buttonSettings;
    final textDirection = Directionality.of(context);

    // Everything retreats together when an unregistered route covers the bar.
    // Each cluster scales about its own anchored edge: scaling the full-width
    // Stack instead would drag both clusters toward the centre.
    final coverageScale = 1.0 - Curves.easeIn.transform(state.coverage);
    if (coverageScale <= 0.01) return const SizedBox.shrink();

    final verticalBar = GlassVerticalBar.maybeOf(context);
    if (verticalBar != null) {
      return _buildVertical(context, verticalBar, coverageScale, settings);
    }

    double? heightOf(GlassNavBarRegistration r) {
      if (r.toolbarHeight == null && r.buttonSize == null) return null;
      return math.max(
        r.toolbarHeight ?? GlassNavPinnedMetrics.toolbarHeight,
        r.buttonSize ?? 0.0,
      );
    }

    final barHeight = heightOf(state.flowTo) ??
        heightOf(state.flowFrom) ??
        GlassNavPinnedMetrics.toolbarHeight;
    final statusRow = StatusBarRow.of(context);

    final checkOverlap = state.settled &&
        !state.crossFade &&
        state.coverage == 0.0 &&
        state.presenting == null;

    Widget chrome = _PinnedHorizontalOverflowHost(
      state: state,
      textDirection: textDirection,
      coverageScale: coverageScale,
      minCross: statusRow == null ? barHeight : 0.0,
      checkOverlap: checkOverlap,
    );

    if (settings != null) {
      chrome = DefaultButtonSettings(settings: settings, child: chrome);
    }

    // The incoming route's guide, as `buttonSettings` above resolves the
    // material: a transition between two bars that disagree lands on the one
    // being entered rather than sliding the chrome between them.
    final inset = state.flowTo.horizontalInset ??
        state.flowFrom.horizontalInset ??
        GlassNavPinnedMetrics.horizontalPadding;

    final bool startsLocalGroup = GlassBackdropGroup.keyOf(context) == null;
    final Widget groupedChrome = GlassIsolationScope(
      isolated: true,
      defaultQuality: GlassQuality.premium,
      child: GlassBackdropGroup(
        joinEnclosing: true,
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            if (startsLocalGroup)
              const Positioned.fill(
                key: ValueKey('glass_nav_pinned_backdrop_hoist'),
                child: IgnorePointer(child: GlassBackdropHoistSlot()),
              ),
            KeyedSubtree(
              key: const ValueKey('glass_nav_pinned_chrome_content'),
              child: chrome,
            ),
          ],
        ),
      ),
    );

    Widget positionedChrome = groupedChrome;
    final fromMin = state.flowFrom.minimizationProgress;
    final toMin = state.flowTo.minimizationProgress;
    if (fromMin != null || toMin != null) {
      final outer = GlassMaterializeScope.maybeOf(context);
      Widget wrapMinimized(double minProgress, Widget child) {
        final clamped = minProgress.clamp(0.0, 1.0);
        final visible = (1.0 - clamped).clamp(0.0, 1.0);
        final hide = clamped > 0.5;
        return ExcludeSemantics(
          excluding: hide,
          child: IgnorePointer(
            ignoring: hide,
            child: ClipRect(
              clipBehavior: clamped > 0.001 ? Clip.hardEdge : Clip.none,
              child: Transform.translate(
                offset: Offset(0.0, -clamped * barHeight),
                child: GlassMaterializeScope(
                  glassProgress: visible * (outer?.glassProgress ?? 1.0),
                  contentOpacity: visible * (outer?.contentOpacity ?? 1.0),
                  contentSigma: outer?.contentSigma ?? 0.0,
                  child: child,
                ),
              ),
            ),
          ),
        );
      }

      if (state.settled || state.inPlace) {
        if (toMin != null) {
          positionedChrome = ValueListenableBuilder<double>(
            valueListenable: toMin,
            child: groupedChrome,
            builder: (context, value, child) => wrapMinimized(value, child!),
          );
        }
      } else {
        final fromT = fromMin?.value ?? 0.0;
        final toT = toMin?.value ?? 0.0;
        final minT = lerpDouble(fromT, toT, state.progress) ?? 0.0;
        positionedChrome = wrapMinimized(minT, groupedChrome);
      }
    }

    // On iPhone Duo's inner display held upright the chrome shares the status
    // bar's row, centred in it, as the route's own bar lays its row out.
    if (statusRow != null) {
      return Positioned(
        top: statusRow.top +
            (statusRow.height - GlassNavPinnedMetrics.toolbarHeight) / 2,
        left: statusRow.left,
        right: statusRow.right,
        height: GlassNavPinnedMetrics.toolbarHeight,
        child: positionedChrome,
      );
    }

    return Positioned(
      top: topPad,
      left: inset,
      right: inset,
      height: barHeight,
      child: positionedChrome,
    );
  }

  /// The chrome laid out for iPhone Duo's vertical bar strip.
  ///
  /// Everything that goes vertical stacks down the strip from its first
  /// control: the back button, then the leading groups, then the trailing
  /// ones, each keeping its grouping — the order the native strip reads in.
  /// Whatever stays horizontal ([GlassBarActionItem.goesVertical]) gathers in
  /// one row at the top-trailing corner of the content, beside the title the
  /// route keeps drawing.
  Widget _buildVertical(
    BuildContext context,
    GlassVerticalBarData bar,
    double coverageScale,
    LiquidGlassSettings? settings,
  ) {
    final textDirection = Directionality.of(context);
    final trailingStrip = bar.edge == GlassVerticalBarEdge.trailing;

    // The strip runs from its first control down to whatever the bars at its
    // bottom have reserved, less the gap between the two.
    final reserved =
        GlassNavigationShell.maybeOf(context)?.verticalBarBottom ?? 0.0;
    final available = MediaQuery.sizeOf(context).height -
        bar.top -
        (reserved > 0
            ? reserved + GlassVerticalBarMetrics.spacing
            : bar.bottom);

    List<GlassNavBarGroup> stripGroups(
      BuildContext context,
      GlassNavBarRegistration registration,
    ) =>
        fitGlassNavStripGroups(
          [
            for (final side in _BarSide.values)
              ...groupGlassNavBarItems(
                _itemsFor(context, state, registration, side,
                        axis: Axis.vertical)
                    .where((item) => _goesInStrip(item, vertical: true))
                    .toList(),
                axis: Axis.vertical,
              ),
          ],
          available,
        );

    List<GlassNavBarGroup> rowGroups(
      BuildContext context,
      GlassNavBarRegistration registration,
    ) =>
        [
          for (final side in _BarSide.values)
            ...groupGlassNavBarItems(
              _itemsFor(context, state, registration, side)
                  .where((item) => _goesInStrip(item, vertical: false))
                  .toList(),
              buttonSize: registration.buttonSize,
            ),
        ];

    // The strip's controls sit [GlassVerticalBarMetrics.inset] from its inner
    // edge. The column is centred in a box that inset wide on both sides of a
    // control, so a group swelling through a morph grows about its own centre
    // and never meets the clamp of a narrower box.
    const columnWidth = GlassVerticalBarMetrics.controlExtent +
        2 * GlassVerticalBarMetrics.inset;
    final columnOffset = bar.width - columnWidth;

    Widget chrome = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.directional(
          textDirection: textDirection,
          top: bar.top,
          start: trailingStrip ? null : columnOffset,
          end: trailingStrip ? columnOffset : null,
          width: columnWidth,
          child: VerticalBarTitleRow(
            controller: state.to.largeTitleController,
            collapses: false,
            child: _PinnedSide(
              state: state,
              groupsFor: stripGroups,
              anchoredAtStart: true,
              axis: Axis.vertical,
              scaleAlignment: Alignment.topCenter,
              coverageScale: coverageScale,
            ),
          ),
        ),
        Positioned.directional(
          textDirection: textDirection,
          top: state.to.stripRowTop ?? bar.rowTop,
          height: GlassVerticalBarMetrics.rowHeight,
          // The row's end: against the strip where the strip is trailing, and
          // across the content from it where it is leading.
          end: trailingStrip
              ? bar.width + GlassVerticalBarMetrics.rowInset
              : GlassVerticalBarMetrics.titleInset,
          // The row the title shares, so a large title takes it along as it
          // scrolls away.
          child: VerticalBarTitleRow(
            controller: state.to.largeTitleController,
            child: Center(
              child: _PinnedSide(
                state: state,
                groupsFor: rowGroups,
                anchoredAtStart: textDirection == TextDirection.rtl,
                scaleAlignment: AlignmentDirectional.centerEnd,
                coverageScale: coverageScale,
              ),
            ),
          ),
        ),
      ],
    );

    if (settings != null) {
      chrome = DefaultButtonSettings(settings: settings, child: chrome);
    }

    return Positioned.fill(
      child: GlassIsolationScope(
        isolated: true,
        defaultQuality: GlassQuality.premium,
        child: chrome,
      ),
    );
  }
}

// =============================================================================
// Clusters
// =============================================================================

/// Icon size of a bar item laid out along [axis].
double barIconSizeFor(Axis axis) => axis == Axis.vertical
    ? GlassVerticalBarMetrics.iconSize
    : GlassNavPinnedMetrics.iconSize;

/// Chevron of the automatic back button in a bar laid out along [axis].
///
/// Compared by value in `_sameContent` (and canonicalised when [color] is null)
/// so two routes' back buttons with the same colour count as the same content
/// and the chevron is not cross-faded between them.
Widget barBackIconFor(Axis axis, {Color? color}) => axis == Axis.vertical
    ? (color == null
        ? const Icon(CupertinoIcons.back)
        : Icon(CupertinoIcons.back, color: color))
    : (color == null
        ? const _HorizontalBarBackIcon()
        : _HorizontalBarBackIcon(color: color));

class _HorizontalBarBackIcon extends StatelessWidget {
  const _HorizontalBarBackIcon({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    const offset = GlassNavPinnedMetrics.backIconOffset;
    return Transform.translate(
      offset: Directionality.of(context) == TextDirection.rtl
          ? Offset(-offset.dx, offset.dy)
          : offset,
      child: Icon(
        CupertinoIcons.back,
        size: GlassNavPinnedMetrics.backIconSize,
        color: color,
      ),
    );
  }
}

/// Whether [item] renders an arbitrary custom child whose horizontal width
/// must be measured live from its mounted slot rather than from fixed icon
/// metrics or text layout.
bool _isCustomMeasuredItem(GlassBarActionItem item) =>
    item is GlassBarCustomItem ||
    (item is GlassBarMenuItem && item.child != null);

/// Hosts the pinned horizontal leading and trailing clusters inside a
/// [LayoutBuilder] and collapses overflowing items into a single trailing `•••`
/// menu using [fitGlassNavHorizontalGroups].
///
/// Icons, icon-backed menus, sheets, and text items are measured synchronously
/// on frame 1. Arbitrary [GlassBarCustomItem] and custom-child
/// [GlassBarMenuItem] children are measured once from their live mounted slot
/// (never double-mounted, preserving `GlobalKey`s and state) via
/// [_MeasureCustomItemWidth], and cached while evicted so collapsing a wide
/// custom widget cannot oscillate.
class _PinnedHorizontalOverflowHost extends StatefulWidget {
  const _PinnedHorizontalOverflowHost({
    required this.state,
    required this.textDirection,
    required this.coverageScale,
    required this.minCross,
    required this.checkOverlap,
  });

  final GlassNavPinnedState state;
  final TextDirection textDirection;
  final double coverageScale;
  final double minCross;
  final bool checkOverlap;

  @override
  State<_PinnedHorizontalOverflowHost> createState() =>
      _PinnedHorizontalOverflowHostState();
}

/// Counts `TextPainter.layout()` calls performed while measuring horizontal
/// pinned bar text items, exposed for hot-path regression tests.
@visibleForTesting
int debugHorizontalTextMeasureCount = 0;

class _PinnedHorizontalOverflowHostState
    extends State<_PinnedHorizontalOverflowHost> {
  static const double _widthEpsilon = 0.5;
  static const int _maxTextWidthCacheEntries = 64;

  final Map<Object, double> _measuredCustomWidths = <Object, double>{};
  final Map<Object, double> _pendingCustomWidths = <Object, double>{};
  final Map<Object, double> _textWidthCache = <Object, double>{};
  Map<GlassBarActionItem, Object> _customItemKeys =
      Map<GlassBarActionItem, Object>.identity();
  Set<Object> _activeCustomKeys = const <Object>{};
  bool _updateScheduled = false;
  bool _pendingHasEvictable = false;

  static bool _registrationHasCustomItems(GlassNavBarRegistration r) {
    for (final item in r.leading) {
      if (item is GlassBarActionItem && _isCustomMeasuredItem(item)) {
        return true;
      }
    }
    for (final item in r.actions) {
      if (item is GlassBarActionItem && _isCustomMeasuredItem(item)) {
        return true;
      }
    }
    return false;
  }

  void _indexCustomItems(
    GlassNavBarRegistration registration,
    Map<GlassBarActionItem, Object> keyMap,
    Set<Object> activeKeys,
  ) {
    for (final side in _BarSide.values) {
      final rawItems = side == _BarSide.trailing
          ? registration.actions
          : registration.leading;
      var ordinal = 0;
      for (final item in rawItems) {
        if (item is! GlassBarActionItem || !_isCustomMeasuredItem(item)) {
          continue;
        }
        final key = item.id != null
            ? (side, #id, item.id)
            : (
                side,
                #pos,
                ordinal,
                item.runtimeType,
                item.content.key,
                item.content.runtimeType,
              );
        ordinal++;
        activeKeys.add(key);
        keyMap.putIfAbsent(item, () => key);
      }
    }
  }

  void _scheduleFlush() {
    if (_updateScheduled) return;
    _updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateScheduled = false;
      if (!mounted) return;
      var changed = false;
      for (final entry in _pendingCustomWidths.entries) {
        if (!_activeCustomKeys.contains(entry.key)) continue;
        final previous = _measuredCustomWidths[entry.key];
        if (previous == null ||
            (previous - entry.value).abs() > _widthEpsilon) {
          _measuredCustomWidths[entry.key] = entry.value;
          changed = true;
        }
      }
      _pendingCustomWidths.clear();
      _pendingHasEvictable = false;
      final beforeLength = _measuredCustomWidths.length;
      _measuredCustomWidths
          .removeWhere((key, _) => !_activeCustomKeys.contains(key));
      if (changed || _measuredCustomWidths.length != beforeLength) {
        setState(() {});
      }
    });
  }

  void _reportCustomWidth(GlassBarActionItem item, double width) {
    final key = _customItemKeys[item];
    if (key == null || !width.isFinite) return;
    final recorded = _pendingCustomWidths[key] ?? _measuredCustomWidths[key];
    if (recorded != null && (recorded - width).abs() <= _widthEpsilon) return;
    _pendingCustomWidths[key] = width;
    if (_isHorizontallyEvictable(item)) {
      _pendingHasEvictable = true;
    }
    _scheduleFlush();
  }

  double _measureItemWidth(
    BuildContext context,
    GlassNavBarGroup group,
    GlassBarActionItem item,
    TextScaler textScaler,
    Locale? locale,
  ) {
    if (item is GlassBarTextItem) {
      final baseStyle =
          resolveBarItemTextStyle(context, item, const Color(0xFF000000));
      final effectiveStyle =
          item.textStyle == null ? baseStyle : baseStyle.merge(item.textStyle);
      final cacheKey = (
        item.title,
        effectiveStyle,
        widget.textDirection,
        textScaler,
        locale,
      );
      var textWidth = _textWidthCache[cacheKey];
      if (textWidth == null) {
        final painter = TextPainter(
          text: TextSpan(text: item.title, style: effectiveStyle),
          maxLines: 1,
          textDirection: widget.textDirection,
          textScaler: textScaler,
          locale: locale,
        )..layout();
        textWidth = painter.width.ceilToDouble();
        painter.dispose();
        debugHorizontalTextMeasureCount++;
        if (_textWidthCache.length >= _maxTextWidthCacheEntries) {
          _textWidthCache.clear();
        }
        _textWidthCache[cacheKey] = textWidth;
      }
      return math.max(
        group.crossExtent,
        textWidth + 2.0 * kBarItemTextHorizontalPadding,
      );
    }
    if (_isCustomMeasuredItem(item)) {
      final key = _customItemKeys[item];
      final measured = key == null ? null : _measuredCustomWidths[key];
      return measured ?? group.slotExtent;
    }
    return group.slotExtent;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final hasCustom = _registrationHasCustomItems(state.flowTo) ||
        (!identical(state.flowFrom, state.flowTo) &&
            _registrationHasCustomItems(state.flowFrom));
    if (hasCustom) {
      final keyMap = Map<GlassBarActionItem, Object>.identity();
      final activeKeys = <Object>{};
      // Index flowTo before flowFrom so the destination route wins if an unkeyed
      // instance appears on both registrations.
      _indexCustomItems(state.flowTo, keyMap, activeKeys);
      if (!identical(state.flowFrom, state.flowTo)) {
        _indexCustomItems(state.flowFrom, keyMap, activeKeys);
      }
      _customItemKeys = keyMap;
      _activeCustomKeys = activeKeys;
    } else {
      if (_customItemKeys.isNotEmpty) {
        _customItemKeys = Map<GlassBarActionItem, Object>.identity();
      }
      if (_activeCustomKeys.isNotEmpty) {
        _activeCustomKeys = const <Object>{};
      }
    }
    if (_measuredCustomWidths.isNotEmpty &&
        _measuredCustomWidths.keys
            .any((key) => !_activeCustomKeys.contains(key))) {
      _scheduleFlush();
    }

    final textScaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);

    return _CustomItemWidthScope(
      reportWidth: _reportCustomWidth,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final cache = Map<
              GlassNavBarRegistration,
              ({
                List<GlassNavBarGroup> leading,
                List<GlassNavBarGroup> trailing,
              })>.identity();

          ({
            List<GlassNavBarGroup> leading,
            List<GlassNavBarGroup> trailing,
          }) fittedFor(
            BuildContext sideContext,
            GlassNavBarRegistration registration,
          ) {
            return cache.putIfAbsent(registration, () {
              final leading = groupGlassNavBarItems(
                _itemsFor(sideContext, state, registration, _BarSide.leading),
                buttonSize: registration.buttonSize,
              );
              final trailing = groupGlassNavBarItems(
                _itemsFor(sideContext, state, registration, _BarSide.trailing),
                buttonSize: registration.buttonSize,
              );
              if (state.presenting != null || !availableWidth.isFinite) {
                return (leading: leading, trailing: trailing);
              }
              return fitGlassNavHorizontalGroups(
                leadingGroups: leading,
                trailingGroups: trailing,
                availableWidth: availableWidth,
                buttonSize: registration.buttonSize,
                widthOf: (group, item) => _measureItemWidth(
                  sideContext,
                  group,
                  item,
                  textScaler,
                  locale,
                ),
              );
            });
          }

          bool hasUnmeasuredEvictableInGroups(List<GlassNavBarGroup> groups) {
            for (final group in groups) {
              for (final item in group.items) {
                if (_isCustomMeasuredItem(item) &&
                    _isHorizontallyEvictable(item)) {
                  final key = _customItemKeys[item];
                  if (key != null && !_measuredCustomWidths.containsKey(key)) {
                    return true;
                  }
                }
              }
            }
            return false;
          }

          final fittedTo = fittedFor(context, state.flowTo);
          final hasUnmeasuredEvictableCustom =
              hasUnmeasuredEvictableInGroups(fittedTo.leading) ||
                  hasUnmeasuredEvictableInGroups(fittedTo.trailing);

          return _PinnedBarOverlapStack(
            checkOverlap: widget.checkOverlap && !hasUnmeasuredEvictableCustom,
            hasPendingMeasurement: () => _pendingHasEvictable,
            clipBehavior: Clip.none,
            children: [
              for (final side in _BarSide.values)
                Positioned.directional(
                  textDirection: widget.textDirection,
                  start: side == _BarSide.leading ? 0 : null,
                  end: side == _BarSide.trailing ? 0 : null,
                  top: 0,
                  child: _PinnedSide(
                    state: state,
                    groupsFor: (context, registration) {
                      final pair = fittedFor(context, registration);
                      return side == _BarSide.leading
                          ? pair.leading
                          : pair.trailing;
                    },
                    anchoredAtStart: (side == _BarSide.leading) ==
                        (widget.textDirection == TextDirection.ltr),
                    scaleAlignment: side == _BarSide.leading
                        ? AlignmentDirectional.centerStart
                        : AlignmentDirectional.centerEnd,
                    coverageScale: widget.coverageScale,
                    minCross: widget.minCross,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Passes the custom-item width collector down to horizontal [_ClusterItem]
/// slots without subscribing them to inherited rebuilds.
class _CustomItemWidthScope extends InheritedWidget {
  const _CustomItemWidthScope({
    required this.reportWidth,
    required super.child,
  });

  final void Function(GlassBarActionItem item, double width) reportWidth;

  static _CustomItemWidthScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_CustomItemWidthScope>();

  @override
  bool updateShouldNotify(_CustomItemWidthScope oldWidget) => false;
}

/// Reports the laid-out width of a single live horizontal custom-measured bar
/// item ([GlassBarCustomItem] or custom-child [GlassBarMenuItem]).
class _MeasureCustomItemWidth extends SingleChildRenderObjectWidget {
  const _MeasureCustomItemWidth({
    required this.item,
    required this.onWidth,
    required super.child,
  });

  final GlassBarActionItem item;
  final void Function(GlassBarActionItem item, double width) onWidth;

  @override
  _RenderMeasureCustomItemWidth createRenderObject(BuildContext context) =>
      _RenderMeasureCustomItemWidth(item: item, onWidth: onWidth);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureCustomItemWidth renderObject,
  ) {
    renderObject
      ..onWidth = onWidth
      ..item = item;
  }
}

class _RenderMeasureCustomItemWidth extends RenderProxyBox {
  _RenderMeasureCustomItemWidth({
    required GlassBarActionItem item,
    required void Function(GlassBarActionItem item, double width) onWidth,
  })  : _item = item,
        _onWidth = onWidth;

  GlassBarActionItem _item;
  set item(GlassBarActionItem value) {
    if (identical(_item, value)) return;
    _item = value;
    // Do NOT call markNeedsLayout() just because a parent rebuilt a non-const
    // custom bar-item wrapper: if our child's constraints or intrinsic size
    // actually change, Flutter's layout pass will invoke performLayout().
    // Re-report our already-known width so any new item identity is associated
    // immediately (no-op in _reportCustomWidth when width is unchanged).
    if (hasSize) {
      _onWidth(value, size.width);
    }
  }

  void Function(GlassBarActionItem item, double width) _onWidth;
  set onWidth(void Function(GlassBarActionItem item, double width) value) {
    _onWidth = value;
  }

  double? _lastWidth;

  @override
  void performLayout() {
    super.performLayout();
    final width = size.width;
    if (_lastWidth == null || (width - _lastWidth!).abs() > 0.5) {
      _lastWidth = width;
      _onWidth(_item, width);
    }
  }
}

/// [Stack] subclass that reports a debug [FlutterError] when the pinned
/// horizontal bar's leading and trailing clusters overlap at rest.
///
/// Subclassing [Stack] / [RenderStack] preserves hit-testing, paint order,
/// `Positioned.directional` layout, and `Stack` / `RenderStack` subtype checks,
/// with zero release-build overhead.
class _PinnedBarOverlapStack extends Stack {
  const _PinnedBarOverlapStack({
    required this.checkOverlap,
    this.hasPendingMeasurement,
    super.clipBehavior,
    super.children,
  });

  final bool checkOverlap;
  final bool Function()? hasPendingMeasurement;

  @override
  _RenderPinnedBarOverlapStack createRenderObject(BuildContext context) {
    return _RenderPinnedBarOverlapStack(
      checkOverlap: checkOverlap,
      hasPendingMeasurement: hasPendingMeasurement,
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderPinnedBarOverlapStack renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject
      ..hasPendingMeasurement = hasPendingMeasurement
      ..checkOverlap = checkOverlap;
  }
}

class _RenderPinnedBarOverlapStack extends RenderStack {
  _RenderPinnedBarOverlapStack({
    required bool checkOverlap,
    bool Function()? hasPendingMeasurement,
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  })  : _checkOverlap = checkOverlap,
        _hasPendingMeasurement = hasPendingMeasurement;

  static const double _overlapTolerance = 0.5;

  bool _checkOverlap;
  bool Function()? _hasPendingMeasurement;
  bool _deferredOverlapCheck = false;
  (double, double, double)? _lastReportedOverlap;

  set hasPendingMeasurement(bool Function()? value) {
    _hasPendingMeasurement = value;
    assert(() {
      if (_deferredOverlapCheck && _checkOverlap && !(value?.call() ?? false)) {
        markNeedsLayout();
      }
      return true;
    }());
  }

  set checkOverlap(bool value) {
    if (_checkOverlap == value) {
      assert(() {
        if (_deferredOverlapCheck &&
            _checkOverlap &&
            !(_hasPendingMeasurement?.call() ?? false)) {
          markNeedsLayout();
        }
        return true;
      }());
      return;
    }
    _checkOverlap = value;
    assert(() {
      if (_checkOverlap) {
        markNeedsLayout();
      } else {
        _deferredOverlapCheck = false;
        _lastReportedOverlap = null;
      }
      return true;
    }());
  }

  @override
  void performLayout() {
    super.performLayout();
    assert(() {
      _debugCheckClusterOverlap();
      return true;
    }());
  }

  void _debugCheckClusterOverlap() {
    if (!_checkOverlap || !constraints.hasBoundedWidth || size.width <= 0) {
      _deferredOverlapCheck = false;
      _lastReportedOverlap = null;
      return;
    }
    // If a custom-measured child changed width during this layout pass, its
    // live width is queued in `_pendingCustomWidths` for a post-frame refit.
    // Defer the overlap assertion by one frame so an evictable custom item
    // growing wider can collapse cleanly into `•••` without a spurious layout
    // error, while guaranteeing re-verification on the flushed frame if the
    // overlap remains uncollapsible.
    if (_hasPendingMeasurement?.call() ?? false) {
      _deferredOverlapCheck = true;
      _lastReportedOverlap = null;
      return;
    }
    _deferredOverlapCheck = false;
    final leading = firstChild;
    final trailing = leading == null ? null : childAfter(leading);
    if (leading == null || trailing == null) {
      _lastReportedOverlap = null;
      return;
    }
    final leadingWidth = leading.size.width;
    final trailingWidth = trailing.size.width;
    final availableWidth = size.width;
    if (leadingWidth <= 0 || trailingWidth <= 0) {
      _lastReportedOverlap = null;
      return;
    }
    final overflow = leadingWidth + trailingWidth - availableWidth;
    if (overflow <= _overlapTolerance) {
      _lastReportedOverlap = null;
      return;
    }
    final signature = (leadingWidth, trailingWidth, availableWidth);
    if (_lastReportedOverlap == signature) return;
    _lastReportedOverlap = signature;

    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError.fromParts([
          ErrorSummary(
            'GlassNavPinnedHost leading and trailing clusters overlap by '
            '${overflow.toStringAsFixed(1)} pt.',
          ),
          ErrorDescription(
            'Leading cluster width (${leadingWidth.toStringAsFixed(1)} pt) + '
            'trailing cluster width (${trailingWidth.toStringAsFixed(1)} pt) '
            'exceeds available bar width '
            '(${availableWidth.toStringAsFixed(1)} pt).',
          ),
          ErrorHint(
            'Lower GlassBarItem.visibilityPriority on secondary items (passive '
            'GlassBarItem.custom entries without onTap are only dropped at '
            'GlassBarItemVisibilityPriority.low), reduce item counts or widths, '
            'or group secondary actions into a GlassBarItem.menu.',
          ),
        ]),
        library: 'liquid_glass_widgets',
        context: ErrorDescription('during layout of $runtimeType'),
      ),
    );
  }
}

/// Which edge of the bar a cluster is anchored to.
///
/// Direction-relative, not absolute: the leading cluster sits on the left in
/// LTR and on the right in RTL, matching the bar's own leading slot.
enum _BarSide { leading, trailing }

/// One glass shell's worth of items within a cluster.
///
/// Mirrors the grouping iOS 26 derives from `UIBarButtonItem.sharesBackground`
/// and `hidesSharedBackground`: consecutive shared items form one capsule, and
/// anything else stands alone.
///
/// Shared with [GlassAppBar]'s in-route fallback so the two paths group and
/// size items identically; this library is not exported from the package
/// barrel.
@immutable
class GlassNavBarGroup {
  /// Creates a group of items sharing one background.
  const GlassNavBarGroup({
    required this.items,
    required this.background,
    this.axis = Axis.horizontal,
    this.buttonSize,
  });

  /// The items sharing this group's background, leading to trailing.
  final List<GlassBarActionItem> items;

  /// How this group's background is drawn, taken from its items.
  final GlassBarItemBackground background;

  /// The direction the group's items run in: along a horizontal bar, or down
  /// iPhone Duo's vertical strip.
  final Axis axis;

  /// Optional diameter override for standalone buttons in a horizontal bar.
  ///
  /// Defaults to [GlassNavPinnedMetrics.backDiameter] (`44.0`) when null.
  final double? buttonSize;

  /// Whether a glass shell is drawn behind [items].
  bool get glass =>
      background != GlassBarItemBackground.none &&
      background != GlassBarItemBackground.own;

  /// Thickness of the shell across the bar: its height in a horizontal bar,
  /// its width in the vertical strip.
  ///
  /// A lone item's shell is as high as it is wide, so at half its height the
  /// rounded rectangle [borderRadius] describes *is* a circle. In the strip
  /// every control is [GlassVerticalBarMetrics.controlExtent] wide.
  double get crossExtent => axis == Axis.vertical
      ? GlassVerticalBarMetrics.controlExtent
      : buttonSize ?? GlassNavPinnedMetrics.backDiameter;

  /// Corner radius of the group's glass shell before any morph scale.
  ///
  /// Half of [crossExtent] so a single-item group is always a true circle and a
  /// multi-item capsule always has semicircular stadium ends.
  double get borderRadius => crossExtent / 2.0;

  /// Length of an icon slot along the bar.
  ///
  /// Square with [crossExtent] in a horizontal bar. In the strip a lone item
  /// is a circle too, while a capsule of several gives each item
  /// [GlassVerticalBarMetrics.itemExtent].
  double get slotExtent => axis == Axis.vertical &&
          background == GlassBarItemBackground.shared &&
          items.length > 1
      ? GlassVerticalBarMetrics.itemExtent
      : crossExtent;

  /// Space between [items] at [index] and the one after it.
  ///
  /// [GlassNavPinnedMetrics.slotGap] between two icons of a shared horizontal
  /// capsule. Text and custom items bring their own padding, and the strip
  /// spaces its items through [slotExtent].
  double gapAfter(int index) => gapBetween(
        items[index],
        index + 1 < items.length ? items[index + 1] : null,
      );

  /// [gapAfter] for any two neighbours in this group's shell.
  double gapBetween(GlassBarActionItem item, GlassBarActionItem? next) =>
      axis == Axis.horizontal &&
              background == GlassBarItemBackground.shared &&
              next != null &&
              _isIconItem(item) &&
              _isIconItem(next)
          ? GlassNavPinnedMetrics.slotGap
          : 0.0;

  static bool _isIconItem(GlassBarActionItem item) =>
      item is! GlassBarTextItem && !_isCustomMeasuredItem(item);

  /// Press-stretch factor for the shell.
  ///
  /// Shared capsules, text pills, and custom-child menu pills use
  /// [GlassNavPinnedMetrics.capsuleStretch] (`0.15`) so wider pills do not
  /// over-stretch; circular standalone icons keep
  /// [GlassNavPinnedMetrics.buttonStretch] (`0.5`).
  double get stretch => background == GlassBarItemBackground.shared ||
          items.any((item) =>
              item is GlassBarTextItem ||
              (item is GlassBarMenuItem && item.child != null))
      ? GlassNavPinnedMetrics.capsuleStretch
      : GlassNavPinnedMetrics.buttonStretch;

  /// Highest [GlassBarItemVisibilityPriority] among [items], defaulting to
  /// [GlassBarItemVisibilityPriority.standard] when empty.
  GlassBarItemVisibilityPriority get visibilityPriority {
    if (items.isEmpty) return GlassBarItemVisibilityPriority.standard;
    var highest = items.first.visibilityPriority;
    for (var i = 1; i < items.length; i++) {
      final candidate = items[i].visibilityPriority;
      if (candidate.index > highest.index) highest = candidate;
    }
    return highest;
  }

  /// Whether [item] is one of [items] — by identity, or by `id` where it has
  /// one, as items are matched across routes.
  bool contains(GlassBarActionItem item) => items.any((candidate) =>
      identical(candidate, item) ||
      (item.id != null && candidate.id == item.id));
}

/// Splits a cluster's items into the shells that will actually be drawn.
///
/// Runs of [GlassBarItemBackground.shared] items collapse into one group;
/// every other item stands alone, so it can be given its own shell or none.
/// A [GlassBarItem.spacer] ends a run, so the items either side of it draw
/// separate shells.
///
/// Shared with [GlassAppBar]'s in-route fallback; this library is not exported
/// from the package barrel.
List<GlassNavBarGroup> groupGlassNavBarItems(
  List<GlassBarItem> items, {
  Axis axis = Axis.horizontal,
  double? buttonSize,
}) {
  final groups = <GlassNavBarGroup>[];
  var run = <GlassBarActionItem>[];

  void flushRun() {
    if (run.isEmpty) return;
    groups.add(GlassNavBarGroup(
      items: run,
      background: GlassBarItemBackground.shared,
      axis: axis,
      buttonSize: buttonSize,
    ));
    run = <GlassBarActionItem>[];
  }

  for (final item in items) {
    // A spacer: the only item that is not an action.
    if (item is! GlassBarActionItem) {
      flushRun();
      continue;
    }
    assert(
      item.tintColor == null ||
          item.background != GlassBarItemBackground.shared,
      'GlassBarItem.tintColor is only supported for '
      'GlassBarItemBackground.separate items. A shared capsule is a single '
      'glass mesh and cannot tint individual slots. Set background: '
      'GlassBarItemBackground.separate to use tintColor.',
    );
    if (item.background == GlassBarItemBackground.shared) {
      run.add(item);
      continue;
    }
    flushRun();
    groups.add(GlassNavBarGroup(
      items: [item],
      background: item.background,
      axis: axis,
      buttonSize: buttonSize,
    ));
  }
  flushRun();
  return groups;
}

/// The two sides a group interpolates between at [progress].
///
/// A glass shell and a bare item cannot morph into one another, because that
/// would mean fading glass in or out. Dropping the side that is not showing
/// turns the pair into an exit followed by an entrance, which the single
/// switch at [GlassNavPinnedMetrics.swapAt] already handles.
({GlassNavBarGroup? from, GlassNavBarGroup? to}) _resolveGroupSides(
  GlassNavBarGroup? from,
  GlassNavBarGroup? to,
  double progress,
) {
  if (from != null && to != null && from.glass != to.glass) {
    return GlassNavPinnedMetrics.showsIncomingAt(progress)
        ? (from: null, to: to)
        : (from: from, to: null);
  }
  return (from: from, to: to);
}

/// Identity carried by the ••• item a crowded strip overflows into, so it
/// holds its place across routes like any item with an `id`.
const Object _overflowItemId = #glassNavOverflowItem;

/// Whether [item] emits at least one entry inside a synthesized `•••` overflow
/// menu built by [_buildOverflowMenuEntries].
bool _contributesOverflowMenuEntry(GlassBarActionItem item) {
  if (item is GlassBarMenuItem) return item.menuItems.isNotEmpty;
  return item.hasTap;
}

/// Converts overflowed bar items into [GlassMenuItem] / [GlassMenuDivider]
/// entries for a synthesized `•••` overflow capsule.
///
/// Shared between [fitGlassNavStripGroups] and [fitGlassNavHorizontalGroups].
List<Widget> _buildOverflowMenuEntries(List<GlassBarActionItem> overflow) {
  final entries = <Widget>[];
  for (final item in overflow) {
    if (item is GlassBarMenuItem) {
      if (entries.isNotEmpty && item.menuItems.isNotEmpty) {
        entries.add(const GlassMenuDivider());
      }
      entries.addAll(item.menuItems);
      continue;
    }
    if (!item.hasTap) continue;
    entries.add(GlassMenuItem(
      title: item.label ?? (item is GlassBarTextItem ? item.title : ''),
      icon: switch (item) {
        GlassBarIconItem(:final icon) => icon,
        GlassBarSheetItem(:final icon) => icon,
        _ => null,
      },
      enabled: item.enabled,
      onTap:
          item is GlassBarSheetItem ? () => item.onPresent(null) : item.onTap,
    ));
  }
  return entries;
}

/// Whether [item] may be evicted when fitting horizontal pinned bar clusters.
///
/// The automatic back button and items marked
/// [GlassBarItemVisibilityPriority.pinned] are always preserved. Passive
/// [GlassBarItem.custom] items (`!hasTap`) cannot be represented inside the
/// `•••` menu and are only dropped when explicitly marked
/// [GlassBarItemVisibilityPriority.low].
bool _isHorizontallyEvictable(GlassBarActionItem item) {
  if (identical(item.id, _backItemId)) return false;
  if (item.visibilityPriority == GlassBarItemVisibilityPriority.pinned) {
    return false;
  }
  if (!item.hasTap) {
    return item.visibilityPriority == GlassBarItemVisibilityPriority.low;
  }
  return true;
}

/// Fits a horizontal pinned bar's leading and trailing groups into
/// [availableWidth] logical pixels, respecting
/// [GlassBarActionItem.visibilityPriority].
///
/// Evicts the lowest-priority evictable item first (`low` → `standard` →
/// `high`). Ties within a priority tier drop the item closest to the centre of
/// the bar from whichever remaining cluster is currently wider (breaking width
/// ties in favour of the trailing cluster). Any overflowed actionable items
/// from either side are merged in reading order (leading, then trailing) into a
/// single trailing `•••` [GlassBarMenuItem] carrying [_overflowItemId].
///
/// If the eviction pass neither fits within [availableWidth] nor strictly
/// narrows the total occupied width (for example, replacing a lone icon with an
/// equally wide or wider `•••` button), the original groups are returned
/// unchanged.
///
/// Public for testing; held back from the barrel's `show` clause.
@visibleForTesting
({List<GlassNavBarGroup> leading, List<GlassNavBarGroup> trailing})
    fitGlassNavHorizontalGroups({
  required List<GlassNavBarGroup> leadingGroups,
  required List<GlassNavBarGroup> trailingGroups,
  required double availableWidth,
  required double Function(GlassNavBarGroup group, GlassBarActionItem item)
      widthOf,
  double? buttonSize,
  String overflowLabel = 'More',
}) {
  const tolerance = _RenderPinnedBarOverlapStack._overlapTolerance;
  if (!availableWidth.isFinite) {
    return (leading: leadingGroups, trailing: trailingGroups);
  }

  double sideWidth(
    List<GlassNavBarGroup> originals,
    List<List<GlassBarActionItem>> current,
  ) {
    var total = 0.0;
    var nonEmpty = 0;
    for (var i = 0; i < current.length; i++) {
      final items = current[i];
      if (items.isEmpty) continue;
      if (nonEmpty > 0) total += GlassNavPinnedMetrics.groupGap;
      nonEmpty++;
      final group = originals[i];
      for (var j = 0; j < items.length; j++) {
        total += widthOf(group, items[j]);
        if (j + 1 < items.length) {
          total += group.gapBetween(items[j], items[j + 1]);
        }
      }
    }
    return total;
  }

  final leadingCurrent = [
    for (final group in leadingGroups) List<GlassBarActionItem>.of(group.items),
  ];
  final trailingCurrent = [
    for (final group in trailingGroups)
      List<GlassBarActionItem>.of(group.items),
  ];

  final overflowButtonWidth = buttonSize ?? GlassNavPinnedMetrics.backDiameter;

  double combinedWidth({
    required double leadingW,
    required double trailingW,
    required bool hasOverflowButton,
  }) {
    final effectiveTrailingW = hasOverflowButton
        ? trailingW +
            (trailingW > 0 ? GlassNavPinnedMetrics.groupGap : 0.0) +
            overflowButtonWidth
        : trailingW;
    final centerGap = (leadingW > 0 && effectiveTrailingW > 0)
        ? GlassNavPinnedMetrics.groupGap
        : 0.0;
    return leadingW + centerGap + effectiveTrailingW;
  }

  var leadingW = sideWidth(leadingGroups, leadingCurrent);
  var trailingW = sideWidth(trailingGroups, trailingCurrent);
  final originalWidth = combinedWidth(
    leadingW: leadingW,
    trailingW: trailingW,
    hasOverflowButton: false,
  );
  if (originalWidth <= availableWidth + tolerance) {
    return (leading: leadingGroups, trailing: trailingGroups);
  }

  final evicted = Set<GlassBarActionItem>.identity();
  var hasOverflowButton = false;
  var currentTotal = originalWidth;

  while (currentTotal > availableWidth + tolerance) {
    int? minPriority;
    void scanMin(List<List<GlassBarActionItem>> lists) {
      for (final items in lists) {
        for (final item in items) {
          if (!_isHorizontallyEvictable(item)) continue;
          final rank = item.visibilityPriority.index;
          if (minPriority == null || rank < minPriority!) {
            minPriority = rank;
          }
        }
      }
    }

    scanMin(leadingCurrent);
    scanMin(trailingCurrent);
    if (minPriority == null) break;

    (int groupIndex, int itemIndex)? leadingCandidate;
    for (var g = leadingCurrent.length - 1;
        g >= 0 && leadingCandidate == null;
        g--) {
      final items = leadingCurrent[g];
      for (var i = items.length - 1; i >= 0; i--) {
        final item = items[i];
        if (_isHorizontallyEvictable(item) &&
            item.visibilityPriority.index == minPriority) {
          leadingCandidate = (g, i);
          break;
        }
      }
    }

    (int groupIndex, int itemIndex)? trailingCandidate;
    for (var g = 0;
        g < trailingCurrent.length && trailingCandidate == null;
        g++) {
      final items = trailingCurrent[g];
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        if (_isHorizontallyEvictable(item) &&
            item.visibilityPriority.index == minPriority) {
          trailingCandidate = (g, i);
          break;
        }
      }
    }

    final bool evictFromLeading = leadingCandidate != null &&
        (trailingCandidate == null || leadingW > trailingW);
    final (groupIndex, itemIndex) =
        evictFromLeading ? leadingCandidate : trailingCandidate!;
    final removed = evictFromLeading
        ? leadingCurrent[groupIndex].removeAt(itemIndex)
        : trailingCurrent[groupIndex].removeAt(itemIndex);
    evicted.add(removed);
    if (!hasOverflowButton && _contributesOverflowMenuEntry(removed)) {
      hasOverflowButton = true;
    }

    leadingW = sideWidth(leadingGroups, leadingCurrent);
    trailingW = sideWidth(trailingGroups, trailingCurrent);
    currentTotal = combinedWidth(
      leadingW: leadingW,
      trailingW: trailingW,
      hasOverflowButton: hasOverflowButton,
    );
  }

  if (evicted.isEmpty ||
      (currentTotal > availableWidth + tolerance &&
          currentTotal >= originalWidth)) {
    return (leading: leadingGroups, trailing: trailingGroups);
  }

  List<GlassNavBarGroup> rebuildGroups(
    List<GlassNavBarGroup> originals,
    List<List<GlassBarActionItem>> current,
  ) =>
      [
        for (var i = 0; i < current.length; i++)
          if (current[i].isNotEmpty)
            GlassNavBarGroup(
              items: current[i],
              background: originals[i].background,
              axis: originals[i].axis,
              buttonSize: originals[i].buttonSize,
            ),
      ];

  final overflow = <GlassBarActionItem>[
    for (final group in leadingGroups)
      for (final item in group.items)
        if (evicted.contains(item)) item,
    for (final group in trailingGroups)
      for (final item in group.items)
        if (evicted.contains(item)) item,
  ];
  final entries = _buildOverflowMenuEntries(overflow);
  final fittedLeading = rebuildGroups(leadingGroups, leadingCurrent);
  final fittedTrailing = rebuildGroups(trailingGroups, trailingCurrent);
  if (entries.isNotEmpty) {
    fittedTrailing.add(
      GlassNavBarGroup(
        items: [
          GlassBarMenuItem(
            icon: const Icon(CupertinoIcons.ellipsis),
            menuItems: entries,
            id: _overflowItemId,
            label: overflowLabel,
            background: GlassBarItemBackground.separate,
            useRootOverlay:
                overflow.any((i) => i is GlassBarMenuItem && i.useRootOverlay),
          ),
        ],
        background: GlassBarItemBackground.separate,
        buttonSize: buttonSize,
      ),
    );
  }
  return (leading: fittedLeading, trailing: fittedTrailing);
}

/// Fits a strip's groups into [available] points of height.
///
/// Natively, a strip that runs out of room keeps what fits from the top and
/// collapses the rest into a ••• menu at the end: whole groups while they fit,
/// then as many items of the next as still do — split off into a group of
/// their own, a lone one standing as a circle — and everything after that
/// becomes an entry in the menu. A [GlassBarItem.menu] among them contributes
/// its own entries.
///
/// Shared with [GlassPinnedBarChrome]'s in-route strip; this library is not
/// exported from the package barrel.
List<GlassNavBarGroup> fitGlassNavStripGroups(
  List<GlassNavBarGroup> groups,
  double available,
) {
  double extentOf(int count, GlassBarItemBackground background) =>
      count == 1 || background != GlassBarItemBackground.shared
          ? count * GlassVerticalBarMetrics.controlExtent
          : count * GlassVerticalBarMetrics.itemExtent;

  var total = 0.0;
  for (final group in groups) {
    if (total > 0) total += GlassVerticalBarMetrics.spacing;
    total += extentOf(group.items.length, group.background);
  }
  if (total <= available) return groups;

  // Room for everything that stays, with the ••• circle held back at the end.
  final budget = available -
      GlassVerticalBarMetrics.controlExtent -
      GlassVerticalBarMetrics.spacing;
  final kept = <GlassNavBarGroup>[];
  final overflow = <GlassBarActionItem>[];
  var used = 0.0;
  for (final group in groups) {
    if (overflow.isNotEmpty) {
      overflow.addAll(group.items);
      continue;
    }
    final gap = kept.isEmpty ? 0.0 : GlassVerticalBarMetrics.spacing;
    final extent = extentOf(group.items.length, group.background);
    if (used + gap + extent <= budget) {
      kept.add(group);
      used += gap + extent;
      continue;
    }
    var fits = 0;
    while (fits < group.items.length &&
        used + gap + extentOf(fits + 1, group.background) <= budget) {
      fits++;
    }
    if (fits > 0) {
      kept.add(GlassNavBarGroup(
        items: group.items.sublist(0, fits),
        background:
            fits == 1 ? GlassBarItemBackground.separate : group.background,
        axis: Axis.vertical,
      ));
      used += gap + extentOf(fits, group.background);
    }
    overflow.addAll(group.items.sublist(fits));
  }

  final entries = _buildOverflowMenuEntries(overflow);
  if (entries.isEmpty) return kept;
  return [
    ...kept,
    GlassNavBarGroup(
      items: [
        GlassBarMenuItem(
          icon: const Icon(CupertinoIcons.ellipsis),
          menuItems: entries,
          id: _overflowItemId,
          background: GlassBarItemBackground.separate,
          useRootOverlay:
              overflow.any((i) => i is GlassBarMenuItem && i.useRootOverlay),
        ),
      ],
      background: GlassBarItemBackground.separate,
      axis: Axis.vertical,
    ),
  ];
}

/// How much of a group is drawn at [state]'s progress: its materialize phase,
/// or 1.0 for a group both routes have.
///
/// The run asks before laying out, and a group at zero is not built at all.
/// Asked of the materialize phase rather than of a hard switch: a group
/// part-way through its window is still drawing, and dropping it there would
/// pop the very transition the window exists to play.
double _groupPhaseAt(
  BuildContext context,
  GlassNavPinnedState state,
  GlassNavBarGroup? from,
  GlassNavBarGroup? to,
) {
  final sides = _resolveGroupSides(from, to, state.flowProgress);
  if (sides.from == null && sides.to == null) return 0.0;
  return GlassNavPinnedHost.phaseFor(
    context,
    state,
    inFrom: sides.from != null,
    inTo: sides.to != null,
  );
}

/// Identity carried by the automatic back button.
///
/// Gives it the same standing as an item with an explicit `id`, so a back
/// button that survives a transition holds its place instead of being matched
/// positionally against whatever the destination happens to put first.
const Object _backItemId = #glassNavBackItem;

/// Hold duration before long-pressing the pinned back button opens the
/// navigation history menu (matches iOS `UINavigationBar`).
const Duration _kBackHistoryHoldDuration = Duration(milliseconds: 600);

/// Finger travel required after the back-history menu opens before continuous
/// glide-to-select arms, preventing thumb jitter on finger lift from
/// activating the topmost ancestor row accidentally.
const double _kBackHistoryGlideSlop = 10.0;

/// Width of the back-button navigation history menu in logical pixels.
///
/// Matches iOS 27 `_UIContextMenuListView` (`250.0 pt`).
const double _kBackHistoryMenuWidth = 250.0;

/// The automatic back button, as an ordinary item.
///
/// Built here rather than stored on the registration because its label is
/// localised, and that needs a context. It shares with nothing, which is what
/// makes a back-only cluster the circle it has always been.
GlassBarIconItem _backItem(
  BuildContext context,
  GlassNavPinnedState state,
  GlassNavBarRegistration registration,
  Axis axis,
) {
  return GlassBarIconItem(
    icon: barBackIconFor(
      axis,
      color: CupertinoDynamicColor.maybeResolve(
        registration.backButtonColor,
        context,
      ),
    ),
    id: _backItemId,
    label: Localizations.of<CupertinoLocalizations>(
          context,
          CupertinoLocalizations,
        )?.backButtonLabel ??
        // The same string DefaultCupertinoLocalizations returns, for apps
        // that ship no localizations delegates at all.
        'Back',
    background: GlassBarItemBackground.separate,
    visibilityPriority: GlassBarItemVisibilityPriority.high,
    onTap: () {
      final onBack = registration.onBack;
      if (onBack != null) {
        onBack();
      } else {
        state.topRoute.navigator?.maybePop();
      }
    },
  );
}

/// Everything one edge of the bar renders for [registration], back button
/// included, with its spacers still in place to split it into groups.
List<GlassBarItem> _itemsFor(
  BuildContext context,
  GlassNavPinnedState state,
  GlassNavBarRegistration registration,
  _BarSide side, {
  Axis axis = Axis.horizontal,
}) {
  if (side == _BarSide.trailing) return registration.actions;
  final leading = registration.leading;
  if (!registration.showsBackButton) return leading;
  return [_backItem(context, state, registration, axis), ...leading];
}

/// Whether [item] belongs in iPhone Duo's strip, or in the row beside the
/// title when [vertical] is false.
///
/// A spacer belongs in both, so it still splits whichever items it sits
/// between.
bool _goesInStrip(GlassBarItem item, {required bool vertical}) =>
    item is! GlassBarActionItem || item.goesVertical == vertical;

/// One run of pinned chrome: an edge of the bar, or iPhone Duo's strip.
///
/// Resolves each route's groups through [groupsFor] and renders one
/// [_PinnedGroup] per pair [matchGlassNavGroups] makes of them, so a shell
/// follows its items when a spacer changes how many groups a route has.
class _PinnedSide extends StatelessWidget {
  const _PinnedSide({
    required this.state,
    required this.groupsFor,
    required this.anchoredAtStart,
    required this.scaleAlignment,
    required this.coverageScale,
    this.axis = Axis.horizontal,
    this.minCross = 0.0,
  });

  final GlassNavPinnedState state;

  /// The groups this run draws for one route, in reading order.
  final List<GlassNavBarGroup> Function(
    BuildContext context,
    GlassNavBarRegistration registration,
  ) groupsFor;

  /// Whether groups are matched and placed from the box's left edge — its top
  /// edge in the strip — so each cluster grows away from the edge it is
  /// pinned to.
  final bool anchoredAtStart;

  /// The point the run retreats towards when an unregistered route covers it.
  final AlignmentGeometry scaleAlignment;

  /// Retreat factor applied when an unregistered route covers the bar.
  final double coverageScale;

  /// The direction groups run in.
  final Axis axis;

  /// Minimum thickness of the run across its axis at rest.
  ///
  /// Centres shells vertically inside a taller toolbar without bounding
  /// `maxHeight`, so the gel swell is never clamped.
  final double minCross;

  @override
  Widget build(BuildContext context) {
    if (coverageScale <= 0.01) return const SizedBox.shrink();

    // Groups follow the forward choreography: on a pop the roles swap, so
    // the same forward morph plays toward the destination's clusters.
    final fromGroups = groupsFor(context, state.flowFrom);
    final toGroups = groupsFor(context, state.flowTo);
    if (fromGroups.isEmpty && toGroups.isEmpty) return const SizedBox.shrink();

    // The groups are laid out in reading order, so which end of the list sits
    // against the edge the run is pinned to depends on the text direction.
    final fromStart = axis == Axis.vertical ||
        anchoredAtStart == (Directionality.of(context) == TextDirection.ltr);

    // A group's place, counted from the pinned edge.
    int? placeIn(List<GlassNavBarGroup> list, GlassNavBarGroup? group) {
      if (group == null) return null;
      final index = list.indexOf(group);
      return fromStart ? index : list.length - 1 - index;
    }

    final shells = <_Shell>[
      for (final pair in matchGlassNavGroups(
        fromGroups,
        toGroups,
        anchoredAtStart: fromStart,
      ))
        (
          from: pair.from,
          to: pair.to,
          fromPlace: placeIn(fromGroups, pair.from),
          toPlace: placeIn(toGroups, pair.to),
        ),
    ];

    // Keyed by the place a shell holds on the route it leaves, which is where
    // it was drawn the frame before, at rest or mid-morph alike: a glass
    // surface that remounts pops its backdrop. A group only the incoming route
    // has takes its own place, which is where the next transition will find
    // it — unless a shell that followed its items still holds that place.
    final leaving = {
      for (final shell in shells)
        if (shell.fromPlace != null) shell.fromPlace,
    };
    Key keyOf(_Shell shell) {
      final place = shell.fromPlace ?? shell.toPlace!;
      if (shell.fromPlace != null || !leaving.contains(place)) {
        return ValueKey<int>(place);
      }
      return ValueKey<({int entering})>((entering: place));
    }

    // Under a presentation only the group the sheet came out of is still the
    // shell's; the route has the rest. See [GlassNavPinnedState.presenting].
    final presenting = state.presenting;

    bool holdsPresenting(GlassNavBarGroup? group) =>
        presenting == null || (group != null && group.contains(presenting));

    // Shells move between their places on the clock their contents morph on.
    final positionT = GlassNavMorphCurve.instance
        .transform(GlassNavPinnedMetrics.morphProgressAt(state.flowProgress))
        .clamp(0.0, 1.0);

    // A group only one route has buds out of a neighbour both routes have,
    // as iOS 27 grows it out of the shell beside it, and merges back into it
    // on the way out. Both shells draw into the run's layer for the length of
    // the transition, so their glass joins while they overlap and parts as
    // they separate. Not under the plain cross-fade or reduce motion, where
    // the group materializes on its own, and only between shells drawing the
    // run's own material: grouped glass takes the layer's settings.
    final budding = !state.settled &&
        !state.crossFade &&
        presenting == null &&
        state.transition != GlassEffectTransition.identity &&
        !GlassAccessibilityData.of(context).reduceMotion;
    bool buds(GlassNavBarGroup group) =>
        group.glass && !group.items.any(barItemHasCustomShellMaterial);

    // The neighbour a group buds from: the one beyond it, which it pushes
    // away, or else the one nearer the edge.
    _Shell? partnerOf(_Shell shell) {
      if (!budding || (shell.from != null) == (shell.to != null)) return null;
      final entering = shell.from == null;
      if (!buds(entering ? shell.to! : shell.from!)) return null;
      final place = entering ? shell.toPlace! : shell.fromPlace!;
      for (final offset in const [1, -1]) {
        for (final other in shells) {
          final from = other.from;
          final to = other.to;
          if (from == null || to == null || !buds(from) || !buds(to)) continue;
          if ((entering ? other.toPlace : other.fromPlace) == place + offset) {
            return other;
          }
        }
      }
      return null;
    }

    final partners = {for (final shell in shells) shell: partnerOf(shell)};

    // A shell's thickness across a horizontal run at rest, interpolated as
    // its group's is. See [_RunParentData.restCross].
    double? restCrossOf(_Shell shell) => axis == Axis.vertical
        ? null
        : lerpDouble(
            (shell.from ?? shell.to)!.crossExtent,
            (shell.to ?? shell.from)!.crossExtent,
            positionT,
          );
    final reshaping = partners.values.whereType<_Shell>().toSet();

    final children = <Widget>[];
    for (final shell in shells) {
      if (!holdsPresenting(shell.to)) continue;
      final partner = partners[shell];
      final Widget group;
      if (partner == null) {
        final phase = _groupPhaseAt(context, state, shell.from, shell.to);
        if (phase <= 0.0) continue;
        // The room leads the glass: a shell has made most of its room while
        // it is still faint, so it is never drawn over a neighbour at any
        // strength that shows.
        final room = Curves.easeOutQuint.transform(phase);
        group = _RunChild(
          key: keyOf(shell),
          fromPlace: shell.fromPlace,
          toPlace: shell.toPlace,
          fromRoom: room,
          toRoom: room,
          restCross: restCrossOf(shell),
          child: IgnorePointer(
            ignoring: shell.to == null,
            child: _PinnedGroup(
              state: state,
              from: shell.from,
              to: shell.to,
              anchoredAtStart: anchoredAtStart,
              reshapes: reshaping.contains(shell),
              grouped: reshaping.contains(shell),
            ),
          ),
        );
      } else {
        // A bud starts inside its partner, flush with the end it leaves
        // from, and takes its full room on the route that has it, so the
        // partner moves aside from the first frame; a merge runs the other
        // way.
        final entering = shell.from == null;
        group = _RunChild(
          key: keyOf(shell),
          fromPlace: entering ? partner.fromPlace : shell.fromPlace,
          toPlace: entering ? shell.toPlace : partner.toPlace,
          fromRoom: entering ? 0.0 : 1.0,
          toRoom: entering ? 1.0 : 0.0,
          flushFar: entering
              ? shell.toPlace! > partner.toPlace!
              : shell.fromPlace! > partner.fromPlace!,
          restCross: restCrossOf(shell),
          child: IgnorePointer(
            ignoring: shell.to == null,
            child: _PinnedGroup(
              state: state,
              from: shell.from,
              to: shell.to,
              anchoredAtStart: anchoredAtStart,
              buds: true,
              grouped: true,
            ),
          ),
        );
      }
      children.add(group);
    }

    Widget run = _PinnedRun(
      axis: axis,
      anchoredAtStart: anchoredAtStart,
      spacing: axis == Axis.vertical
          ? GlassVerticalBarMetrics.spacing
          : GlassNavPinnedMetrics.groupGap,
      positionT: positionT,
      minCross: minCross,
      children: children,
    );

    // Unconditional, so no shell remounts when a bud starts: with no grouped
    // shell in it the layer has nothing to draw and paints straight through.
    // The blend rises and falls with the parting: none while the bud is still
    // inside its partner, where it would swell the partner's end, the most as
    // a bridge between them, and none again by the time they reach their
    // places.
    run = AdaptiveLiquidGlassLayer(
      settings: GlassThemeHelpers.resolveSettings(
        context,
        explicit: DefaultButtonSettings.of(context),
      ),
      quality: GlassThemeHelpers.resolveQuality(context),
      blendAmount: _budBlend * math.sin(math.pi * positionT),
      platformViewBackdrop: state.flowTo.platformViewBackdrop,
      child: run,
    );

    return Transform.scale(
      scale: coverageScale,
      alignment: scaleAlignment,
      child: IgnorePointer(ignoring: !state.interactive, child: run),
    );
  }
}

/// How far apart, in logical pixels, a bud and its partner blend at the height
/// of their parting.
const double _budBlend = 20.0;

/// One shell [_PinnedSide] draws: a group on either route or both, and where
/// each sits counted from the pinned edge.
typedef _Shell = ({
  GlassNavBarGroup? from,
  GlassNavBarGroup? to,
  int? fromPlace,
  int? toPlace,
});

/// Where a shell sits in each route's run, and how much of it is drawn.
class _RunParentData extends ContainerBoxParentData<RenderBox> {
  /// Place on the outgoing route, counted from the pinned edge.
  int? fromPlace;

  /// Place on the incoming route, counted from the pinned edge.
  int? toPlace;

  /// How much of its room the shell takes in the outgoing run, from 0 to 1.
  double fromRoom = 1.0;

  /// How much of its room the shell takes in the incoming run, from 0 to 1.
  double toRoom = 1.0;

  /// Whether, sharing a place with the shell it buds from or merges into, the
  /// shell sits flush with that shell's far end rather than its near one.
  bool flushFar = false;

  /// The shell's thickness across the run at rest, without its gel swell.
  ///
  /// A shell in a horizontal bar walks back half of its swell itself, so it
  /// is placed across the run by this rather than by its swollen size;
  /// placed by that, the shells beside a swelling one would sink. Null in the
  /// strip, where groups centre across their column as they are.
  double? restCross;
}

/// Lays a run's shells out at the places [_RunChild] gives them, interpolated
/// from the outgoing route's run to the incoming one's.
///
/// A [Flex] would drop a shell from its layout the frame it stops drawing, and
/// jump everything beyond it by its width. Here a shell's room grows and
/// shrinks with its materialize phase instead, so its neighbours open or close
/// the gap as it materializes or dissolves; and a shell whose items moved to
/// another place travels there rather than swapping with its neighbours at the
/// configuration swap.
class _PinnedRun extends MultiChildRenderObjectWidget {
  const _PinnedRun({
    required this.axis,
    required this.anchoredAtStart,
    required this.spacing,
    required this.positionT,
    this.minCross = 0.0,
    required super.children,
  });

  /// The direction shells run in.
  final Axis axis;

  /// Whether places count from the box's left edge — its top edge in the
  /// strip — rather than its right.
  final bool anchoredAtStart;

  /// Gap between two shells.
  final double spacing;

  /// Interpolation from the outgoing run to the incoming one.
  final double positionT;

  /// Minimum thickness across the run at rest.
  final double minCross;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPinnedRun(
        axis: axis,
        anchoredAtStart: anchoredAtStart,
        spacing: spacing,
        positionT: positionT,
        minCross: minCross,
      );

  @override
  void updateRenderObject(BuildContext context, _RenderPinnedRun renderObject) {
    renderObject
      ..axis = axis
      ..anchoredAtStart = anchoredAtStart
      ..spacing = spacing
      ..positionT = positionT
      ..minCross = minCross;
  }
}

class _RenderPinnedRun extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RunParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RunParentData> {
  _RenderPinnedRun({
    required Axis axis,
    required bool anchoredAtStart,
    required double spacing,
    required double positionT,
    double minCross = 0.0,
  })  : _axis = axis,
        _anchoredAtStart = anchoredAtStart,
        _spacing = spacing,
        _positionT = positionT,
        _minCross = minCross;

  Axis _axis;
  set axis(Axis value) {
    if (_axis == value) return;
    _axis = value;
    markNeedsLayout();
  }

  bool _anchoredAtStart;
  set anchoredAtStart(bool value) {
    if (_anchoredAtStart == value) return;
    _anchoredAtStart = value;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  double _positionT;
  set positionT(double value) {
    if (_positionT == value) return;
    _positionT = value;
    markNeedsLayout();
  }

  double _minCross;
  set minCross(double value) {
    if (_minCross == value) return;
    _minCross = value;
    markNeedsLayout();
  }

  bool get _vertical => _axis == Axis.vertical;

  double _mainOf(Size size) => _vertical ? size.height : size.width;

  double _crossOf(Size size) => _vertical ? size.width : size.height;

  /// Only the cross axis is bounded, as a [Flex] bounds its children.
  BoxConstraints _childConstraints(BoxConstraints constraints) => _vertical
      ? BoxConstraints(maxWidth: constraints.maxWidth)
      : BoxConstraints(maxHeight: constraints.maxHeight);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RunParentData) {
      child.parentData = _RunParentData();
    }
  }

  /// The run's size, and each child's distance from the anchored edge and
  /// offset across the run, in child order, given each child's size.
  (Size, List<double>, List<double>) _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox child) sizeOf,
  ) {
    final datas = <_RunParentData>[];
    final sizes = <Size>[];
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _RunParentData;
      datas.add(data);
      sizes.add(sizeOf(child));
      child = data.nextSibling;
    }

    // How far a shell sits from the anchored edge on one route: the room
    // taken by every shell nearer the edge there, each scaled by how much of
    // it that shell takes. A shell that takes none there is budding from, or
    // merging into, the shell whose place it shares, and sits inside it.
    double? distanceOn(int index, {required bool from}) {
      int? placeOf(_RunParentData data) => from ? data.fromPlace : data.toPlace;
      double roomOf(_RunParentData data) => from ? data.fromRoom : data.toRoom;
      final place = placeOf(datas[index]);
      if (place == null) return null;
      var distance = 0.0;
      for (var j = 0; j < datas.length; j++) {
        final other = placeOf(datas[j]);
        if (other == null || other >= place) continue;
        distance += (_mainOf(sizes[j]) + _spacing) * roomOf(datas[j]);
      }
      if (roomOf(datas[index]) == 0.0 && datas[index].flushFar) {
        for (var j = 0; j < datas.length; j++) {
          if (j == index || placeOf(datas[j]) != place) continue;
          if (roomOf(datas[j]) == 0.0) continue;
          distance += _mainOf(sizes[j]) - _mainOf(sizes[index]);
          break;
        }
      }
      return distance;
    }

    // Across the run every shell centres on the thickest one at rest, so a
    // swelling shell and its neighbours share a centre line.
    var rest = _minCross;
    for (var i = 0; i < datas.length; i++) {
      rest = math.max(rest, datas[i].restCross ?? _crossOf(sizes[i]));
    }

    final distances = <double>[];
    final offsets = <double>[];
    var main = 0.0;
    var cross = _minCross;
    for (var i = 0; i < datas.length; i++) {
      final from = distanceOn(i, from: true);
      final to = distanceOn(i, from: false);
      final distance = lerpDouble(from ?? to, to ?? from, _positionT)!;
      distances.add(distance);
      main = math.max(main, distance + _mainOf(sizes[i]));
      final offset = (rest - (datas[i].restCross ?? _crossOf(sizes[i]))) / 2.0;
      offsets.add(offset);
      cross = math.max(cross, offset + _crossOf(sizes[i]));
    }
    return (
      constraints.constrain(_vertical ? Size(cross, main) : Size(main, cross)),
      distances,
      offsets,
    );
  }

  @override
  void performLayout() {
    final childConstraints = _childConstraints(constraints);
    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      child = childAfter(child);
    }

    final (runSize, distances, offsets) =
        _arrange(constraints, (child) => child.size);
    size = runSize;

    var i = 0;
    child = firstChild;
    while (child != null) {
      final data = child.parentData! as _RunParentData;
      final distance = distances[i];
      final main = _anchoredAtStart
          ? distance
          : _mainOf(size) - distance - _mainOf(child.size);
      final cross = data.restCross == null
          ? (_crossOf(size) - _crossOf(child.size)) / 2.0
          : offsets[i];
      i++;
      data.offset = _vertical ? Offset(cross, main) : Offset(main, cross);
      child = data.nextSibling;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final childConstraints = _childConstraints(constraints);
    return _arrange(
      constraints,
      (child) => child.getDryLayout(childConstraints),
    ).$1;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Gives one shell its places in a [_PinnedRun].
class _RunChild extends ParentDataWidget<_RunParentData> {
  const _RunChild({
    super.key,
    required this.fromPlace,
    required this.toPlace,
    required this.fromRoom,
    required this.toRoom,
    this.flushFar = false,
    this.restCross,
    required super.child,
  });

  final int? fromPlace;
  final int? toPlace;
  final double fromRoom;
  final double toRoom;
  final bool flushFar;
  final double? restCross;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _RunParentData;
    if (data.fromPlace == fromPlace &&
        data.toPlace == toPlace &&
        data.fromRoom == fromRoom &&
        data.toRoom == toRoom &&
        data.flushFar == flushFar &&
        data.restCross == restCross) {
      return;
    }
    data
      ..fromPlace = fromPlace
      ..toPlace = toPlace
      ..fromRoom = fromRoom
      ..toRoom = toRoom
      ..flushFar = flushFar
      ..restCross = restCross;
    final parent = renderObject.parent;
    if (parent is RenderObject) parent.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _PinnedRun;
}

// =============================================================================
// Item matching
// =============================================================================

/// Pairs two routes' groups so a shell that survives the transition morphs in
/// place.
///
/// [matchGlassNavActions] one level up. A group pairs first with the group
/// holding any of its items — by identity, or by `id` where the item has one —
/// so a shell follows its items when a spacer adds or removes a group beside
/// it. Groups left over pair by position, counted from the anchored edge as
/// [anchoredAtStart] describes, and anything still unpaired enters or exits
/// on its own.
///
/// Returned with the incoming groups first, in order, and the groups only the
/// outgoing route has after them.
///
/// Public for testing; held back from the barrel's `show` clause.
@visibleForTesting
List<({GlassNavBarGroup? from, GlassNavBarGroup? to})> matchGlassNavGroups(
  List<GlassNavBarGroup> from,
  List<GlassNavBarGroup> to, {
  bool anchoredAtStart = false,
}) {
  int slotOf(int index, int length) =>
      anchoredAtStart ? index : length - 1 - index;

  final matches = List<int?>.filled(to.length, null);
  final usedFrom = <int>{};

  // Shared items first, for every group, so no group's positional fallback
  // can take a partner another group's items have already claimed.
  for (var t = 0; t < to.length; t++) {
    for (var f = 0; f < from.length; f++) {
      if (usedFrom.contains(f) || !to[t].items.any(from[f].contains)) continue;
      matches[t] = f;
      usedFrom.add(f);
      break;
    }
  }
  for (var t = 0; t < to.length; t++) {
    if (matches[t] != null) continue;
    final wanted = slotOf(t, to.length);
    for (var f = 0; f < from.length; f++) {
      if (usedFrom.contains(f) || slotOf(f, from.length) != wanted) continue;
      matches[t] = f;
      usedFrom.add(f);
      break;
    }
  }

  return [
    for (var t = 0; t < to.length; t++)
      (from: matches[t] == null ? null : from[matches[t]!], to: to[t]),
    for (var f = 0; f < from.length; f++)
      if (!usedFrom.contains(f)) (from: from[f], to: null),
  ];
}

/// One item's place in the morph between two routes' action clusters.
///
/// Public for testing; held back from the barrel's `show` clause.
@immutable
@visibleForTesting
class GlassNavActionSlot {
  /// Creates a slot pairing an outgoing item with an incoming one.
  const GlassNavActionSlot({this.fromItem, this.toItem});

  /// The item on the outgoing route, if any.
  final GlassBarActionItem? fromItem;

  /// The item on the incoming route, if any.
  final GlassBarActionItem? toItem;

  /// Whether this item exists only on the incoming route.
  bool get isEnter => fromItem == null;

  /// Whether this item exists only on the outgoing route.
  bool get isExit => toItem == null;

  /// Whether both sides exist but render different content or visual style.
  bool get crossFades {
    final from = fromItem;
    final to = toItem;
    if (from == null || to == null) return false;
    if (from.style != to.style ||
        from.tintColor != to.tintColor ||
        from.enabled != to.enabled) {
      return true;
    }
    if (from is GlassBarTextItem && to is GlassBarTextItem) {
      return from.title != to.title || from.textStyle != to.textStyle;
    }
    return !_sameContent(from.content, to.content);
  }

  /// Whether two content widgets draw the same thing.
  ///
  /// Reference identity first — but identical `const Icon(...)` expressions
  /// are not reliably canonicalised into one instance, so the overwhelmingly
  /// common case of an icon is compared by value: two icons drawing the same
  /// glyph are the same content. Anything else stays conservative on
  /// identity; a spurious cross-fade of identical pixels is invisible, but
  /// the morph gel keying off it is not.
  static bool _sameContent(Widget a, Widget b) {
    if (identical(a, b)) return true;
    if (a is _HorizontalBarBackIcon && b is _HorizontalBarBackIcon) {
      return a.color == b.color && a.key == b.key;
    }
    return a is Icon &&
        b is Icon &&
        a.icon == b.icon &&
        a.size == b.size &&
        a.color == b.color &&
        a.key == b.key;
  }
}

/// Pairs two routes' action items so matched ones morph in place.
///
/// Mirrors UIKit, which matches bar button items by identifier when one is
/// set and otherwise falls back to position and content heuristics.
///
/// Returned slots are ordered leading-to-trailing in the incoming cluster,
/// with items that only exist on the outgoing route appended.
///
/// [anchoredAtStart] follows the cluster it is matching: a trailing cluster
/// counts positions from its trailing edge, a leading one from its leading
/// edge. Either way an item keeps its place when items are added on the far
/// side of the cluster from the bar edge it is pinned to.
///
/// Public for testing; held back from the barrel's `show` clause.
@visibleForTesting
List<GlassNavActionSlot> matchGlassNavActions(
  List<GlassBarActionItem> from,
  List<GlassBarActionItem> to, {
  bool anchoredAtStart = false,
}) {
  // Slot index counts from the anchored edge, because that is the edge the
  // cluster grows away from.
  int slotOf(int index, int length) =>
      anchoredAtStart ? index : length - 1 - index;

  final slots = <GlassNavActionSlot>[];
  final usedFrom = <int>{};

  int? takeMatch(GlassBarActionItem toItem, int toIndex) {
    // 1. Explicit identifier match, mirroring UIBarButtonItem.identifier.
    if (toItem.id != null) {
      for (var i = 0; i < from.length; i++) {
        if (usedFrom.contains(i)) continue;
        if (from[i].id == toItem.id) return i;
      }
    }
    // 2. Positional fallback, counting from the anchored edge. An item
    //    carrying a different explicit id is never matched positionally.
    final wanted = slotOf(toIndex, to.length);
    for (var i = 0; i < from.length; i++) {
      if (usedFrom.contains(i)) continue;
      if (from[i].id != null && from[i].id != toItem.id) continue;
      if (slotOf(i, from.length) == wanted) return i;
    }
    return null;
  }

  for (var i = 0; i < to.length; i++) {
    final match = takeMatch(to[i], i);
    if (match != null) usedFrom.add(match);
    slots.add(GlassNavActionSlot(
      fromItem: match != null ? from[match] : null,
      toItem: to[i],
    ));
  }

  // Anything left on the outgoing route exits in place.
  for (var i = 0; i < from.length; i++) {
    if (usedFrom.contains(i)) continue;
    slots.add(GlassNavActionSlot(fromItem: from[i]));
  }

  return slots;
}

// -----------------------------------------------------------------------------
// Measuring cluster layout
// -----------------------------------------------------------------------------

/// Where a slot sits within each of the two clusters being interpolated.
@immutable
class _SlotOrder {
  const _SlotOrder({
    this.fromOrder,
    this.toOrder,
    this.fromGap = 0.0,
    this.toGap = 0.0,
  });

  /// Index within the outgoing cluster, leading to trailing.
  final int? fromOrder;

  /// Index within the incoming cluster, leading to trailing.
  final int? toOrder;

  /// Space after the slot within the outgoing cluster.
  final double fromGap;

  /// Space after the slot within the incoming cluster.
  final double toGap;
}

/// Identifies which slot and which side a child belongs to.
class _ClusterParentData extends ContainerBoxParentData<RenderBox> {
  int slot = 0;
  bool isFrom = false;
  double opacity = 1.0;
  double blurSigma = 0.0;
  double scale = 1.0;

  /// Reused across frames so a blurring glyph does not allocate a fresh
  /// layer per paint. A [LayerHandle] keeps it alive between frames.
  final LayerHandle<ImageFilterLayer> blurLayer =
      LayerHandle<ImageFilterLayer>();

  /// Reused across frames when an entering/exiting glyph scales (`0.20 ↔ 1.00`)
  /// inside a morphing capsule; cleared to null once settled at `1.0`.
  final LayerHandle<TransformLayer> scaleLayer = LayerHandle<TransformLayer>();

  @override
  void detach() {
    blurLayer.layer = null;
    scaleLayer.layer = null;
    super.detach();
  }
}

/// Lays out both routes' clusters and interpolates between them.
///
/// Item widths are **measured**, not assumed, which is what lets custom
/// content sit in the bar: the cluster sizes itself around whatever the item
/// turns out to be, exactly as UIKit measures a `customView` during layout.
/// Icons simply measure to the standard slot width.
class _PinnedCluster extends MultiChildRenderObjectWidget {
  const _PinnedCluster({
    required this.orders,
    required this.widthT,
    required this.positionT,
    required this.morphScale,
    required this.crossExtent,
    required this.anchoredAtStart,
    this.axis = Axis.horizontal,
    required super.children,
  });

  /// Per-slot placement in each cluster, indexed by slot.
  final List<_SlotOrder> orders;

  /// Interpolation for the overall width.
  final double widthT;

  /// Interpolation for per-item positions and widths.
  final double positionT;

  /// Uniform gel scale applied to the cluster's real geometry.
  final double morphScale;

  /// Fixed thickness across the cluster, before the gel scale.
  final double crossExtent;

  /// Whether items are placed relative to the box's left edge — its top edge
  /// in the vertical strip.
  ///
  /// The cluster's length changes across a morph, so only the anchored edge
  /// holds still — items measured from the other one would drift as the shell
  /// resized around them.
  final bool anchoredAtStart;

  /// The direction items run in.
  final Axis axis;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPinnedCluster(
        orders: orders,
        widthT: widthT,
        positionT: positionT,
        morphScale: morphScale,
        crossExtent: crossExtent,
        anchoredAtStart: anchoredAtStart,
        axis: axis,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPinnedCluster renderObject,
  ) {
    renderObject
      ..orders = orders
      ..widthT = widthT
      ..positionT = positionT
      ..morphScale = morphScale
      ..crossExtent = crossExtent
      ..anchoredAtStart = anchoredAtStart
      ..axis = axis;
  }
}

class _RenderPinnedCluster extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ClusterParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ClusterParentData> {
  _RenderPinnedCluster({
    required List<_SlotOrder> orders,
    required double widthT,
    required double positionT,
    required double morphScale,
    required double crossExtent,
    required bool anchoredAtStart,
    required Axis axis,
  })  : _orders = orders,
        _widthT = widthT,
        _positionT = positionT,
        _morphScale = morphScale,
        _crossExtent = crossExtent,
        _anchoredAtStart = anchoredAtStart,
        _axis = axis;

  /// Releases every child's reused blur and scale layers.
  ///
  /// [_ClusterParentData.detach] only runs when a child is dropped from a
  /// live cluster. When the cluster is torn down together with its children
  /// (the bar of a route that is removed), the children are disposed without
  /// being dropped, so a layer still held mid-morph (a cross-blurring glyph,
  /// or one scaling in or out) would never be disposed.
  @override
  void dispose() {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      data.blurLayer.layer = null;
      data.scaleLayer.layer = null;
      child = data.nextSibling;
    }
    super.dispose();
  }

  List<_SlotOrder> _orders;
  set orders(List<_SlotOrder> value) {
    if (_orders == value) return;
    _orders = value;
    markNeedsLayout();
  }

  double _widthT;
  set widthT(double value) {
    if (_widthT == value) return;
    _widthT = value;
    markNeedsLayout();
  }

  double _positionT;
  set positionT(double value) {
    if (_positionT == value) return;
    _positionT = value;
    markNeedsLayout();
  }

  double _morphScale;
  set morphScale(double value) {
    if (_morphScale == value) return;
    final wasScaled = _morphScale != 1.0;
    _morphScale = value;
    if (wasScaled != (value != 1.0)) markNeedsCompositingBitsUpdate();
    markNeedsLayout();
  }

  double _mainScale = 1.0;

  double _mainScaleFor(double naturalMain) {
    if (_morphScale == 1.0 || naturalMain <= 0.0) return 1.0;
    final delta = (naturalMain * (_morphScale - 1.0)).clamp(
      -GlassNavPinnedMetrics.maxHorizontalSqueeze,
      GlassNavPinnedMetrics.maxHorizontalSwell,
    );
    return 1.0 + delta / naturalMain;
  }

  static bool _childNeedsCompositing(_ClusterParentData data) =>
      data.opacity > 0.0 &&
      (data.opacity < 1.0 ||
          data.blurSigma > 0.01 ||
          (data.scale - 1.0).abs() > 0.001);

  bool _hasCompositedChild() {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      if (_childNeedsCompositing(data)) return true;
      child = data.nextSibling;
    }
    return false;
  }

  /// Compositing is required while the gel scales or any visible child pushes
  /// its own opacity, blur, or scale layer. At rest this is false and the
  /// cluster paints directly.
  @override
  bool get alwaysNeedsCompositing =>
      _morphScale != 1.0 || _hasCompositedChild();

  double _crossExtent;
  set crossExtent(double value) {
    if (_crossExtent == value) return;
    _crossExtent = value;
    markNeedsLayout();
  }

  bool _anchoredAtStart;
  set anchoredAtStart(bool value) {
    if (_anchoredAtStart == value) return;
    _anchoredAtStart = value;
    markNeedsLayout();
  }

  Axis _axis;
  set axis(Axis value) {
    if (_axis == value) return;
    _axis = value;
    markNeedsLayout();
  }

  bool get _vertical => _axis == Axis.vertical;

  /// Only the cross axis is imposed; children size themselves along the main
  /// one.
  BoxConstraints get _childConstraints => _vertical
      ? BoxConstraints.tightFor(width: _crossExtent)
      : BoxConstraints.tightFor(height: _crossExtent);

  double _mainOf(Size size) => _vertical ? size.height : size.width;

  Size _sized(double main, double cross) =>
      _vertical ? Size(cross, main) : Size(main, cross);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ClusterParentData) {
      child.parentData = _ClusterParentData();
    }
  }

  @override
  void performLayout() {
    final slotCount = _orders.length;
    // Measured natural length of each slot on each side, along the main axis.
    final fromWidths = List<double?>.filled(slotCount, null);
    final toWidths = List<double?>.filled(slotCount, null);

    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      child.layout(_childConstraints, parentUsesSize: true);
      if (data.isFrom) {
        fromWidths[data.slot] = _mainOf(child.size);
      } else {
        toWidths[data.slot] = _mainOf(child.size);
      }
      child = data.nextSibling;
    }

    // A slot missing one side keeps the width it does have, so an entering or
    // exiting item scales in place rather than resizing.
    double widthOf(int slot, {required bool from}) =>
        (from ? fromWidths[slot] : toWidths[slot]) ??
        (from ? toWidths[slot] : fromWidths[slot]) ??
        0.0;

    // Distance from the cluster's anchored edge for each slot, per side.
    final fromEdge = List<double?>.filled(slotCount, null);
    final toEdge = List<double?>.filled(slotCount, null);

    double gapAfter(int slot, {required bool from}) =>
        from ? _orders[slot].fromGap : _orders[slot].toGap;

    double layoutSide({required bool from}) {
      final ordered = <int>[];
      for (var slot = 0; slot < slotCount; slot++) {
        final order = from ? _orders[slot].fromOrder : _orders[slot].toOrder;
        if (order != null) ordered.add(slot);
      }
      ordered.sort((a, b) {
        final oa = (from ? _orders[a].fromOrder : _orders[a].toOrder)!;
        final ob = (from ? _orders[b].fromOrder : _orders[b].toOrder)!;
        return oa.compareTo(ob);
      });

      var total = 0.0;
      for (final slot in ordered) {
        total += widthOf(slot, from: from) + gapAfter(slot, from: from);
      }
      // Walk leading to trailing, recording how far each slot sits from the
      // anchored edge — which is what it consumed on the way there, or what is
      // left beyond it when the far edge is the anchor.
      var consumed = 0.0;
      for (final slot in ordered) {
        final w = widthOf(slot, from: from);
        final edge = _anchoredAtStart ? consumed : total - consumed - w;
        if (from) {
          fromEdge[slot] = edge;
        } else {
          toEdge[slot] = edge;
        }
        consumed += w + gapAfter(slot, from: from);
      }
      return total;
    }

    final fromTotal = layoutSide(from: true);
    final toTotal = layoutSide(from: false);

    // The gel scales the box itself: the glass shell wrapping this cluster
    // re-renders at the true inflated size, and paint scales the children to
    // fill it, so shell and glyphs stretch as one body. Main-axis inflation is
    // capped to live iOS 27.0's absolute point budget (+17.8 / -2.8 pt) so wide
    // multi-item capsules do not balloon sideways.
    final width = lerpDouble(fromTotal, toTotal, _widthT)!;
    final mainScale = _mainScaleFor(width);
    _mainScale = mainScale;
    final scaled = _sized(width * mainScale, _crossExtent * _morphScale);
    size = constraints.constrain(scaled);
    // The bar hosts this cluster in an unbounded row or column, so the
    // constraint never bites there; anywhere it did, paint would scale past
    // the box (the shell's ClipRect contains it, but the layout would be
    // lying).
    assert(
      _mainOf(scaled) <=
          (_vertical ? constraints.maxHeight : constraints.maxWidth) + 0.001,
      'The gel scale needs an unbounded main axis: a clamped box would paint '
      'outside itself.',
    );

    // Position every child by its interpolated distance from the anchored
    // edge — in the pre-scale space, because paint scales the lot into the
    // inflated box.
    child = firstChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      final slot = data.slot;
      final edge = lerpDouble(
        fromEdge[slot] ?? toEdge[slot] ?? 0.0,
        toEdge[slot] ?? fromEdge[slot] ?? 0.0,
        _positionT,
      )!;
      final slotWidth = lerpDouble(
        widthOf(slot, from: true),
        widthOf(slot, from: false),
        _positionT,
      )!;
      final main = (_anchoredAtStart ? edge : width - edge - slotWidth) +
          (slotWidth - _mainOf(child.size)) / 2.0;
      if (_vertical) {
        data.offset = Offset((_crossExtent - child.size.width) / 2.0, main);
      } else {
        data.offset = Offset(main, (_crossExtent - child.size.height) / 2.0);
      }
      child = data.nextSibling;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    // Mirrors performLayout's sizing: measure both sides' totals from the
    // children's dry sizes and interpolate.
    final slotCount = _orders.length;
    final fromWidths = List<double?>.filled(slotCount, null);
    final toWidths = List<double?>.filled(slotCount, null);

    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      final width = _mainOf(child.getDryLayout(_childConstraints));
      if (data.isFrom) {
        fromWidths[data.slot] = width;
      } else {
        toWidths[data.slot] = width;
      }
      child = data.nextSibling;
    }

    double totalFor({required bool from}) {
      var total = 0.0;
      for (var slot = 0; slot < slotCount; slot++) {
        final order = from ? _orders[slot].fromOrder : _orders[slot].toOrder;
        if (order == null) continue;
        total += (from ? fromWidths[slot] : toWidths[slot]) ??
            (from ? toWidths[slot] : fromWidths[slot]) ??
            0.0;
        total += from ? _orders[slot].fromGap : _orders[slot].toGap;
      }
      return total;
    }

    final width = lerpDouble(
      totalFor(from: true),
      totalFor(from: false),
      _widthT,
    )!;
    final mainScale = _mainScaleFor(width);
    return constraints
        .constrain(_sized(width * mainScale, _crossExtent * _morphScale));
  }

  /// The paint transform of the gel: cross-axis uses [_morphScale] while the
  /// main axis uses the point-capped [_mainScale].
  Matrix4 get _gelTransform => _vertical
      ? Matrix4.diagonal3Values(_morphScale, _mainScale, 1.0)
      : Matrix4.diagonal3Values(_mainScale, _morphScale, 1.0);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_morphScale != 1.0) {
      // Children are laid out at their natural size and scaled into the
      // inflated box, glyphs and all — the stretch carries the contents.
      // See [alwaysNeedsCompositing] for why this is a layer, and
      // [applyPaintTransform] for the matching hit-test/semantics mirror.
      layer = context.pushTransform(
        true,
        offset,
        _gelTransform,
        _paintChildren,
        oldLayer: layer as TransformLayer?,
      );
      return;
    }
    layer = null;
    _paintChildren(context, offset);
  }

  void _paintChildren(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      final childOffset = offset + data.offset;
      final current = child;

      // Item contents are not glass, so fading, scaling, and filtering them
      // here is safe — the shell's own glass dissolves through the shader
      // instead. The blur sits inside the opacity so a glyph fades as one soft
      // image; both layers are kept on parent data and reused across frames.
      void paintContent(PaintingContext ctx, Offset off) {
        if (data.blurSigma > 0.01) {
          final blurLayer = data.blurLayer.layer ??= ImageFilterLayer();
          blurLayer.imageFilter = ImageFilter.blur(
            sigmaX: data.blurSigma,
            sigmaY: data.blurSigma,
            tileMode: TileMode.decal,
          );
          ctx.pushLayer(blurLayer, (c, o) => c.paintChild(current, o), off);
        } else {
          data.blurLayer.layer = null;
          ctx.paintChild(current, off);
        }
      }

      void paintFaded(PaintingContext ctx, Offset off) {
        if (data.opacity >= 1.0) {
          paintContent(ctx, off);
        } else {
          ctx.pushOpacity(
            off,
            (data.opacity * 255).round(),
            paintContent,
          );
        }
      }

      if (data.opacity <= 0.0) {
        data.blurLayer.layer = null;
        data.scaleLayer.layer = null;
      } else if ((data.scale - 1.0).abs() > 0.001) {
        final s = data.scale;
        final cx = current.size.width * 0.5;
        final cy = current.size.height * 0.5;
        final transform = Matrix4.identity()
          ..translateByDouble(cx * (1.0 - s), cy * (1.0 - s), 0.0, 1.0)
          ..scaleByDouble(s, s, 1.0, 1.0);
        data.scaleLayer.layer = context.pushTransform(
          true,
          childOffset,
          transform,
          paintFaded,
          oldLayer: data.scaleLayer.layer,
        );
      } else {
        data.scaleLayer.layer = null;
        paintFaded(context, childOffset);
      }
      child = data.nextSibling;
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    // Mirror paint exactly: the gel scale about the box origin, then the
    // child's offset inside the scaled space — so semantics rects,
    // localToGlobal and hit-testing agree with what is painted mid-gel.
    if (_morphScale != 1.0) transform.multiply(_gelTransform);
    super.applyPaintTransform(child, transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_morphScale == 1.0) return _hitTestSlots(result, position);
    return result.addWithPaintTransform(
      transform: _gelTransform,
      position: position,
      hitTest: _hitTestSlots,
    );
  }

  /// Hit tests the slots, then gives each half of the gap between two icons to
  /// the icon next to it, so the capsule has no dead zone.
  bool _hitTestSlots(BoxHitTestResult result, Offset position) {
    if (defaultHitTestChildren(result, position: position)) return true;
    if (_vertical) return false;
    var child = lastChild;
    while (child != null) {
      final data = child.parentData! as _ClusterParentData;
      final local = position - data.offset;
      final beyond = math.max(-local.dx, local.dx - child.size.width);
      if (beyond >= 0.0 &&
          beyond <= GlassNavPinnedMetrics.slotGap / 2.0 &&
          local.dy >= 0.0 &&
          local.dy < child.size.height) {
        // Just inside the slot's near edge.
        final inside = Offset(
          local.dx < 0.0 ? 0.0 : child.size.width - 0.01,
          local.dy,
        );
        final target = child;
        if (result.addWithRawTransform(
          transform: Matrix4.translationValues(
            inside.dx - position.dx,
            inside.dy - position.dy,
            0.0,
          ),
          position: position,
          hitTest: (result, position) =>
              target.hitTest(result, position: position),
        )) {
          return true;
        }
      }
      child = data.previousSibling;
    }
    return false;
  }
}

/// Applies a per-child opacity, scale, and blur through the cluster's parent data.
class _ClusterChild extends ParentDataWidget<_ClusterParentData> {
  const _ClusterChild({
    required this.slot,
    required this.isFrom,
    required this.opacity,
    required this.blurSigma,
    this.scale = 1.0,
    required super.child,
  });

  final int slot;
  final bool isFrom;
  final double opacity;
  final double blurSigma;
  final double scale;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _ClusterParentData;
    final wasComposited = _RenderPinnedCluster._childNeedsCompositing(data);
    var needsPaint = false;
    var needsLayout = false;
    if (data.slot != slot) {
      data.slot = slot;
      needsLayout = true;
    }
    if (data.isFrom != isFrom) {
      data.isFrom = isFrom;
      needsLayout = true;
    }
    if (data.opacity != opacity) {
      data.opacity = opacity;
      needsPaint = true;
    }
    if (data.blurSigma != blurSigma) {
      data.blurSigma = blurSigma;
      needsPaint = true;
    }
    if (data.scale != scale) {
      data.scale = scale;
      needsPaint = true;
    }
    final isComposited = _RenderPinnedCluster._childNeedsCompositing(data);
    final parent = renderObject.parent;
    if (parent is RenderObject) {
      if (wasComposited != isComposited) {
        parent.markNeedsCompositingBitsUpdate();
      }
      if (needsLayout) {
        parent.markNeedsLayout();
      } else if (needsPaint) {
        parent.markNeedsPaint();
      }
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _PinnedCluster;
}

// -----------------------------------------------------------------------------
// One group's shell
// -----------------------------------------------------------------------------

/// One group of a cluster, on both routes, interpolated.
///
/// A group that survives a transition keeps one persistent glass shell whose
/// geometry animates; its element is never remounted mid-morph. While both
/// routes have the group the shell only animates geometry; when just one does
/// it materializes in or out around that geometry. The items inside it —
/// which are not glass — cross-fade freely either way.
class _PinnedGroup extends StatefulWidget {
  const _PinnedGroup({
    required this.state,
    required this.from,
    required this.to,
    required this.anchoredAtStart,
    this.buds = false,
    this.reshapes = false,
    this.grouped = false,
  });

  final GlassNavPinnedState state;

  /// This group on the outgoing route, or null if it only enters.
  final GlassNavBarGroup? from;

  /// This group on the incoming route, or null if it only exits.
  final GlassNavBarGroup? to;

  /// Whether items are placed relative to the box's left edge.
  final bool anchoredAtStart;

  /// Whether this group, which only one route has, buds out of a neighbour or
  /// merges back into it rather than materializing on its own.
  ///
  /// Its glass stays solid throughout, hidden inside the neighbour's until
  /// they part, and only its items fade.
  final bool buds;

  /// Whether a group is budding out of this one or merging into it.
  ///
  /// The shell reshapes around the bud, so its items blur through the morph
  /// as they would if they had changed.
  final bool reshapes;

  /// Whether the shell draws into the run's shared layer rather than one of
  /// its own, so its glass can join a neighbour's.
  final bool grouped;

  @override
  State<_PinnedGroup> createState() => _PinnedGroupState();
}

class _PinnedGroupState extends State<_PinnedGroup> {
  /// Drives the pull-down of whichever item is currently the menu trigger.
  final GlassMenuController _menu = GlassMenuController();

  /// Frozen menu items captured when the back-button history menu opens so
  /// the closing morph never collapses its rows as `popUntil` updates the
  /// route stack.
  List<Widget>? _openBackHistoryItems;

  /// Global pointer position when the 600 ms hold on the back button fired.
  Offset? _backHistoryGlideOrigin;

  /// Whether the finger has moved past [_kBackHistoryGlideSlop] since the
  /// history menu opened and is actively gliding across rows.
  bool _backHistoryGlideArmed = false;

  /// The morph anchor of this group's shell.
  ///
  /// Written as the trigger builds and read at tap time, never captured: the
  /// anchor belongs to the trigger's element, and the cluster's items are
  /// built before it is.
  GlassMorphAnchor? _anchor;

  /// Presents [item]'s sheet out of this group's shell.
  ///
  /// The shell is asked to keep the group first: a presentation hands the
  /// chrome back to the route, and this capsule has to stay where the droplet
  /// left it. The anchor is null only before the trigger has built, which a
  /// tap cannot precede.
  void _presentSheet(GlassBarSheetItem item) {
    final anchor = _anchor;
    if (anchor != null) widget.state.holdForSheet?.call(item, anchor);
    item.onPresent(anchor);
  }

  List<Widget> _buildBackHistoryItems(GlassNavPinnedState state) {
    return <Widget>[
      for (final entry in state.backHistory)
        GlassMenuItem(
          title: entry.title,
          onTap: () {
            final nav = state.topRoute.navigator;
            if (nav != null && entry.route.isActive) {
              nav.popUntil((route) => identical(route, entry.route));
            }
          },
        ),
    ];
  }

  void _openBackHistoryMenu(List<Widget> items) {
    if (items.isEmpty) return;
    _openBackHistoryItems = items;
    HapticFeedback.selectionClick();
    _menu.open();
  }

  void _handleBackHistoryLongPressStart(
    GlassNavPinnedState state,
    List<Widget> items,
    LongPressStartDetails details,
  ) {
    if (!state.interactive || items.isEmpty) return;
    _backHistoryGlideOrigin = details.globalPosition;
    _backHistoryGlideArmed = false;
    _openBackHistoryMenu(items);
  }

  void _handleBackHistoryLongPressMove(LongPressMoveUpdateDetails details) {
    if (!_menu.isOpen) return;
    final origin = _backHistoryGlideOrigin;
    if (!_backHistoryGlideArmed) {
      if (origin == null ||
          (details.globalPosition - origin).distance < _kBackHistoryGlideSlop) {
        return;
      }
      _backHistoryGlideArmed = true;
    }
    _menu.glideTo(details.globalPosition);
  }

  void _handleBackHistoryLongPressEnd(LongPressEndDetails details) {
    final armed = _backHistoryGlideArmed;
    _backHistoryGlideOrigin = null;
    _backHistoryGlideArmed = false;
    if (armed) {
      _menu.endGlide();
    }
  }

  void _handleBackHistoryLongPressCancel() {
    final armed = _backHistoryGlideArmed;
    _backHistoryGlideOrigin = null;
    _backHistoryGlideArmed = false;
    if (armed) {
      _menu.cancelGlide();
    }
  }

  @override
  void dispose() {
    _openBackHistoryItems = null;
    _backHistoryGlideOrigin = null;
    _backHistoryGlideArmed = false;
    _anchor = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _PinnedGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dismiss when a route transition starts. A route-owned menu goes away
    // with its route, but this shell outlives every route it serves, so an
    // open menu would otherwise hang over the bar while the page slid out
    // from under it. In-place bar updates (e.g. selecting a palette swatch
    // inside an open menu) leave the menu open.
    if (oldWidget.state.interactive &&
        !widget.state.interactive &&
        _menu.isOpen) {
      _menu.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    // The route being entered, in flow terms rather than stack terms. A
    // change of render path remounts the shell's surface, so it should flip
    // on the first frame of a transition and never at its end: on a pop back
    // over a platform view [GlassNavPinnedState.to] is still the route
    // leaving, and reading it would have the returning capsule materialize
    // through the shader and pop to the backdrop once settled.
    final platformViewBackdrop = state.flowTo.platformViewBackdrop;
    // The forward-choreography clock: mirrored on a pop, with the group's
    // sides already swapped to match by the side above.
    final p = state.flowProgress;
    final showsIncoming = GlassNavPinnedMetrics.showsIncomingAt(p);

    final sides = _resolveGroupSides(widget.from, widget.to, p);
    final from = sides.from;
    final to = sides.to;
    if (from == null && to == null) return const SizedBox.shrink();

    final fromItems = from?.items ?? const <GlassBarActionItem>[];
    final toItems = to?.items ?? const <GlassBarActionItem>[];

    // The cluster and the page share one clock: width and item positions ride
    // the morph spring for the full length of the route transition and settle
    // with it. The spring's excursions are not walked in width — the
    // overshoot becomes the gel squeeze below, so layout takes the clamp.
    final morphT = GlassNavPinnedMetrics.morphProgressAt(p);
    final springT = GlassNavMorphCurve.instance.transform(morphT);
    final clampedT = springT.clamp(0.0, 1.0);

    final slots = matchGlassNavActions(
      fromItems,
      toItems,
      anchoredAtStart: widget.anchoredAtStart,
    );

    // The gel: a swell pulse inflates the whole shell early — height, radius
    // and glyphs together, as real geometry, the way stretching any glass in
    // this package carries its contents with it — and the spring's landing
    // overshoot squeezes it back. Never a paint transform: the glass texture
    // has no headroom for one. Groups only one route has materialize instead,
    // and a group the two routes agree on — the usual lone back button — sits
    // perfectly still, exactly as the native bar keeps an unchanged cluster
    // frozen while its neighbours morph.
    final overshoot = (springT - 1.0).clamp(0.0, 1.0);
    final morphing = fromItems.isNotEmpty && toItems.isNotEmpty;
    final changes = widget.reshapes ||
        fromItems.length != toItems.length ||
        slots.any((s) => s.isEnter || s.isExit || s.crossFades);
    final morphScale = !morphing || !changes || state.settled || state.crossFade
        ? 1.0
        : 1.0 +
            GlassNavPinnedMetrics.swellPulseAt(morphT) -
            GlassNavPinnedMetrics.squeezeScale * overshoot;

    // With one side empty the shell holds the width it has: collapsing the
    // width would leave a degenerate glass shape on the way out.
    final widthT = fromItems.isEmpty
        ? 1.0
        : toItems.isEmpty
            ? 0.0
            : clampedT;

    // Drives the materialize window for a group that only one route has. The
    // side has already dropped groups whose phase is zero, so this is only
    // ever a partial phase or a full one.
    final phase = widget.buds
        ? 1.0
        : GlassNavPinnedHost.phaseFor(
            context,
            state,
            inFrom: fromItems.isNotEmpty,
            inTo: toItems.isNotEmpty,
          );
    final double effectPhase;
    if (widget.buds) {
      const budSpan = GlassNavPinnedMetrics.budRevealEnd -
          GlassNavPinnedMetrics.budRevealStart;
      // Entering buds stay tucked at 0.20× during the partner's initial swell
      // before blooming out over budRevealStart..budRevealEnd; merging buds
      // reverse symmetrically, dissolving immediately over 0..budSpan as they
      // tuck back inside the partner so they never collide at full size.
      final budWindow = toItems.isNotEmpty
          ? ((morphT - GlassNavPinnedMetrics.budRevealStart) / budSpan)
              .clamp(0.0, 1.0)
          : (morphT / budSpan).clamp(0.0, 1.0);
      final budCurve = GlassNavPinnedMetrics.revealCurveAt(budWindow);
      effectPhase = toItems.isNotEmpty ? budCurve : 1.0 - budCurve;
    } else if (phase <= 0.0 || phase >= 1.0 || state.crossFade) {
      effectPhase = phase;
    } else {
      effectPhase = toItems.isNotEmpty
          ? GlassNavPinnedMetrics.revealCurveAt(phase)
          : 1.0 - GlassNavPinnedMetrics.revealCurveAt(1.0 - phase);
    }

    // Geometry for a side that does not exist comes from the side that does,
    // so an entering or exiting group holds its shape rather than resizing.
    final fromGroup = from ?? to!;
    final toGroup = to ?? from!;

    // Whichever side is showing owns the menu. A menu can only be opened at
    // rest, where that is always the incoming side, but the trigger is rebuilt
    // every frame and must agree with the icons actually on screen. Only the
    // first menu item counts, matching GlassButtonGroup.
    final activeItems = showsIncoming ? toItems : fromItems;
    GlassBarMenuItem? menuItem;
    for (final item in activeItems) {
      if (item is GlassBarMenuItem) {
        menuItem = item;
        break;
      }
    }

    if (!_menu.isOpen && _openBackHistoryItems != null) {
      _openBackHistoryItems = null;
    }
    final isBackGroup = menuItem == null &&
        activeItems.length == 1 &&
        activeItems.first.id == _backItemId;
    final backHistoryItems = isBackGroup && state.backHistory.isNotEmpty
        ? _buildBackHistoryItems(state)
        : const <Widget>[];
    final canOpenBackHistory =
        isBackGroup && state.interactive && backHistoryItems.isNotEmpty;
    final effectiveMenuItems = menuItem?.menuItems ??
        (_menu.isOpen && _openBackHistoryItems != null
            ? _openBackHistoryItems!
            : backHistoryItems);

    // Where each slot sits within each group, leading to trailing.
    final orders = <_SlotOrder>[];
    var fromOrder = 0;
    var toOrder = 0;
    final fromOrders = <int, int>{};
    final toOrders = <int, int>{};
    for (var i = 0; i < slots.length; i++) {
      if (slots[i].toItem != null) toOrders[i] = toOrder++;
    }
    // Outgoing order follows the outgoing group, not the slot list.
    for (final item in fromItems) {
      final i = slots.indexWhere((s) => identical(s.fromItem, item));
      if (i >= 0) fromOrders[i] = fromOrder++;
    }
    for (var i = 0; i < slots.length; i++) {
      final fromIndex = fromOrders[i];
      final toIndex = toOrders[i];
      orders.add(_SlotOrder(
        fromOrder: fromIndex,
        toOrder: toIndex,
        fromGap: fromIndex == null ? 0.0 : fromGroup.gapAfter(fromIndex),
        toGap: toIndex == null ? 0.0 : toGroup.gapAfter(toIndex),
      ));
    }

    // Cross-fade / reveal progress for entering, exiting, and changed items
    // inside a morphing capsule: rides the damped morph spring clamped to
    // [0, 1] so items bloom smoothly in lockstep with the capsule without
    // bouncing (live iOS 27.0 op = p, scale = 0.20 + 0.80 * p, blur = 8 * (1 - p)).
    final q = state.crossFade ? p.clamp(0.0, 1.0) : clampedT;

    // A bud's glass and items reveal together through the outer
    // GlassMaterializeEffect (scale 0.20 → 1.00, opacity 0 → 1, blur 8 → 0),
    // matching live iOS 27.0 budding captures without double-fading.
    final noDestination = toItems.isEmpty && !morphing && !widget.buds;
    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    final plainItems = state.settled ||
        state.crossFade ||
        noDestination ||
        widget.buds ||
        reduceMotion;

    // Glyph blur & bloom scale inside a surviving morphing capsule.
    final outSigma =
        plainItems ? 0.0 : GlassNavPinnedMetrics.outgoingSigmaAt(morphT);
    final inSigma =
        plainItems ? 0.0 : GlassNavPinnedMetrics.incomingSigmaAt(morphT);
    final outItemScale = plainItems
        ? 1.0
        : lerpDouble(1.0, GlassNavPinnedMetrics.itemRevealMinScale, q)!;
    final inItemScale = plainItems
        ? 1.0
        : lerpDouble(GlassNavPinnedMetrics.itemRevealMinScale, 1.0, q)!;

    // In the plain cross-fade, when dissolving without a destination, or while
    // budding (where the outer GlassMaterializeEffect drives opacity + blur),
    // glyphs ride the group's phase instead of per-item fade windows.
    final fadesWithGroup =
        (state.crossFade || noDestination || widget.buds) && !morphing;

    // An item whose content is itself glass cannot be faded or blurred from
    // outside: painted under an opacity or image-filter layer it has no
    // backdrop to sample, and renders as its backer until the layer is gone.
    // Those items dissolve through GlassMaterializeScope instead, which every
    // package surface honours, and the cluster paints them plain. The scope
    // sits here, below the GlassMenu wrapper, so it is the nearest one; it
    // still composes with any enclosing scope, so a menu morph can fade the
    // trigger.
    Widget clusterChild({
      required int slot,
      required bool isFrom,
      required double opacity,
      required double blurSigma,
      double scale = 1.0,
      required GlassBarActionItem item,
      required Widget child,
    }) {
      final effectiveChild = isFrom ? IgnorePointer(child: child) : child;
      if (item.background != GlassBarItemBackground.own) {
        return _ClusterChild(
          slot: slot,
          isFrom: isFrom,
          opacity: opacity,
          blurSigma: blurSigma,
          scale: scale,
          child: effectiveChild,
        );
      }
      return _ClusterChild(
        slot: slot,
        isFrom: isFrom,
        opacity: 1.0,
        blurSigma: 0.0,
        child: _OwnGlassDissolve(
          opacity: opacity,
          sigma: blurSigma,
          child: effectiveChild,
        ),
      );
    }

    final children = <Widget>[];
    for (var i = 0; i < slots.length; i++) {
      final slot = slots[i];
      final crossFades = slot.crossFades;
      final fromItem = slot.fromItem;
      final toItem = slot.toItem;

      // Two surfaces of an item's own cannot cross-fade any more than a
      // shell and a bare item can: stacked, each samples the other, and the
      // overlap reads as a brighter pad inside the incoming capsule. They
      // take turns instead, on the same windows a group only one route has.
      final sequenced = crossFades &&
          fromItem?.background == GlassBarItemBackground.own &&
          toItem?.background == GlassBarItemBackground.own;
      double sequencedPhase({required bool inFrom}) => state.settled
          ? 1.0
          : showsIncoming == inFrom
              ? 0.0
              : GlassNavPinnedHost.phaseFor(
                  context,
                  state,
                  inFrom: inFrom,
                  inTo: !inFrom,
                );

      if (fromItem != null) {
        if (toItem == null) {
          // Exiting item: smoothly fade out with (1 - q) across the transition window.
          // While transition is in-flight, keep mounted in morphing groups so natural width is preserved.
          // A bud is the same: its partner makes room for it from the start.
          final visible = state.settled
              ? !showsIncoming
              : (morphing ||
                  widget.buds ||
                  (fadesWithGroup ? phase > 0.0 : q < 1.0));
          if (visible) {
            children.add(clusterChild(
              slot: i,
              isFrom: true,
              opacity: state.settled
                  ? 1.0
                  : fadesWithGroup
                      ? (widget.buds ? 1.0 : effectPhase)
                      : (1.0 - q),
              blurSigma: outSigma,
              scale: outItemScale,
              item: fromItem,
              child: _ClusterItem(
                item: fromItem,
                enabled: false,
                crossExtent: fromGroup.crossExtent,
                slotExtent: fromGroup.slotExtent,
                axis: fromGroup.axis,
              ),
            ));
          }
        } else if (crossFades &&
            (!state.settled ? (sequenced || q < 1.0) : !showsIncoming)) {
          // Cross-fading outgoing side.
          children.add(clusterChild(
            slot: i,
            isFrom: true,
            opacity: sequenced
                ? sequencedPhase(inFrom: true)
                : state.settled
                    ? 1.0
                    : (1.0 - q),
            blurSigma: outSigma,
            scale: outItemScale,
            item: fromItem,
            child: _ClusterItem(
              item: fromItem,
              enabled: false,
              crossExtent: fromGroup.crossExtent,
              slotExtent: fromGroup.slotExtent,
              axis: fromGroup.axis,
            ),
          ));
        }
      }

      if (toItem != null) {
        if (fromItem == null) {
          // Entering item: smoothly fade, sharpen, and scale 0.20 → 1.00 across
          // the transition window. While transition is in-flight, keep mounted
          // in morphing groups so natural width is preserved. A bud is the
          // same: its partner makes room for it from the start.
          final visible = state.settled
              ? showsIncoming
              : (morphing ||
                  widget.buds ||
                  (fadesWithGroup ? phase > 0.0 : q > 0.0));
          if (visible) {
            children.add(clusterChild(
              slot: i,
              isFrom: false,
              opacity: state.settled
                  ? 1.0
                  : fadesWithGroup
                      ? (widget.buds ? 1.0 : effectPhase)
                      : q,
              blurSigma: inSigma,
              scale: inItemScale,
              item: toItem,
              child: _ClusterItem(
                item: toItem,
                enabled: state.interactive,
                crossExtent: toGroup.crossExtent,
                slotExtent: toGroup.slotExtent,
                axis: toGroup.axis,
                onMenuTap: identical(toItem, menuItem) ? _menu.open : null,
                onSheetTap: _presentSheet,
                onLongPressStart: canOpenBackHistory && toItem.id == _backItemId
                    ? (details) => _handleBackHistoryLongPressStart(
                          state,
                          backHistoryItems,
                          details,
                        )
                    : null,
                onLongPressMoveUpdate:
                    canOpenBackHistory && toItem.id == _backItemId
                        ? _handleBackHistoryLongPressMove
                        : null,
                onLongPressEnd: canOpenBackHistory && toItem.id == _backItemId
                    ? _handleBackHistoryLongPressEnd
                    : null,
                onLongPressCancel:
                    canOpenBackHistory && toItem.id == _backItemId
                        ? _handleBackHistoryLongPressCancel
                        : null,
                onAccessibilityLongPress:
                    canOpenBackHistory && toItem.id == _backItemId
                        ? () => _openBackHistoryMenu(backHistoryItems)
                        : null,
              ),
            ));
          }
        } else if (!crossFades ||
            (!state.settled ? (sequenced || q > 0.0) : showsIncoming)) {
          // Matched persistent item or cross-fading incoming side.
          children.add(clusterChild(
            slot: i,
            isFrom: false,
            opacity: sequenced
                ? sequencedPhase(inFrom: false)
                : crossFades
                    ? (state.settled ? 1.0 : q)
                    : 1.0,
            // Reshaping, the item blurs on the way into the morph and
            // sharpens on the way out, as the shell's do natively.
            blurSigma: crossFades
                ? inSigma
                : widget.reshapes
                    ? math.min(outSigma, inSigma)
                    : 0.0,
            scale: crossFades ? inItemScale : 1.0,
            item: toItem,
            child: _ClusterItem(
              item: toItem,
              enabled: state.interactive,
              crossExtent: toGroup.crossExtent,
              slotExtent: toGroup.slotExtent,
              axis: toGroup.axis,
              onMenuTap: identical(toItem, menuItem) ? _menu.open : null,
              onSheetTap: _presentSheet,
              onLongPressStart: canOpenBackHistory && toItem.id == _backItemId
                  ? (details) => _handleBackHistoryLongPressStart(
                        state,
                        backHistoryItems,
                        details,
                      )
                  : null,
              onLongPressMoveUpdate:
                  canOpenBackHistory && toItem.id == _backItemId
                      ? _handleBackHistoryLongPressMove
                      : null,
              onLongPressEnd: canOpenBackHistory && toItem.id == _backItemId
                  ? _handleBackHistoryLongPressEnd
                  : null,
              onLongPressCancel: canOpenBackHistory && toItem.id == _backItemId
                  ? _handleBackHistoryLongPressCancel
                  : null,
              onAccessibilityLongPress:
                  canOpenBackHistory && toItem.id == _backItemId
                      ? () => _openBackHistoryMenu(backHistoryItems)
                      : null,
            ),
          ));
        }
      }
    }

    if (children.isEmpty) return const SizedBox.shrink();

    final cluster = _PinnedCluster(
      orders: orders,
      widthT: widthT,
      positionT: clampedT,
      morphScale: morphScale,
      crossExtent:
          lerpDouble(fromGroup.crossExtent, toGroup.crossExtent, clampedT)!,
      anchoredAtStart: widget.anchoredAtStart,
      axis: toGroup.axis,
      children: children,
    );

    // All three wrappers are unconditional, even at rest and even with no
    // menu or sheet item: inserting or removing any of them would remount the
    // group's element, and a glass shell that remounts mid-morph pops its
    // backdrop. At a phase of 1.0 the effect is paint-neutral, a closed
    // GlassMenu adds only inert wrappers and mounts no overlay, and a morph
    // trigger at rest paints through a zero translation and a full opacity,
    // so the resting case costs nothing.
    // The gel is real geometry — the cluster lays out at scale and the glass
    // re-renders its true shape — so all that remains is recentring: the
    // shell is anchored top-edge at its bar corner, and natively the swell
    // moves both edges outward, so half of each axis's actual growth (respecting
    // the horizontal point cap on wide pills) is walked back.
    final vertical = toGroup.axis == Axis.vertical;
    return GlassMaterializeEffect(
      progress: effectPhase,
      plain: state.crossFade,
      // The window this group traverses is the incoming one exactly when it is
      // the incoming route that has it; the profile follows from the same
      // fact, so a pop reverses both together.
      profile: toItems.isNotEmpty
          ? GlassMaterializeProfile.entrance
          : GlassMaterializeProfile.exit,
      // A bud blooms symmetrically from its centre inside its partner; an
      // independent cluster settles inward toward the bar edge it is pinned to.
      alignment: widget.buds
          ? Alignment.center
          : vertical
              ? Alignment.topCenter
              : widget.anchoredAtStart
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
      scaleFrom: widget.buds
          ? GlassNavPinnedMetrics.budScaleFrom
          : GlassNavPinnedMetrics.materializeScaleFrom,
      child: _SwellRecenter(
        morphScale: morphScale,
        vertical: vertical,
        anchoredAtStart: widget.anchoredAtStart,
        // The sheet morphs the whole shell, as the menu does — see
        // [GlassBarItem.sheet] — so the trigger wraps the shell and not the
        // tapped item's slot.
        child: GlassMorphTrigger(
          builder: (context, anchor) {
            _anchor = anchor;
            return GlassMenu(
              controller: _menu,
              items: effectiveMenuItems,
              menuAlignment: menuItem?.menuAlignment,
              // The fallback is never read: with no menu item there is no
              // trigger to open one. It matches GlassMenu's own default.
              menuWidth: menuItem?.menuWidth ??
                  (isBackGroup ? _kBackHistoryMenuWidth : 200),
              menuHeight: menuItem?.menuHeight,
              settings: menuItem?.menuSettings,
              autoAdjustToScreen: true,
              platformViewBackdrop: platformViewBackdrop,
              useRootOverlay: menuItem?.useRootOverlay ?? false,
              menuSemanticLabel: isBackGroup ? 'Navigation history' : null,
              onClose: () {
                _openBackHistoryItems = null;
                _backHistoryGlideOrigin = null;
                _backHistoryGlideArmed = false;
              },
              triggerBuilder: (context, _) => toGroup.glass
                  ? _buildShell(
                      cluster: cluster,
                      stretch: lerpDouble(
                        fromGroup.stretch,
                        toGroup.stretch,
                        clampedT,
                      )!,
                      borderRadius: lerpDouble(
                        fromGroup.borderRadius,
                        toGroup.borderRadius,
                        clampedT,
                      )!,
                      morphScale: morphScale,
                      platformViewBackdrop: platformViewBackdrop,
                      interactive: toGroup.items.any((item) => item.enabled),
                      settings: resolveMorphingBarGroupSettings(
                        context,
                        fromGlass: fromGroup.glass,
                        fromItems: fromGroup.items,
                        toGlass: toGroup.glass,
                        toItems: toGroup.items,
                        t: clampedT,
                        settled: state.settled,
                      ),
                    )
                  : cluster,
            );
          },
        ),
      ),
    );
  }

  /// The glass shell itself, sized by the measured cluster.
  ///
  /// Split out so it can be handed to [GlassMenu.triggerBuilder] — the menu
  /// morphs the whole shell, not the tapped item's slot, matching iOS 26's
  /// `GlassEffectContainer`.
  ///
  /// The radius is the capsule's in every case: clamped to half the box, it is
  /// a capsule at the shared-cluster height and exactly a circle at the height
  /// a group that shares with nothing uses.
  Widget _buildShell({
    required Widget cluster,
    required double stretch,
    required double borderRadius,
    required double morphScale,
    required bool platformViewBackdrop,
    required bool interactive,
    LiquidGlassSettings? settings,
  }) {
    return GlassButton.custom(
      onTap: () {},
      platformViewBackdrop: platformViewBackdrop,
      // The radius scales with the gel so the shape stays a true scaled
      // capsule rather than squaring off as it inflates.
      shape: LiquidRoundedRectangle(
        borderRadius: borderRadius * morphScale,
      ),
      // Sized by the measured cluster, exactly as GlassButtonGroup.icons
      // sizes to its content.
      width: null,
      height: null,
      // When every item in the capsule is disabled, suppress press lift,
      // stretch, and glow while keeping the neutral glass shell at full
      // clarity (never wrapping the glass in an ancestor Opacity).
      interactionScale: interactive ? null : 1.0,
      stretch: interactive ? stretch : 0.0,
      glowRadius: interactive ? null : 0.0,
      glowOpacity: interactive ? null : 0.0,
      ambientBaseLight: interactive ? null : 0.0,
      pressLightColor: interactive ? null : const Color(0x00000000),
      useOwnLayer: !widget.grouped,
      canRequestFocus: false,
      excludeFromSemantics: true,
      settings: settings,
      child: ClipRect(child: cluster),
    );
  }
}

/// Recentres a swelling capsule shell about its resting centre line without
/// letting wide multi-item or text pills shift further outward than half of
/// their capped main-axis swell (`maxHorizontalSwell / 2`).
class _SwellRecenter extends SingleChildRenderObjectWidget {
  const _SwellRecenter({
    required this.morphScale,
    required this.vertical,
    required this.anchoredAtStart,
    super.child,
  });

  final double morphScale;
  final bool vertical;
  final bool anchoredAtStart;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSwellRecenter(
        morphScale: morphScale,
        vertical: vertical,
        anchoredAtStart: anchoredAtStart,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSwellRecenter renderObject,
  ) {
    renderObject
      ..morphScale = morphScale
      ..vertical = vertical
      ..anchoredAtStart = anchoredAtStart;
  }
}

class _RenderSwellRecenter extends RenderProxyBox {
  _RenderSwellRecenter({
    required double morphScale,
    required bool vertical,
    required bool anchoredAtStart,
  })  : _morphScale = morphScale,
        _vertical = vertical,
        _anchoredAtStart = anchoredAtStart;

  double _morphScale;
  set morphScale(double value) {
    if (_morphScale == value) return;
    _morphScale = value;
    markNeedsPaint();
  }

  bool _vertical;
  set vertical(bool value) {
    if (_vertical == value) return;
    _vertical = value;
    markNeedsPaint();
  }

  bool _anchoredAtStart;
  set anchoredAtStart(bool value) {
    if (_anchoredAtStart == value) return;
    _anchoredAtStart = value;
    markNeedsPaint();
  }

  Offset get _offset {
    if (_morphScale == 1.0 || _morphScale <= 0.01 || !hasSize) {
      return Offset.zero;
    }
    final frac = 1.0 - 1.0 / _morphScale;
    final mainExtent = _vertical ? size.height : size.width;
    final mainDelta = (mainExtent * frac).clamp(
      -GlassNavPinnedMetrics.maxHorizontalSqueeze,
      GlassNavPinnedMetrics.maxHorizontalSwell,
    );
    if (_vertical) {
      return Offset(0.0, -mainDelta * 0.5);
    }
    final dx = (_anchoredAtStart ? -mainDelta : mainDelta) * 0.5;
    final dy = -(size.height * frac) * 0.5;
    return Offset(dx, dy);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shift = _offset;
    if (shift == Offset.zero) {
      super.paint(context, offset);
      return;
    }
    super.paint(context, offset + shift);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final shift = _offset;
    if (shift != Offset.zero) {
      transform.translateByDouble(shift.dx, shift.dy, 0.0, 1.0);
    }
    super.applyPaintTransform(child, transform);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final shift = _offset;
    if (shift == Offset.zero) {
      return super.hitTest(result, position: position);
    }
    return result.addWithPaintOffset(
      offset: shift,
      position: position,
      hitTest: (result, transformed) =>
          super.hitTest(result, position: transformed),
    );
  }
}

/// Dissolves a [GlassBarItemBackground.own] item through its own glass.
///
/// The cluster's fade and blur are handed to the item's surface as a
/// [GlassMaterializeScope] — visibility for the glass, opacity and blur for
/// the content inside it — in place of the paint-time layers ordinary items
/// get. Composed with any enclosing scope rather than replacing it, so a
/// menu fading its trigger still reaches the surface.
class _OwnGlassDissolve extends StatelessWidget {
  const _OwnGlassDissolve({
    required this.opacity,
    required this.sigma,
    required this.child,
  });

  final double opacity;
  final double sigma;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final outer = GlassMaterializeScope.maybeOf(context);
    return GlassMaterializeScope(
      glassProgress: opacity * (outer?.glassProgress ?? 1.0),
      contentOpacity: opacity * (outer?.contentOpacity ?? 1.0),
      contentSigma: math.max(sigma, outer?.contentSigma ?? 0.0),
      child: child,
    );
  }
}

/// One item's content inside the cluster.
///
/// Icons are padded to the standard slot width; text items size to their
/// styled label with horizontal pill padding and a minimum width equal to the
/// shell's cross extent; custom content is measured at whatever width it wants.
class _ClusterItem extends StatelessWidget {
  const _ClusterItem({
    required this.item,
    required this.enabled,
    required this.crossExtent,
    required this.slotExtent,
    this.axis = Axis.horizontal,
    this.onMenuTap,
    this.onSheetTap,
    this.onLongPressStart,
    this.onLongPressMoveUpdate,
    this.onLongPressEnd,
    this.onLongPressCancel,
    this.onAccessibilityLongPress,
  });

  final GlassBarActionItem item;
  final bool enabled;

  /// Cross-axis thickness of the group shell (capsule height in a horizontal
  /// bar, strip width in a vertical strip).
  final double crossExtent;

  /// Length an icon is padded to along the bar, matching the group it sits
  /// in.
  final double slotExtent;

  /// The direction the group runs in.
  final Axis axis;

  /// Opens the capsule's pull-down.
  ///
  /// Supplied only for the one item acting as the menu trigger, and only on
  /// the side that can be tapped, so an outgoing item never reopens a menu on
  /// its way out.
  final VoidCallback? onMenuTap;

  /// Presents a [GlassBarItem.sheet]'s sheet out of the shell this item sits
  /// in. Supplied on the same terms as [onMenuTap].
  final void Function(GlassBarSheetItem item)? onSheetTap;

  /// Starts a `600 ms` hold gesture (used by the back-button history menu).
  final GestureLongPressStartCallback? onLongPressStart;

  /// Tracks finger motion after [onLongPressStart] for continuous
  /// slide-to-select.
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;

  /// Ends a continuous slide-to-select gesture.
  final GestureLongPressEndCallback? onLongPressEnd;

  /// Cancels an in-progress slide-to-select gesture.
  final GestureLongPressCancelCallback? onLongPressCancel;

  /// Opens the back-button history menu via assistive technology long-press.
  final VoidCallback? onAccessibilityLongPress;

  @override
  Widget build(BuildContext context) {
    // Promoted to a local so the sheet branch below can narrow it.
    final item = this.item;
    final interactive = enabled && item.enabled;

    Widget content = buildBarItemSlotContent(
      context,
      item: item,
      crossExtent: crossExtent,
      slotExtent: slotExtent,
      iconSize: barIconSizeFor(axis),
      axis: axis,
      imposeCrossExtent: false,
    );

    if (axis == Axis.horizontal && _isCustomMeasuredItem(item)) {
      final widthScope = _CustomItemWidthScope.maybeOf(context);
      if (widthScope != null) {
        content = _MeasureCustomItemWidth(
          item: item,
          onWidth: widthScope.reportWidth,
          child: content,
        );
      }
    }

    if (!item.enabled) {
      content = Opacity(opacity: 0.5, child: content);
    }

    if (!item.hasTap && onMenuTap == null) {
      if (item.label != null && item.label!.isNotEmpty) {
        return Semantics(
          container: true,
          label: item.label,
          child: ExcludeSemantics(child: content),
        );
      }
      return Semantics(explicitChildNodes: true, child: content);
    }

    // A sheet item morphs the whole shell, so the group presents it.
    final present = onSheetTap;
    final onTap = item is GlassBarSheetItem
        ? () => present == null ? item.onPresent(null) : present(item)
        : (onMenuTap ?? item.onTap);
    final hasLabel = item.label != null && item.label!.isNotEmpty;

    if (onLongPressStart != null) {
      return Semantics(
        button: true,
        enabled: item.enabled ? null : false,
        label: hasLabel ? item.label : null,
        onTap: interactive ? onTap : null,
        onLongPress: interactive ? onAccessibilityLongPress : null,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: interactive
              ? <Type, GestureRecognizerFactory>{
                  TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                      TapGestureRecognizer>(
                    () => TapGestureRecognizer(
                      debugOwner: 'GlassNavPinnedBackButton',
                    ),
                    (TapGestureRecognizer instance) {
                      instance.onTap = onTap;
                    },
                  ),
                  LongPressGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                          LongPressGestureRecognizer>(
                    () => LongPressGestureRecognizer(
                      duration: _kBackHistoryHoldDuration,
                      debugOwner: 'GlassNavPinnedBackButton',
                    ),
                    (LongPressGestureRecognizer instance) {
                      instance
                        ..onLongPressStart = onLongPressStart
                        ..onLongPressMoveUpdate = onLongPressMoveUpdate
                        ..onLongPressEnd = onLongPressEnd
                        ..onLongPressCancel = onLongPressCancel;
                    },
                  ),
                }
              : const <Type, GestureRecognizerFactory>{},
          child: hasLabel ? ExcludeSemantics(child: content) : content,
        ),
      );
    }

    return Semantics(
      button: true,
      enabled: item.enabled ? null : false,
      label: hasLabel ? item.label : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: interactive ? onTap : null,
        child: hasLabel ? ExcludeSemantics(child: content) : content,
      ),
    );
  }
}

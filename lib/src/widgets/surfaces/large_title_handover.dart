import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The [GlassLargeTitleController.collapseProgress] at or above which the
/// navigation title hands over from the large title to the inline bar title
/// when scrolling down.
///
/// Paired with [largeTitleHandoverDismissProgress] to provide a small
/// hysteresis band (`~2.6 pt` on a `52 pt` large title, matching live iOS 27.0
/// UIKit's `~2–3 pt` handover hysteresis) so resting near the collapse boundary
/// never chatters.
const double largeTitleHandoverRevealProgress = 0.85;

/// The [GlassLargeTitleController.collapseProgress] strictly below which the
/// navigation title hands back from the inline bar title to the large title
/// when scrolling back up.
const double largeTitleHandoverDismissProgress = 0.80;

/// Legacy single-threshold alias retained for internal reference; equals
/// [largeTitleHandoverRevealProgress].
const double largeTitleHandoverProgress = largeTitleHandoverRevealProgress;

/// Vertical travel (in logical pixels) of the inline bar title during its
/// reveal/dismiss transition, measured from live iOS 27.0 UIKit
/// (`HostedViewWrapper` rests at `y = 11.67 pt` and hides at `y = 26.67 pt`,
/// `+15.0 pt` below centre).
const double largeTitleInlineOffsetY = 15.0;

/// Peak gaussian blur sigma applied to the inline bar title when hidden,
/// measured from live iOS 27.0 UIKit (`HostedViewWrapper`
/// `gaussianBlur.inputRadius = 4.0 pt → 0.0 pt` coupled 1:1 with `1 - opacity`).
const double largeTitleInlineBlurSigma = 4.0;

/// Blur sigma below which `ImageFiltered` is bypassed so the settled inline
/// title composites with zero offscreen `ImageFilterLayer` overhead.
const double largeTitleInlineBlurThreshold = 0.05;

/// Critically damped spring driving the inline bar title reveal (`0 → 1`).
///
/// Calibrated against 120 Hz live iOS 27.0 UIKit interactive scroll captures on
/// iPhone 18 Pro (`response = 0.44 s`, `bounce = 0.0`, RMSE `0.0013` slow drag,
/// `0.0020` fast flick).
final SpringDescription largeTitleInlineRevealSpring =
    SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 440),
  bounce: 0.0,
);

/// Critically damped spring driving the inline bar title dismissal (`1 → 0`).
///
/// Calibrated against 120 Hz live iOS 27.0 UIKit interactive scroll captures on
/// iPhone 18 Pro (`response = 0.67 s`, `bounce = 0.0`, RMSE `0.0013` slow drag,
/// `0.0007` fast flick).
final SpringDescription largeTitleInlineDismissSpring =
    SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 670),
  bounce: 0.0,
);

/// Settle tolerance for the inline title reveal/dismiss springs.
///
/// Matches iOS 27.0's observed settle cutoff (`~0.5%` residual at `~530 ms`
/// reveal / `~780 ms` dismiss) so the ticker stops promptly without ~400 ms of
/// invisible sub-LSB tail frames.
const Tolerance largeTitleInlineSpringTolerance = Tolerance(
  distance: 0.005,
  velocity: 0.05,
);

/// Duration of the large title's opacity cross-dissolve (`0 ↔ 1`) at the
/// handover crossing, measured from live iOS 27.0 UIKit
/// (`NavigationBarLargeTitleView` `CABasicAnimation(opacity)` = `200 ms`
/// `easeInEaseOut` on both collapse and return).
const Duration largeTitleHandoverFadeDuration = Duration(milliseconds: 200);

/// Shared per-controller hysteresis state so [GlassLargeTitle] and
/// [GlassAppBar] always agree atomically on which heading owns semantics and
/// visibility across every scroll offset, including inside the hysteresis band.
final Expando<bool> _inlineVisibleState =
    Expando<bool>('largeTitleInlineVisible');

/// Updates and returns whether the inline bar title should be active for
/// [controller] at collapse [progress].
bool updateLargeTitleInlineVisible(Object controller, double progress) {
  final current = _inlineVisibleState[controller] ?? false;
  final next = current
      ? progress >= largeTitleHandoverDismissProgress
      : progress >= largeTitleHandoverRevealProgress;
  _inlineVisibleState[controller] = next;
  return next;
}

/// Returns whether the inline bar title is currently active for [controller]
/// at collapse [progress].
bool isLargeTitleInlineVisible(Object controller, double progress) {
  return _inlineVisibleState[controller] ??
      (progress >= largeTitleHandoverRevealProgress);
}

/// Resets the hysteresis state for [controller] to match [progress] directly,
/// used when a fresh [ScrollPosition] attaches (e.g. remounting a
/// `CustomScrollView` at offset `0.0`).
bool resetLargeTitleInlineVisible(Object controller, double progress) {
  final next = progress >= largeTitleHandoverRevealProgress;
  _inlineVisibleState[controller] = next;
  return next;
}

/// Internal per-controller set of currently mounted [GlassLargeTitle] state
/// objects so [GlassLargeTitleController] does not expose internal attachment
/// queries on the frozen 1.x public API.
final Expando<Set<Object>> _attachedTitlesState =
    Expando<Set<Object>>('largeTitleAttachedTitles');

/// Returns whether at least one [GlassLargeTitle] is currently mounted for
/// [controller].
bool hasLargeTitleAttached(Object controller) =>
    _attachedTitlesState[controller]?.isNotEmpty ?? false;

/// Registers [owner] as an attached [GlassLargeTitle] for [controller].
///
/// Returns `true` when attachment transitioned from none (`0`) to at least one.
bool attachLargeTitle(Object controller, Object owner) {
  final titles = _attachedTitlesState[controller] ??= <Object>{};
  final wasAttached = titles.isNotEmpty;
  titles.add(owner);
  return !wasAttached;
}

/// Unregisters [owner] as an attached [GlassLargeTitle] for [controller].
///
/// Returns `true` when attachment transitioned to none (`0`).
bool detachLargeTitle(Object controller, Object owner) {
  final titles = _attachedTitlesState[controller];
  if (titles == null || !titles.remove(owner)) return false;
  return titles.isEmpty;
}

/// Internal per-controller synchronous attachment/reset listeners used by
/// [GlassAppBar] and [VerticalBarTitleRow] so [GlassLargeTitleController] does
/// not expose internal coordination hooks on the frozen 1.x public API.
final Expando<List<VoidCallback>> _attachmentListenersState =
    Expando<List<VoidCallback>>('largeTitleAttachmentListeners');

/// Internal monotonic counter incremented whenever a sole [ScrollPosition]
/// attaches or remains after a multi-position detach and snaps
/// [GlassLargeTitleController.collapseProgress].
final Expando<int> _resetEpochState = Expando<int>('largeTitleResetEpoch');

/// Registers a synchronous attachment/reset listener for [controller].
void addLargeTitleAttachmentListener(Object controller, VoidCallback listener) {
  final listeners = _attachmentListenersState[controller] ??= <VoidCallback>[];
  listeners.add(listener);
}

/// Removes a synchronous attachment/reset listener for [controller].
void removeLargeTitleAttachmentListener(
  Object controller,
  VoidCallback listener,
) {
  _attachmentListenersState[controller]?.remove(listener);
}

/// Invokes all registered synchronous attachment/reset listeners for
/// [controller].
void notifyLargeTitleAttachmentListeners(Object controller) {
  final listeners = _attachmentListenersState[controller];
  if (listeners == null || listeners.isEmpty) return;
  for (final listener in List<VoidCallback>.of(listeners)) {
    listener();
  }
}

/// Returns the current reset epoch for [controller].
int largeTitleResetEpoch(Object controller) =>
    _resetEpochState[controller] ?? 0;

/// Increments and returns the reset epoch for [controller].
int bumpLargeTitleResetEpoch(Object controller) {
  final next = (_resetEpochState[controller] ?? 0) + 1;
  _resetEpochState[controller] = next;
  return next;
}

/// Releases all internal handover state associated with [controller].
void disposeLargeTitleHandoverState(Object controller) {
  _inlineVisibleState[controller] = null;
  _attachedTitlesState[controller] = null;
  _attachmentListenersState[controller] = null;
  _resetEpochState[controller] = null;
}

/// Internal builder that rebuilds whenever a [GlassLargeTitleController]
/// notifies scroll/search listeners OR its [GlassLargeTitle] attachment/reset
/// state changes.
///
/// Attachment and reset callbacks often fire during `initState`, `deactivate`,
/// or `finalizeTree` (`persistentCallbacks` / `midFrameMicrotasks`). In those
/// phases the rebuild is coalesced into a single post-frame callback rather
/// than calling `setState` during build. Accepting a nullable [controller]
/// lets callers such as [GlassScaffold] keep the element tree stable across
/// `null ↔ non-null` posture transitions without remounting [child].
class LargeTitleChromeBuilder extends StatefulWidget {
  /// Creates a builder subscribed to [controller] when non-null.
  const LargeTitleChromeBuilder({
    super.key,
    required this.controller,
    required this.builder,
    this.child,
  });

  /// The [GlassLargeTitleController] to observe, or `null` when none is active.
  final Listenable? controller;

  /// Called on build and whenever [controller] notifies or attachment changes.
  final TransitionBuilder builder;

  /// Optional static child forwarded to [builder].
  final Widget? child;

  @override
  State<LargeTitleChromeBuilder> createState() =>
      _LargeTitleChromeBuilderState();
}

class _LargeTitleChromeBuilderState extends State<LargeTitleChromeBuilder> {
  bool _rebuildScheduled = false;

  @override
  void initState() {
    super.initState();
    _subscribe(widget.controller);
  }

  @override
  void didUpdateWidget(LargeTitleChromeBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _unsubscribe(oldWidget.controller);
      _subscribe(widget.controller);
    }
  }

  @override
  void dispose() {
    _unsubscribe(widget.controller);
    super.dispose();
  }

  void _subscribe(Listenable? controller) {
    if (controller == null) return;
    controller.addListener(_onSignal);
    addLargeTitleAttachmentListener(controller, _onSignal);
  }

  void _unsubscribe(Listenable? controller) {
    if (controller == null) return;
    controller.removeListener(_onSignal);
    removeLargeTitleAttachmentListener(controller, _onSignal);
  }

  void _onSignal() {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_rebuildScheduled) return;
      _rebuildScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _rebuildScheduled = false;
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.child);
}

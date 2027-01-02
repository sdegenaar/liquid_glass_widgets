import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import '../../src/utils/glass_localizations.dart';
import '../../src/widgets/overlays/arrowed_popover_chrome.dart';
import '../../src/widgets/overlays/arrowed_popover_layout.dart';
import '../../utils/glass_morph_controller.dart';
import '../../utils/liquid_morph_physics.dart';
import '../../src/renderer/glass_backdrop_group.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/widgets/surfaces/vertical_bar_presentation.dart';

import '../../constants/glass_defaults.dart';
import '../../types/glass_quality.dart';
import '../containers/glass_container.dart';
import '../shared/adaptive_liquid_glass_layer.dart';
import 'glass_menu.dart' show GlassMenuAlignment;
import 'glass_modal_sheet.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../theme/glass_theme.dart';
import '../shared/glass_accessibility_scope.dart';
import '../../src/widgets/overlays/overlay_escape_scope.dart';
import '../../src/widgets/overlays/overlay_scroll_boundary.dart';
import '../../src/widgets/overlays/overlay_semantics_host.dart';

part 'shared/glass_popover_internal.dart';

/// Which edge of an arrowed [GlassPopover] carries the directional glass
/// pointer.
///
/// Mirrors SwiftUI's `.popover(arrowEdge:)` and UIKit's
/// `UIPopoverArrowDirection`: the arrow protrudes from this edge of the popover
/// toward the trigger, placing the popover on the opposite side of the trigger:
///
/// ```text
///   GlassPopoverArrowEdge.bottom       GlassPopoverArrowEdge.top
///   ┌──────────────────┐                  [ Trigger ]
///   │   Popover body   │                       ▲
///   └────────▼─────────┘               ┌───────┴─────────┐
///        [ Trigger ]                   │  Popover body   │
///                                      └─────────────────┘
/// ```
///
/// [leading] and [trailing] resolve against the ambient [Directionality]
/// (`left` / `right` in LTR, mirrored in RTL).
enum GlassPopoverArrowEdge {
  /// Arrow on the popover's top edge pointing up; popover sits below the
  /// trigger.
  top,

  /// Arrow on the popover's bottom edge pointing down; popover sits above the
  /// trigger.
  bottom,

  /// Arrow on the popover's leading edge (`left` in LTR, `right` in RTL);
  /// popover sits on the trailing side of the trigger.
  leading,

  /// Arrow on the popover's trailing edge (`right` in LTR, `left` in RTL);
  /// popover sits on the leading side of the trigger.
  trailing,
}

/// How a [GlassPopover] adapts its presentation in compact horizontal size
/// classes (`width < 600 pt`, such as iPhones and narrow split-screen windows).
///
/// Mirrors SwiftUI's `.presentationCompactAdaptation(_:)`
/// (`PresentationAdaptation`) and UIKit's
/// `UIPopoverPresentationController.adaptiveSheetPresentationController`.
enum GlassPresentationAdaptation {
  /// Default `1.x` behaviour: stays presented as a popover on all widths so
  /// existing phone layouts and tests are preserved without breaking changes.
  automatic,

  /// Always presents as an anchored popover even on compact widths, mirroring
  /// SwiftUI `.presentationCompactAdaptation(.popover)`.
  popover,

  /// Disables compact adaptation, keeping the popover presentation on all
  /// widths, mirroring SwiftUI `.presentationCompactAdaptation(.none)`.
  none,

  /// Adapts to a bottom [GlassModalSheet] when the viewport width is compact
  /// (`< 600 pt`), while remaining an anchored popover on regular viewports
  /// (`>= 600 pt`, such as iPadOS and macOS). Mirrors SwiftUI
  /// `.presentationCompactAdaptation(.sheet)`.
  sheet,
}

/// A liquid glass popover that morphs from its trigger button or presents with
/// an integral directional glass arrow (`showArrow: true`).
///
/// [GlassPopover] implements the same iOS 26 liquid morph animation as
/// [GlassMenu], but instead of presenting a list of menu items, it presents
/// **any custom widget**. Use it for tooltips, mini forms, preview cards,
/// colour pickers, or any content that should appear in a glass overlay.
///
/// The popover morphs from the trigger button using spring physics and the
/// dual-blob metaball technique, creating a teardrop expansion effect.
///
/// ## Features
/// - **Liquid morph animation**: Same teardrop physics as [GlassMenu]
/// - **Custom content**: Any widget, not just menu items
/// - **Self-closing**: Content receives a `close` callback
/// - **Auto-positioning**: Detects best alignment from trigger position
/// - **Screen-edge clamping**: Keeps popover within safe area
/// - **Barrier dismissal**: Tap outside to close (configurable)
/// - **Blur ramp**: The backdrop blur eases in with the morph instead of
///   paying its full raster cost from the first frame — see [blurRampDuration]
///
/// ## Usage
///
/// ### Basic Usage
/// ```dart
/// GlassPopover(
///   trigger: Icon(CupertinoIcons.info_circle, color: Colors.white),
///   contentBuilder: (context, close) => Padding(
///     padding: EdgeInsets.all(16),
///     child: Text('Hello from the popover!',
///       style: TextStyle(color: Colors.white)),
///   ),
/// )
/// ```
///
/// ### With Interactive Trigger
/// ```dart
/// GlassPopover(
///   triggerBuilder: (context, toggle) => GlassButton(
///     onTap: toggle,
///     child: Text('Show Details'),
///   ),
///   contentBuilder: (context, close) => Padding(
///     padding: EdgeInsets.all(16),
///     child: Column(
///       mainAxisSize: MainAxisSize.min,
///       children: [
///         Text('Profile Details', style: TextStyle(color: Colors.white)),
///         SizedBox(height: 12),
///         GlassButton(onTap: close, child: Text('Done')),
///       ],
///     ),
///   ),
/// )
/// ```
///
/// ### With Fixed Height (Scrollable)
/// ```dart
/// GlassPopover(
///   popoverHeight: 300,
///   trigger: Icon(CupertinoIcons.list_bullet),
///   contentBuilder: (context, close) => ListView.builder(
///     itemCount: 50,
///     itemBuilder: (context, i) => ListTile(title: Text('Item $i')),
///   ),
/// )
/// ```
///
/// ### Custom Alignment
/// ```dart
/// GlassPopover(
///   alignment: GlassMenuAlignment.bottomCenter,
///   trigger: Icon(CupertinoIcons.arrow_down),
///   contentBuilder: (context, close) => Text('Below the trigger'),
/// )
/// ```
class GlassPopover extends StatefulWidget {
  /// Creates a liquid glass popover.
  const GlassPopover({
    super.key,
    this.trigger,
    this.triggerBuilder,
    required this.contentBuilder,
    this.popoverWidth = 280,
    this.popoverHeight,
    double? popoverBorderRadius,
    this.alignment,
    this.showArrow = false,
    this.arrowEdge,
    this.compactAdaptation = GlassPresentationAdaptation.automatic,
    this.autoAdjustToScreen = true,
    EdgeInsets? screenPadding,
    this.settings,
    this.quality,
    this.morphSpeed = MorphSpeed.normal,
    this.platformViewBackdrop = false,
    this.stretch = 0.3,
    this.interactionScale = 1.02,
    this.stretchResistance = 0.08,
    this.stretchAxis,
    this.allowPositiveX,
    this.allowNegativeX,
    this.allowPositiveY,
    this.allowNegativeY,
    this.enableInteractionGlow = true,
    this.glowOnTapOnly = true,
    this.glowColor,
    this.glowRadius = 0.6,
    this.glowIntensity = 0.0,
    this.onClose,
    this.onOpen,
    this.barrierDismissible = true,
    Duration? blurRampDuration,
    this.blurRampCurve = Curves.easeOut,
    this.semanticLabel,
    this.controller,
  })  : assert(trigger != null || triggerBuilder != null,
            'Either trigger or triggerBuilder must be provided'),
        popoverBorderRadius = popoverBorderRadius ?? (showArrow ? 32.0 : 24.0),
        screenPadding = screenPadding ??
            (showArrow ? const EdgeInsets.all(10) : const EdgeInsets.all(12)),
        blurRampDuration = blurRampDuration ??
            (showArrow ? Duration.zero : const Duration(milliseconds: 260));

  /// The widget that triggers the popover.
  ///
  /// If provided, this widget will be wrapped in a [GestureDetector] to handle
  /// taps. Use this for simple, non-interactive triggers like Icons or Text.
  ///
  /// If your trigger is interactive (like a [GlassButton]), use
  /// [triggerBuilder] instead to manually handle the tap event.
  final Widget? trigger;

  /// What the [trigger] opens, announced by screen readers (for example
  /// "More actions").
  ///
  /// The [trigger] is exposed as a button. A text trigger names itself, so
  /// this matters most for an icon. Not used with [triggerBuilder], whose
  /// widget carries its own semantics.
  final String? semanticLabel;

  /// A builder for the trigger widget that provides access to the popover
  /// toggle callback.
  ///
  /// Use this when your trigger widget handles its own interactions
  /// (e.g., a [GlassButton] or [IconButton]).
  ///
  /// Example:
  /// ```dart
  /// GlassPopover(
  ///   triggerBuilder: (context, toggle) => GlassButton(
  ///     onTap: toggle,
  ///     child: Text('Open'),
  ///   ),
  ///   ...,
  /// )
  /// ```
  final Widget Function(BuildContext context, VoidCallback togglePopover)?
      triggerBuilder;

  /// Builder for the popover content.
  ///
  /// Receives a `close` callback so content can dismiss the popover
  /// programmatically (e.g., a "Done" button).
  ///
  /// The content is rendered directly inside the morphing [GlassContainer],
  /// so it inherits the glass effect. The widget should use
  /// [MainAxisSize.min] or constrained height to size correctly.
  final Widget Function(BuildContext context, VoidCallback close)
      contentBuilder;

  /// Width of the expanded popover.
  ///
  /// Defaults to 280.
  final double popoverWidth;

  /// Fixed height for the popover.
  ///
  /// If null, the popover sizes itself to fit its content (intrinsic height).
  /// If provided, the popover will have a fixed height — the content is
  /// responsible for its own scrolling.
  final double? popoverHeight;

  /// Border radius of the expanded popover.
  ///
  /// Defaults to `24.0` for the trigger-morphing popover (`showArrow: false`)
  /// and `32.0` when [showArrow] is `true` (matching live iOS 27
  /// `UIPopoverPresentationController`).
  final double popoverBorderRadius;

  /// The alignment of the popover relative to the trigger.
  ///
  /// Used when [showArrow] is `false`. If null or [GlassMenuAlignment.none],
  /// the popover auto-detects the best alignment based on the trigger's screen
  /// position. When [showArrow] is `true`, placement is controlled by
  /// [arrowEdge] instead.
  final GlassMenuAlignment? alignment;

  /// Whether to present the popover in iOS 27 `UIPopoverPresentationController`
  /// directional-arrow mode with an integral `13 pt` SDF-filleted glass
  /// pointer.
  ///
  /// When `true`:
  /// - The trigger remains visible while the popover scales and fades out of
  ///   its arrow tip using iOS 27's calibrated popover springs.
  /// - Auto-placement tries `above → below → right → left` when [arrowEdge] is
  ///   `null`, pinning the arrow centre to the trigger centre (clamped inside
  ///   the body's straight run).
  /// - Defaults [popoverBorderRadius] to `32.0` and [screenPadding] to
  ///   `EdgeInsets.all(10)`, with a soft wide popover shadow when no explicit
  ///   `settings.shadow` is supplied.
  ///
  /// Defaults to `false` to preserve the existing trigger-morphing popover in
  /// `1.x`.
  final bool showArrow;

  /// Preferred edge of the popover carrying the directional arrow when
  /// [showArrow] is `true`.
  ///
  /// When `null` (the default), the popover automatically selects the best
  /// placement in `above → below → right → left` priority order.
  ///
  /// When non-null and [autoAdjustToScreen] is `true`, this edge is honored
  /// whenever it fits within safe bounds and automatically flips
  /// (`preferred → opposite → cross-axis`) if constrained near a screen edge,
  /// after rotation, or above a keyboard. Set [autoAdjustToScreen] to `false`
  /// to strictly lock [arrowEdge] with no flipping or clamping. Ignored when
  /// [showArrow] is `false`.
  final GlassPopoverArrowEdge? arrowEdge;

  /// How this popover adapts on compact-width viewports (`width < 600 pt`).
  ///
  /// Mirrors SwiftUI's `.presentationCompactAdaptation(_:)`.
  /// - [GlassPresentationAdaptation.automatic] (default in `1.x`): keeps the
  ///   popover presentation across all widths for backwards compatibility.
  /// - [GlassPresentationAdaptation.popover] / [GlassPresentationAdaptation.none]:
  ///   explicitly keeps the anchored popover even on compact widths.
  /// - [GlassPresentationAdaptation.sheet]: adapts into a [GlassModalSheet]
  ///   on compact widths (`< 600 pt`) and stays a popover on regular widths
  ///   (`>= 600 pt`).
  final GlassPresentationAdaptation compactAdaptation;

  /// Whether to automatically adjust the popover position to keep it on screen.
  ///
  /// Defaults to true.
  final bool autoAdjustToScreen;

  /// Minimum distance between the popover and screen edges.
  ///
  /// Only applies when [autoAdjustToScreen] is true.
  /// Defaults to `EdgeInsets.all(12)` when [showArrow] is `false`, or
  /// `EdgeInsets.all(10)` when [showArrow] is `true` (matching live iOS 27
  /// popover safe-area layout margins).
  final EdgeInsets screenPadding;

  /// Custom glass settings for the popover container.
  ///
  /// If null, inherits from parent [AdaptiveLiquidGlassLayer] or uses subtle
  /// overlay defaults.
  final LiquidGlassSettings? settings;

  /// Rendering quality for the glass effect.
  ///
  /// If null, inherits from parent quality or defaults via
  /// [GlassThemeHelpers.resolveQuality].
  final GlassQuality? quality;

  /// Speed profile of the liquid glass morph animation.
  ///
  /// Defaults to [MorphSpeed.normal], matching the calibrated iOS 27 open and
  /// close spring profiles.
  final MorphSpeed morphSpeed;

  /// Whether the popover sits over a platform view (e.g. a native map or video
  /// player) whose pixels Impeller's shader capture cannot read.
  ///
  /// When `true`, routes the glass surface to the live [BackdropFilter] path so
  /// the platform view beneath is blurred cleanly. Defaults to `false`.
  final bool platformViewBackdrop;

  /// Liquid stretch factor.
  ///
  /// Defaults to 0.3 (subtle stretch for popovers).
  final double stretch;

  /// Scale factor applied on touch.
  ///
  /// Defaults to 1.02.
  final double interactionScale;

  /// The resistance factor to apply to the drag offset.
  ///
  /// Higher values make the drag feel "stickier". Default: 0.08.
  final double stretchResistance;

  /// The axis to constrain the stretch to. If null, stretches in both axes.
  final Axis? stretchAxis;

  /// Whether to allow stretch in the positive X direction (Right).
  /// If null, automatically determined by popover position.
  final bool? allowPositiveX;

  /// Whether to allow stretch in the negative X direction (Left).
  /// If null, automatically determined by popover position.
  final bool? allowNegativeX;

  /// Whether to allow stretch in the positive Y direction (Down).
  /// If null, automatically determined by popover position.
  final bool? allowPositiveY;

  /// Whether to allow stretch in the negative Y direction (Up).
  /// If null, automatically determined by popover position.
  final bool? allowNegativeY;

  /// Whether to show glow/glare on touch for tactile feedback.
  ///
  /// Defaults to true.
  final bool enableInteractionGlow;

  /// Whether the glow should act as a momentary tap indicator.
  ///
  /// Defaults to true.
  final bool glowOnTapOnly;

  /// Custom color for the touch interaction glow.
  final Color? glowColor;

  /// Radius of the touch interaction glow.
  ///
  /// Defaults to 0.6.
  final double glowRadius;

  /// The intensity of the interactive glow.
  ///
  /// Defaults to 0.0.
  final double glowIntensity;

  /// Called when the popover begins closing.
  ///
  /// Fires immediately when a close is triggered — tap outside the barrier,
  /// re-tapping the trigger, calling the `close` callback, or calling
  /// [GlassPopoverController.close] — **before** the close animation completes.
  final VoidCallback? onClose;

  /// Called when the popover begins opening.
  ///
  /// Fires immediately when the popover is triggered, before the animation starts.
  final VoidCallback? onOpen;

  /// Whether tapping outside the popover dismisses it.
  ///
  /// Defaults to true.
  final bool barrierDismissible;

  /// How long the backdrop blur takes to ramp from `0` up to [settings]'s
  /// `blur` once the popover starts morphing open.
  ///
  /// **Why this exists.** The per-frame [BackdropFilter] blur is the dominant
  /// raster cost while a popover morphs out of its trigger. Rendering it at
  /// full strength from the very first frame pays that cost during the
  /// cheapest, still-growing part of the morph — precisely the frames most
  /// prone to dropping. Easing the blur in over the morph keeps those early
  /// frames cheap and reaches full strength only as the popover settles.
  /// Measured on mid-range mobile GPUs this roughly halves the raster time of
  /// the open transition (see `CHANGELOG.md` for `0.21.7` and
  /// `docs/POPOVER_BLUR_RAMP.md`).
  ///
  /// Because it is animated continuously (rather than snapped on after a fixed
  /// delay) the transition is never visible as an on/off switch — the blur
  /// simply blooms in with the glass.
  ///
  /// Defaults to `Duration(milliseconds: 260)` when [showArrow] is `false` —
  /// about the window the liquid morph itself settles in — and [Duration.zero]
  /// when [showArrow] is `true` so arrowed popovers match native iOS 27
  /// SwiftUI/UIKit full-frost scale-and-fade presentation from frame 1 (pass an
  /// explicit non-zero duration to opt into a blur ramp on arrowed popovers).
  /// Set to [Duration.zero] to disable the ramp on non-arrowed popovers as
  /// well. The ramp is also skipped automatically when the platform "reduce
  /// motion" accessibility setting is active.
  final Duration blurRampDuration;

  /// The easing curve the blur ramp follows from `0` → full strength over
  /// [blurRampDuration].
  ///
  /// Defaults to [Curves.easeOut] so the blur arrives gently and is already
  /// near-full by the time the content fades in. Ignored when
  /// [blurRampDuration] is [Duration.zero].
  final Curve blurRampCurve;

  /// Opens and closes the popover from outside its trigger
  /// ([GlassPopoverController.open] / [GlassPopoverController.close] /
  /// [GlassPopoverController.toggle]) — the same seam `GlassMenu.controller`
  /// gives a menu, for a popover whose host decides when it appears
  /// (state-driven UI, a guided tour, a section opened from elsewhere).
  ///
  /// For a purely controller-driven anchor that should not intercept taps or
  /// announce button semantics on its own, pass `triggerBuilder: (_, _) => anchor`
  /// instead of [trigger].
  ///
  /// One controller drives one mounted [GlassPopover] at a time.
  final GlassPopoverController? controller;

  @override
  State<GlassPopover> createState() => _GlassPopoverState();
}

/// Commands a [GlassPopover] to open, close, or toggle from outside its
/// trigger.
///
/// [open] morphs from the trigger's current position exactly as a trigger tap
/// does; [close] runs the rubber-band collapse and fires [GlassPopover.onClose].
class GlassPopoverController {
  _GlassPopoverState? _state;

  void _attach(_GlassPopoverState state) => _state = state;

  void _detach(_GlassPopoverState state) {
    if (identical(_state, state)) _state = null;
  }

  /// Whether the popover's overlay (or compact-adapted modal sheet) is shown.
  bool get isOpen =>
      (_state?._overlayController.isShowing ?? false) ||
      (_state?._adaptedSheetOpen ?? false);

  /// Opens the popover, as a tap on its trigger does.
  ///
  /// Safe no-op if the popover is already open/opening, detached, or has not
  /// yet been laid out (for mount-time opens, call from
  /// `WidgetsBinding.instance.addPostFrameCallback`). When called while a close
  /// morph is in progress, reverses cleanly back to open.
  void open() => _state?._openPopover();

  /// Closes the popover, as a tap outside it does.
  ///
  /// Safe no-op if the popover is already closed, closing, or detached.
  void close() => _state?._closePopover();

  /// Toggles the popover, matching a tap on its trigger.
  ///
  /// Unlike checking [isOpen] manually (which stays `true` until the close
  /// animation finishes), [toggle] reverses cleanly back to open when called
  /// mid-close.
  void toggle() => _state?._togglePopover();
}

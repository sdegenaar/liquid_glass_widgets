import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'glass_focus_ring_painter.dart';

/// A shared accessibility and focus region for interactive glass widgets.
///
/// ## Modes
///
/// ### Interactive mode (default constructor)
///
/// Encapsulates:
/// - Semantic boundaries and roles.
/// - Keyboard focus traversal via [FocusableActionDetector].
/// - Space/Enter [ActivateIntent] mapping.
/// - The iOS 26-style focus ring painting (using a [ValueListenableBuilder] to
///   ensure zero GPU cost for touch users).
///
/// ### Observe mode ([GlassFocusRegion.observe])
///
/// For text inputs and other widgets that already own their [FocusNode]
/// (e.g. [CupertinoTextField]). In this mode the widget:
/// - Does **not** create a [FocusableActionDetector].
/// - Does **not** register any keyboard [Actions].
/// - Simply listens to the provided [FocusNode] and paints the iOS 26-style
///   focus ring when the node gains focus.
///
/// All keyboard intent handling and semantics remain with the wrapped widget.
///
/// **Use this for [GlassTextField], [GlassSearchBar], or any widget where
/// [CupertinoTextField] already manages the focus lifecycle.**
///
/// **State Lifting:**
/// In interactive mode, this region accepts [ValueNotifier]s from the parent
/// widget and updates them, allowing the parent to react to hover/focus
/// changes with zero additional rebuilds.
class GlassFocusRegion extends StatefulWidget {
  /// Interactive mode: full keyboard traversal, semantics, and focus ring.
  const GlassFocusRegion({
    required this.child,
    required this.enabled,
    this.shape,
    this.observedFocusNode,
    this.isFocusedNotifier,
    this.isHoveredNotifier,
    this.focusNode,
    this.canRequestFocus = true,
    this.autofocus = false,
    this.semanticLabel,
    this.semanticsIdentifier,
    this.isButton = false,
    this.isLink = false,
    this.isSlider = false,
    this.tracksSelection = false,
    this.isSelected = false,
    this.toggled,
    this.checked,
    this.mutuallyExclusiveChecked = true,
    this.onKeyboardActivate,
    this.onKeyboardIncrease,
    this.onKeyboardDecrease,
    this.semanticOnTap,
    this.semanticOnLongPress,
    this.semanticValue,
    this.semanticIncreasedValue,
    this.semanticDecreasedValue,
    this.semanticOnIncrease,
    this.semanticOnDecrease,
    super.key,
  }) : assert(
          !(isLink && checked != null),
          'GlassFocusRegion cannot set both isLink: true and a non-null '
          'checked value.',
        );

  /// Observe mode: paints the focus ring by listening to an external
  /// [FocusNode] without creating a [FocusableActionDetector].
  ///
  /// Use this for [GlassTextField], [GlassSearchBar], or any widget where
  /// [CupertinoTextField] already manages the focus lifecycle. The wrapped
  /// widget retains full control of its [FocusNode] and keyboard handling.
  // ignore: prefer_const_constructors_in_immutables
  GlassFocusRegion.observe({
    required this.child,
    required FocusNode focusNode,
    required ShapeBorder
        shape, // non-nullable; field is ShapeBorder? so this.shape would widen the type
    super.key,
  })  : observedFocusNode = focusNode,
        enabled = true,
        shape = shape, // ignore: prefer_initializing_formals
        isFocusedNotifier = null,
        isHoveredNotifier = null,
        focusNode = null,
        canRequestFocus = false,
        autofocus = false,
        semanticLabel = null,
        semanticsIdentifier = null,
        isButton = false,
        isLink = false,
        isSlider = false,
        tracksSelection = false,
        isSelected = false,
        toggled = null,
        checked = null,
        mutuallyExclusiveChecked = true,
        onKeyboardActivate = null,
        onKeyboardIncrease = null,
        onKeyboardDecrease = null,
        semanticOnTap = null,
        semanticOnLongPress = null,
        semanticValue = null,
        semanticIncreasedValue = null,
        semanticDecreasedValue = null,
        semanticOnIncrease = null,
        semanticOnDecrease = null;

  // ── Shared fields ────────────────────────────────────────────────────────

  /// The widget tree inside the focus region.
  final Widget child;

  /// The exact shape of the widget, used to draw the focus ring.
  /// If null, no visual focus ring is painted by this region.
  final ShapeBorder? shape;

  /// Whether the widget is interactive and focusable.
  final bool enabled;

  // ── Observe-mode only ────────────────────────────────────────────────────

  /// When non-null, this widget operates in "observe" mode.
  ///
  /// See [GlassFocusRegion.observe].
  final FocusNode? observedFocusNode;

  // ── Interactive-mode fields ───────────────────────────────────────────────

  /// Externally provided focus node (from the parent's widget parameter).
  final FocusNode? focusNode;

  /// Whether the widget can request focus.
  final bool canRequestFocus;

  /// Whether to request focus immediately.
  final bool autofocus;

  /// A notifier that this region will update when keyboard focus arrives/leaves.
  /// If null, the region will manage its own internal state.
  final ValueNotifier<bool>? isFocusedNotifier;

  /// A notifier that this region will update when mouse hover enters/exits.
  /// If null, the region will manage its own internal state.
  final ValueNotifier<bool>? isHoveredNotifier;

  /// The semantic label for screen readers.
  ///
  /// When non-null, this label **replaces** the semantics of [child]: the
  /// child's own text is excluded so the control is announced once, by this
  /// name, on a single node. Leave it null when [child] should name the
  /// control itself (e.g. a list tile's title and subtitle).
  final String? semanticLabel;

  /// A stable identifier for this region's semantics node, for UI test
  /// automation. Never announced. If null, no identifier is set.
  final String? semanticsIdentifier;

  /// Whether this region should announce as a button to screen readers.
  final bool isButton;

  /// Whether this region should announce as a link to screen readers.
  ///
  /// When true, sets `link: true` and suppresses `button` because macOS
  /// `AXPlatformNodeCocoa` prioritizes `button` over `link` (which would
  /// otherwise expose the node as `AXButton` instead of `AXLink`).
  final bool isLink;

  /// Whether this is a slider for screen readers.
  final bool isSlider;

  /// Whether this region participates in a mutual exclusivity group (like a
  /// segmented control).
  ///
  /// When true, unselected states emit `hasSelectedState: true` (with `selected: false`)
  /// so screen readers announce "not selected", making it clear this is a selectable
  /// option among others. When false (e.g. for standard buttons), unselected
  /// states omit the selected trait entirely to avoid confusing announcements.
  final bool tracksSelection;

  /// Whether the widget is currently selected (if it supports selection).
  final bool isSelected;

  /// The toggled state (for switches). If null, this semantic is not applied.
  final bool? toggled;

  /// The checked state of a radio button or checkbox: when non-null the region
  /// reads as checked or unchecked in place of the button role, which takes
  /// precedence over a checked state on macOS (the bridge gives `button` its
  /// role first). If null, this semantic is not applied.
  final bool? checked;

  /// Whether a non-null [checked] state belongs to a mutually exclusive group
  /// (radio button) rather than an independent checkbox.
  ///
  /// Defaults to `true` (`inMutuallyExclusiveGroup: true`). Set to `false` to
  /// emit checkbox semantics (`inMutuallyExclusiveGroup: null`).
  final bool mutuallyExclusiveChecked;

  /// Callback fired when the user presses Space or Enter while focused.
  final VoidCallback? onKeyboardActivate;

  /// Callback fired when the user presses the arrow key that increases an
  /// adjustable control (such as a slider) while focused: Up, or the
  /// trailing arrow (Right in a left-to-right layout, Left in right-to-left).
  ///
  /// When this or [onKeyboardDecrease] is set, the region handles the arrow
  /// keys, which otherwise move focus. Under [NavigationMode.directional]
  /// it handles Left and Right only, and Up and Down still move focus.
  final VoidCallback? onKeyboardIncrease;

  /// Callback fired when the user presses the arrow key that decreases an
  /// adjustable control while focused: Down, or the leading arrow. See
  /// [onKeyboardIncrease].
  final VoidCallback? onKeyboardDecrease;

  /// Callback fired when screen readers invoke a tap.
  final VoidCallback? semanticOnTap;

  /// Callback fired when screen readers invoke a long press.
  final VoidCallback? semanticOnLongPress;

  /// Semantic value for sliders (e.g. '50%').
  final String? semanticValue;

  /// Semantic increased value for sliders.
  final String? semanticIncreasedValue;

  /// Semantic decreased value for sliders.
  final String? semanticDecreasedValue;

  /// Callback for increasing the slider value.
  final VoidCallback? semanticOnIncrease;

  /// Callback for decreasing the slider value.
  final VoidCallback? semanticOnDecrease;

  // ── Private helpers ───────────────────────────────────────────────────────

  bool get _isObserveMode => observedFocusNode != null;

  @override
  State<GlassFocusRegion> createState() => _GlassFocusRegionState();
}

class _GlassFocusRegionState extends State<GlassFocusRegion> {
  // Interactive-mode only. Empty in observe mode — never accessed there.
  Map<Type, Action<Intent>> _actions = const {};

  // Observe-mode only tracking to differentiate mouse clicks from Tab traversal.
  bool _hadRecentPointerEvent = false;
  bool _suppressRing = false;

  // Tracks whether the pointer is currently inside the region so disabling and
  // re-enabling under a stationary cursor restores hover for non-focusable regions.
  bool _pointerInside = false;

  late ValueNotifier<bool> _isFocusedNotifier;
  late ValueNotifier<bool> _isHoveredNotifier;

  // null in observe mode; owned or adopted in interactive mode.
  FocusNode? _internalFocusNode;
  bool _ownsFocusNode = false;

  // Non-null only while actively listening to an observed node.
  FocusNode? _observedNode;
  bool _listeningHighlightMode = false;

  bool _ownsFocusNotifier = false;
  bool _ownsHoverNotifier = false;

  void _ensureInteractiveActions() {
    if (_actions.isNotEmpty) return;
    _actions = <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<Intent>(
        onInvoke: (Intent intent) {
          widget.onKeyboardActivate?.call();
          return null;
        },
      ),
      _AdjustIntent: CallbackAction<_AdjustIntent>(
        onInvoke: (_AdjustIntent intent) {
          _adjust(intent.direction);
          return null;
        },
      ),
    };
  }

  void _syncNotifiers({required bool initial, required bool observeMode}) {
    final extFocus = observeMode ? null : widget.isFocusedNotifier;
    if (initial) {
      if (extFocus != null) {
        _isFocusedNotifier = extFocus;
        _ownsFocusNotifier = false;
      } else {
        _isFocusedNotifier = ValueNotifier(false);
        _ownsFocusNotifier = true;
      }
    } else if (extFocus != null) {
      if (!identical(_isFocusedNotifier, extFocus)) {
        if (_ownsFocusNotifier) _isFocusedNotifier.dispose();
        _isFocusedNotifier = extFocus;
        _ownsFocusNotifier = false;
      }
    } else if (!_ownsFocusNotifier) {
      _isFocusedNotifier = ValueNotifier(false);
      _ownsFocusNotifier = true;
    }

    final extHover = observeMode ? null : widget.isHoveredNotifier;
    if (initial) {
      if (extHover != null) {
        _isHoveredNotifier = extHover;
        _ownsHoverNotifier = false;
      } else {
        _isHoveredNotifier = ValueNotifier(false);
        _ownsHoverNotifier = true;
      }
    } else if (extHover != null) {
      if (!identical(_isHoveredNotifier, extHover)) {
        if (_ownsHoverNotifier) _isHoveredNotifier.dispose();
        _isHoveredNotifier = extHover;
        _ownsHoverNotifier = false;
      }
    } else if (!_ownsHoverNotifier) {
      _isHoveredNotifier = ValueNotifier(false);
      _ownsHoverNotifier = true;
    }
  }

  void _teardownObserveMode({bool resetOwnedFocus = false}) {
    final wasObserving = _observedNode != null || _listeningHighlightMode;
    if (_observedNode != null) {
      _observedNode!.removeListener(_onObservedFocusChange);
      _observedNode = null;
    }
    if (_listeningHighlightMode) {
      FocusManager.instance.removeHighlightModeListener(_onHighlightModeChange);
      _listeningHighlightMode = false;
    }
    _hadRecentPointerEvent = false;
    _suppressRing = false;
    if (resetOwnedFocus && wasObserving && _ownsFocusNotifier) {
      _isFocusedNotifier.value = false;
    }
  }

  void _teardownInteractiveFocusNode() {
    if (_ownsFocusNode) {
      _internalFocusNode?.dispose();
    }
    _internalFocusNode = null;
    _ownsFocusNode = false;
  }

  void _configureObserveMode({required bool initial}) {
    _teardownInteractiveFocusNode();
    _pointerInside = false;
    _syncNotifiers(initial: initial, observeMode: true);
    if (!identical(_observedNode, widget.observedFocusNode)) {
      _observedNode?.removeListener(_onObservedFocusChange);
      _observedNode = widget.observedFocusNode;
      _observedNode!.addListener(_onObservedFocusChange);
      _hadRecentPointerEvent = false;
      _suppressRing = false;
      if (!initial) {
        _onObservedFocusChange();
      }
    }
    if (!_listeningHighlightMode) {
      FocusManager.instance.addHighlightModeListener(_onHighlightModeChange);
      _listeningHighlightMode = true;
    }
  }

  void _configureInteractiveMode({
    required bool initial,
    bool canRequestFocusChanged = false,
  }) {
    _teardownObserveMode(resetOwnedFocus: !initial);
    _syncNotifiers(initial: initial, observeMode: false);
    _ensureInteractiveActions();

    final extNode = widget.focusNode;
    if (extNode != null) {
      final adoptedNew = !identical(_internalFocusNode, extNode);
      if (adoptedNew) {
        _teardownInteractiveFocusNode();
        _internalFocusNode = extNode;
        _ownsFocusNode = false;
      }
      if (adoptedNew || canRequestFocusChanged) {
        _internalFocusNode!.canRequestFocus = widget.canRequestFocus;
      }
    } else if (!_ownsFocusNode || _internalFocusNode == null) {
      _internalFocusNode = FocusNode(canRequestFocus: widget.canRequestFocus);
      _ownsFocusNode = true;
    } else if (canRequestFocusChanged) {
      _internalFocusNode!.canRequestFocus = widget.canRequestFocus;
    }
  }

  @override
  void initState() {
    super.initState();

    if (widget._isObserveMode) {
      // Observe mode: listen to the external FocusNode; no FocusableActionDetector.
      // We also listen to FocusManager.highlightMode so the ring only shows for
      // keyboard-driven focus — not mouse clicks. This mirrors iOS 26 behaviour
      // where text field rings are only visible to keyboard/external-keyboard users.
      _configureObserveMode(initial: true);
      return;
    }

    // Interactive mode.
    _configureInteractiveMode(initial: true);
  }

  /// Up increases and Down decreases; Left and Right follow the reading
  /// direction, as Flutter's Slider handles them.
  void _adjust(AxisDirection direction) {
    final isRtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final increase = switch (direction) {
      AxisDirection.up => true,
      AxisDirection.down => false,
      AxisDirection.left => isRtl,
      AxisDirection.right => !isRtl,
    };
    (increase ? widget.onKeyboardIncrease : widget.onKeyboardDecrease)?.call();
  }

  bool get _adjustsWithArrows =>
      widget.onKeyboardIncrease != null || widget.onKeyboardDecrease != null;

  static const Map<ShortcutActivator, Intent> _arrowShortcuts =
      <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.arrowUp):
        _AdjustIntent(AxisDirection.up),
    SingleActivator(LogicalKeyboardKey.arrowDown):
        _AdjustIntent(AxisDirection.down),
    SingleActivator(LogicalKeyboardKey.arrowLeft):
        _AdjustIntent(AxisDirection.left),
    SingleActivator(LogicalKeyboardKey.arrowRight):
        _AdjustIntent(AxisDirection.right),
  };

  static const Map<ShortcutActivator, Intent> _directionalArrowShortcuts =
      <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.arrowLeft):
        _AdjustIntent(AxisDirection.left),
    SingleActivator(LogicalKeyboardKey.arrowRight):
        _AdjustIntent(AxisDirection.right),
  };

  /// Called by the observed [FocusNode] listener in observe mode.
  /// Only activates the ring when focus is keyboard-driven.
  void _onObservedFocusChange() {
    if (!widget._isObserveMode) return;

    final hasFocus = widget.observedFocusNode!.hasFocus;

    if (!hasFocus) {
      _suppressRing = false;
      _isFocusedNotifier.value = false;
      return;
    }

    // If focus was gained while the user is actively pressing on this widget,
    // they used a pointing device. Suppress the focus ring.
    if (_hadRecentPointerEvent) {
      _suppressRing = true;
    }

    final isKeyboard =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

    _isFocusedNotifier.value = isKeyboard && !_suppressRing;
  }

  /// Called when the global highlight mode changes (e.g. user plugs in
  /// a keyboard mid-session). Re-evaluates ring visibility immediately.
  void _onHighlightModeChange(FocusHighlightMode mode) {
    if (!mounted || !widget._isObserveMode) return;
    final isKeyboard = mode == FocusHighlightMode.traditional;
    _isFocusedNotifier.value = (widget.observedFocusNode?.hasFocus ?? false) &&
        isKeyboard &&
        !_suppressRing;
  }

  @override
  void didUpdateWidget(covariant GlassFocusRegion oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget._isObserveMode) {
      _configureObserveMode(initial: false);
      return;
    }

    _configureInteractiveMode(
      initial: false,
      canRequestFocusChanged:
          oldWidget.canRequestFocus != widget.canRequestFocus,
    );

    if (oldWidget.enabled != widget.enabled ||
        oldWidget.canRequestFocus != widget.canRequestFocus) {
      final keepHoverOnFocusable = _pointerInside &&
          widget.enabled &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
      _syncHover(
        forceReset: (oldWidget.enabled && !widget.enabled) ||
            (!oldWidget.canRequestFocus &&
                widget.canRequestFocus &&
                !keepHoverOnFocusable),
      );
    }
  }

  void _syncHover({bool forceReset = false}) {
    if (!widget.canRequestFocus) {
      _isHoveredNotifier.value = _pointerInside && widget.enabled;
    } else if (forceReset) {
      _isHoveredNotifier.value = false;
    }
  }

  @override
  void dispose() {
    _teardownObserveMode();
    _teardownInteractiveFocusNode();
    if (_ownsFocusNotifier) _isFocusedNotifier.dispose();
    if (_ownsHoverNotifier) _isHoveredNotifier.dispose();
    super.dispose();
  }

  /// Wraps [child] in a stable [Stack] whose iOS 26-style focus ring is mounted
  /// only when [isFocused] is true and [widget.shape] is non-null.
  ///
  /// Keeping the [Stack] mounted across focus transitions (rather than swapping
  /// bare [child] with a [Stack]) preserves [child]'s [Element] and any active
  /// gesture recognizers when focus highlight mode flips mid-tap — e.g., when
  /// touching a clear button right after hardware keyboard input (#684).
  /// [StackFit.passthrough] forwards tight and loose constraints identically to
  /// returning [child] directly.
  ///
  /// Shared between interactive and observe mode to eliminate duplication.
  Widget _buildRing(bool isFocused, Widget child) {
    if (widget.shape == null) return child;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        child,
        if (isFocused)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: GlassFocusRingPainter(
                  color: CupertinoColors.activeBlue.resolveFrom(context),
                  shape: widget.shape!,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// An enabled region that cannot take focus still reacts to the mouse.
  /// FocusableActionDetector only reports hover while it is enabled, which it
  /// is not here, so a MouseRegion drives the hover notifier instead.
  ///
  /// The [MouseRegion] stays mounted and active across `enabled` and
  /// `canRequestFocus` transitions so [child]'s [Element] and subtree state are
  /// never unmounted and hover recovers under a stationary cursor when
  /// re-enabled.
  Widget _withHover(Widget child) {
    return MouseRegion(
      cursor: MouseCursor.defer,
      onEnter: (_) {
        _pointerInside = true;
        _syncHover();
      },
      onExit: (_) {
        _pointerInside = false;
        _syncHover();
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    // ── Observe mode ──────────────────────────────────────────────────────────
    // No semantics wrapper, no FocusableActionDetector.
    // The wrapped CupertinoTextField handles all of that itself.
    if (widget._isObserveMode) {
      return Listener(
        onPointerDown: (_) => _hadRecentPointerEvent = true,
        onPointerUp: (_) => _hadRecentPointerEvent = false,
        onPointerCancel: (_) => _hadRecentPointerEvent = false,
        child: ValueListenableBuilder<bool>(
          valueListenable: _isFocusedNotifier,
          builder: (context, isFocused, child) => _buildRing(isFocused, child!),
          child: widget.child,
        ),
      );
    }

    // ── Interactive mode ──────────────────────────────────────────────────────
    //
    // A control must surface as exactly ONE semantics node (#381):
    //
    // - `focusable` is deliberately not set on the Semantics below. The
    //   FocusableActionDetector already contributes isFocusable/isFocused and
    //   the focus action. Declaring the flag on both makes the configurations
    //   incompatible, and the focus semantics split off into a second node:
    //   an unlabelled stop for TalkBack, or — when the child has text — a
    //   duplicate stop that VoiceOver reads a second time.
    // - When the region names itself, the child's own semantics are excluded,
    //   otherwise the now-merged node would read the label and the visible
    //   text back to back.
    final hasSemanticLabel =
        widget.semanticLabel != null && widget.semanticLabel!.isNotEmpty;
    final content =
        hasSemanticLabel ? ExcludeSemantics(child: widget.child) : widget.child;

    return Semantics(
      // container: true creates an isolated semantics boundary so that the
      // label and tap action stay on this node and are not merged into an
      // ancestor container (which would concatenate the label with unrelated
      // text, e.g. an app-bar title, and put the tap on a different node).
      container: widget.isButton ||
          widget.isLink ||
          widget.isSlider ||
          widget.checked != null ||
          widget.toggled != null ||
          hasSemanticLabel,
      button: widget.isButton && !widget.isLink && widget.checked == null,
      link: widget.isLink ? true : null,
      checked: widget.checked,
      inMutuallyExclusiveGroup:
          widget.checked != null && widget.mutuallyExclusiveChecked
              ? true
              : null,
      slider: widget.isSlider,
      // Only set `selected` when this region tracks selection state.
      // Passing `selected: false` unconditionally emits `hasSelectedState`
      // which breaks semantics checks on plain buttons (GlassButton, GlassChip).
      // However, segmented controls MUST emit `hasSelectedState` even when unselected
      // so users know it's a selectable option.
      selected: widget.tracksSelection
          ? widget.isSelected
          : (widget.isSelected ? true : null),
      toggled: widget.toggled,
      label: hasSemanticLabel ? widget.semanticLabel : null,
      identifier: widget.semanticsIdentifier,
      value: widget.semanticValue,
      increasedValue: widget.semanticIncreasedValue,
      decreasedValue: widget.semanticDecreasedValue,
      enabled: widget.enabled,
      onTap: widget.enabled ? widget.semanticOnTap : null,
      onLongPress: widget.enabled ? widget.semanticOnLongPress : null,
      onIncrease: widget.enabled ? widget.semanticOnIncrease : null,
      onDecrease: widget.enabled ? widget.semanticOnDecrease : null,
      child: _withHover(
        FocusableActionDetector(
          // FocusableActionDetector writes its own `enabled` into the focus
          // node's canRequestFocus on every build, so canRequestFocus must be
          // folded in here or it is silently overridden (a non-focusable
          // region would still take keyboard focus and expose a focus node).
          enabled: widget.enabled && widget.canRequestFocus,
          focusNode: _internalFocusNode!,
          autofocus: widget.autofocus,
          actions: _actions,
          shortcuts: !_adjustsWithArrows
              ? null
              : MediaQuery.maybeNavigationModeOf(context) ==
                      NavigationMode.directional
                  ? _directionalArrowShortcuts
                  : _arrowShortcuts,
          mouseCursor: widget.enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          onShowFocusHighlight: (v) => _isFocusedNotifier.value = v,
          onShowHoverHighlight: (isHovered) {
            if (widget.canRequestFocus) {
              _isHoveredNotifier.value = isHovered;
            }
          },
          child: ValueListenableBuilder<bool>(
            valueListenable: _isFocusedNotifier,
            builder: (context, isFocused, child) =>
                _buildRing(isFocused, child!),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// An arrow key pressed on an adjustable region.
class _AdjustIntent extends Intent {
  const _AdjustIntent(this.direction);

  final AxisDirection direction;
}

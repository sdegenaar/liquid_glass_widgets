// Lets the Escape key close a modal OverlayPortal overlay the way a barrier
// tap does. Shared by GlassMenu and GlassPopover; internal, not exported from
// liquid_glass_widgets.dart.
library;

import 'package:flutter/widgets.dart';

/// Wraps an [OverlayPortal] overlay child so that a [DismissIntent] (Escape
/// in [WidgetsApp.defaultShortcuts]) calls [onDismiss].
///
/// Routes get this from [ModalRoute]; an [OverlayPortal] overlay does not,
/// because key events go to the primary focus and the overlay child is not an
/// ancestor of it. So while [active] is true the scope takes focus, and when
/// [active] turns false (the close morph started) or the scope goes away it
/// hands focus back to the node that had it before.
///
/// Focus is left alone when it sits in an [EditableText] outside the overlay,
/// so a popover opened next to a text field never interrupts typing. Escape
/// from a text field inside the overlay still reaches [onDismiss], because
/// [EditableText] passes [DismissIntent] on to its ancestors.
///
/// A null [onDismiss] swallows Escape while [active] instead, so it does not
/// fall through to a route below an overlay that must stay open.
class OverlayEscapeScope extends StatefulWidget {
  /// Creates an Escape-key scope for an overlay child.
  const OverlayEscapeScope({
    super.key,
    required this.active,
    required this.onDismiss,
    required this.child,
  });

  /// Whether the overlay is open and should hold focus. Pass `false` while it
  /// is closing.
  final bool active;

  /// Called for Escape while [active]. Null keeps the overlay open.
  final VoidCallback? onDismiss;

  /// The overlay content.
  final Widget child;

  @override
  State<OverlayEscapeScope> createState() => _OverlayEscapeScopeState();
}

class _OverlayEscapeScopeState extends State<OverlayEscapeScope> {
  final FocusScopeNode _scopeNode = FocusScopeNode(
    debugLabel: 'OverlayEscapeScope',
  );
  FocusNode? _previousFocus;

  @override
  void initState() {
    super.initState();
    if (widget.active) _takeFocusAfterLayout();
  }

  @override
  void didUpdateWidget(OverlayEscapeScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _takeFocusAfterLayout();
    } else if (!widget.active && oldWidget.active) {
      _restoreFocus();
    }
  }

  @override
  void dispose() {
    _restoreFocus();
    _scopeNode.dispose();
    super.dispose();
  }

  void _takeFocusAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active || _scopeNode.hasFocus) return;
      final current = FocusManager.instance.primaryFocus;
      if (_isTextInput(current)) return;
      _previousFocus = current;
      _scopeNode.requestFocus();
    });
  }

  static bool _isTextInput(FocusNode? node) {
    final context = node?.context;
    if (context == null) return false;
    return context.widget is EditableText ||
        context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _restoreFocus() {
    final previous = _previousFocus;
    _previousFocus = null;
    if (!_scopeNode.hasFocus) return;
    // A scope would refocus its most recent child, which is this overlay, so
    // only a plain node is refocused directly.
    if (previous != null &&
        previous is! FocusScopeNode &&
        previous.context != null &&
        previous.canRequestFocus) {
      previous.requestFocus();
    } else {
      _scopeNode.unfocus(
        disposition: UnfocusDisposition.previouslyFocusedChild,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final onDismiss = widget.onDismiss;
    final Map<Type, Action<Intent>> actions;
    if (!widget.active) {
      actions = const <Type, Action<Intent>>{};
    } else if (onDismiss == null) {
      actions = <Type, Action<Intent>>{DismissIntent: DoNothingAction()};
    } else {
      actions = <Type, Action<Intent>>{
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) {
            onDismiss();
            return null;
          },
        ),
      };
    }
    return Actions(
      actions: actions,
      // No semantics node of its own: OverlaySemanticsHost below relies on
      // the overlay's top-level semantics structure.
      child: FocusScope(
        node: _scopeNode,
        includeSemantics: false,
        child: widget.child,
      ),
    );
  }
}

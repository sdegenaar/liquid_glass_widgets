import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// How long a finger has to rest on a control in a scroll view before the touch
/// belongs to the control. Measured on iOS 27 (`UIScrollView.delaysContentTouches`).
const Duration kScrollTouchDelay = Duration(milliseconds: 150);

/// Whether [event] may still turn into a scroll of a [Scrollable] around
/// [context], so a control must not react to the touch down itself.
///
/// False for devices that don't drag the scroll view (a mouse, by default) and
/// for scroll views that currently can't scroll.
bool delaysTouchForScroll(BuildContext context, PointerDownEvent event) {
  var scrollable = Scrollable.maybeOf(context);
  while (scrollable != null) {
    final position = scrollable.position;
    final behavior = scrollable.widget.scrollBehavior ??
        scrollable.context
            .getInheritedWidgetOfExactType<ScrollConfiguration>()
            ?.behavior ??
        const ScrollBehavior();
    if (behavior.dragDevices.contains(event.kind) &&
        position.hasContentDimensions &&
        position.hasPixels &&
        position.physics.shouldAcceptUserOffset(position)) {
      return true;
    }
    scrollable = Scrollable.maybeOf(scrollable.context);
  }
  return false;
}

/// Claims a touch for a control once the finger has rested on it for
/// [kScrollTouchDelay], after which the scroll view can no longer take it.
///
/// Ignores every touch for which [delaysTouchForScroll] is false.
class ScrollTouchDelayRecognizer extends LongPressGestureRecognizer {
  /// Creates a recognizer for the control at [context].
  ScrollTouchDelayRecognizer({required this.context, super.debugOwner})
      : super(duration: kScrollTouchDelay);

  /// The control's context, used to look up the scroll views around it.
  final BuildContext context;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      super.isPointerAllowed(event) && delaysTouchForScroll(context, event);
}

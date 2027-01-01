import 'package:flutter/widgets.dart';

/// Tells the surfaces around a control that the control has taken [pointer]
/// for a gesture of its own, so they must not follow that finger.
///
/// Surfaces that track raw pointer events don't take part in the gesture arena
/// and can't learn this from it. A control that claims a touch right on touch
/// down sends this before the surfaces around it see the event.
class PointerClaimNotification extends Notification {
  /// Creates a notification for a claimed [pointer].
  const PointerClaimNotification(this.pointer);

  /// The [PointerEvent.pointer] the control has taken.
  final int pointer;
}

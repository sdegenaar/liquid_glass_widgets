// Absorbs ScrollNotification and ScrollMetricsNotification at floating overlay
// boundaries (OverlayPortal overlays and inline edit menus) so internal
// scrollables never leak into an enclosing ScrollNotificationObserver.
// Internal, not exported from liquid_glass_widgets.dart.
library;

import 'package:flutter/widgets.dart';

/// Stops [ScrollNotification] and [ScrollMetricsNotification] dispatched inside
/// a floating overlay from bubbling into ancestor [ScrollNotificationObserver]s
/// or [NotificationListener]s on the underlying page.
///
/// An [OverlayPortal] overlay inherits its [Element] ancestry from the trigger
/// rather than the root [Overlay], so without this boundary any scrollable
/// mounted inside the overlay (such as [GlassMenu]'s list or user content in
/// [GlassPopover] or [GlassTip]) dispatches depth-0 vertical scroll
/// notifications straight into the host [GlassScaffold], overwriting
/// [GlassAppBar]'s scroll-under visibility and triggering unrelated scroll
/// observers.
class OverlayScrollNotificationBoundary extends StatelessWidget {
  /// Creates a scroll-notification boundary around [child].
  const OverlayScrollNotificationBoundary({
    super.key,
    required this.child,
  });

  /// The overlay subtree whose scroll notifications must not escape.
  final Widget child;

  static bool _absorb(Notification _) => true;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _absorb,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _absorb,
        child: child,
      ),
    );
  }
}

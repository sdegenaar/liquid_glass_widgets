import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/destination.dart';
import '../theme/wanderlust_type.dart';

/// A booked stay shown in the Trips tab.
class Trip {
  Trip({
    required this.destination,
    required this.start,
    required this.nights,
    required this.guests,
  });

  final Destination destination;
  final DateTime start;
  final int nights;
  final int guests;

  DateTime get end => start.add(Duration(days: nights));

  bool get isPast => end.isBefore(DateTime.now());
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _range(Trip t) {
  final s = t.start;
  final e = t.end;
  final sameMonth = s.month == e.month;
  return sameMonth
      ? '${_months[s.month - 1]} ${s.day}–${e.day}'
      : '${_months[s.month - 1]} ${s.day} – ${_months[e.month - 1]} ${e.day}';
}

String _countdown(Trip t) {
  final days = t.start.difference(DateTime.now()).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}

/// Upcoming and past stays as an inset-grouped list with swipe actions.
///
/// Rows are solid (like iOS Settings); the swipe platters and the inline
/// [GlassTip] are where glass appears, as on iOS 26+.
class TripsList extends StatelessWidget {
  const TripsList({
    super.key,
    required this.trips,
    required this.onOpen,
    required this.onCancel,
    required this.accent,
  });

  final List<Trip> trips;
  final void Function(Destination destination, String heroTag) onOpen;
  final ValueChanged<Trip> onCancel;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final upcoming = trips.where((t) => !t.isPast).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final past = trips.where((t) => t.isPast).toList();

    Widget section(String header, List<Trip> items) {
      return GlassGroupedSection(
        surfaceStyle: GlassSurfaceStyle.solid,
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 14),
        header: Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 2),
          child: Text(
            header,
            style: WanderlustType.eyebrow(
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
              size: 12,
            ),
          ),
        ),
        children: [for (final t in items) _tile(context, t)],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: GlassTip.inline(
            icon: const Icon(CupertinoIcons.hand_draw),
            title: 'Swipe a trip',
            message: 'Share it with your travel companions or cancel in one '
                'gesture.',
          ),
        ),
        if (upcoming.isNotEmpty) section('UPCOMING', upcoming),
        if (past.isNotEmpty) section('PAST STAYS', past),
      ],
    );
  }

  Widget _tile(BuildContext context, Trip t) {
    final d = t.destination;
    final past = t.isPast;
    final tripHeroTag = 'trip_${d.id}_${t.start.millisecondsSinceEpoch}';
    return GlassListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      leading: SizedBox(
        width: 62,
        height: 62,
        child: Hero(
          tag: tripHeroTag,
          flightShuttleBuilder: (
            flightContext,
            animation,
            direction,
            fromContext,
            toContext,
          ) {
            return AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final r = 14.0 * (1.0 - animation.value);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(r),
                  child: child,
                );
              },
              child: Image.asset(
                d.heroImage,
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            );
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              d.heroImage,
              fit: BoxFit.cover,
              cacheWidth: 200,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Color(0xFF16263B)),
            ),
          ),
        ),
      ),
      title: Text(
        d.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: WanderlustType.display(
          17,
          weight: FontWeight.w600,
          color: CupertinoColors.label.resolveFrom(context),
          height: 1.18,
          letterSpacing: -0.3,
        ),
      ),
      subtitle: Text(
        '${_range(t)} · ${t.guests} '
        '${t.guests == 1 ? 'guest' : 'guests'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: past
          ? GlassListTile.chevron
          : _CountdownPill(label: _countdown(t), accent: accent),
      onTap: () => onOpen(d, tripHeroTag),
      trailingSwipeActions: [
        GlassSwipeAction(
          icon: const Icon(CupertinoIcons.share),
          label: const Text('Share'),
          backgroundColor: CupertinoColors.systemBlue,
          onTap: () {
            HapticFeedback.selectionClick();
            GlassToast.show(
              context,
              message: 'Shared ${d.name} itinerary',
              icon: const Icon(CupertinoIcons.share, size: 17),
              type: GlassToastType.neutral,
              position: GlassToastPosition.top,
            );
          },
        ),
        GlassSwipeAction(
          icon: const Icon(CupertinoIcons.xmark_circle),
          label: Text(past ? 'Remove' : 'Cancel'),
          isDestructive: true,
          closeOnTap: false,
          onTap: () => onCancel(t),
        ),
      ],
    );
  }
}

class _CountdownPill extends StatelessWidget {
  const _CountdownPill({required this.label, required this.accent});

  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: accent,
        ),
      ),
    );
  }
}

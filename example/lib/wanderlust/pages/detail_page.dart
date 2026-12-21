import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/destination.dart';
import '../theme/wanderlust_type.dart';
import 'concierge_page.dart';
import 'trips_section.dart';

const Color _kNavy = Color(0xFF0A1929);

String _money(num v) {
  final digits = v.round().toString();
  final buf = StringBuffer('\$');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// Cinematic destination page: a full-bleed parallax hero, airy luxury hero
/// typography, segmented content (overview / amenities / reviews) and a
/// concentric floating glass reserve bar that opens a booking sheet with a
/// graphical date picker.
///
/// The page is always dark — like the Apple TV and Music detail pages — so the
/// photography stays the star regardless of the app's appearance.
class DetailPage extends StatefulWidget {
  const DetailPage({
    super.key,
    required this.destination,
    required this.isFavorite,
    required this.onFavoriteToggle,
    this.heroTag,
    this.titleHeroTag,
    this.onReserved,
    this.accent = CupertinoColors.activeBlue,
    this.initialSegment = 0,
    this.initialScroll = 0,
    this.openBooking = false,
    this.openConfirm = false,
    this.reel = false,
    this.showTip = const bool.fromEnvironment('WL_TIP', defaultValue: true),
  });

  final Destination destination;
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;

  /// Hero tag matching the exact source image that opened this detail page
  /// (top hero banner, feed card, or Trips thumbnail). When null, skips Hero
  /// flight so programmatic launches fade in cleanly.
  final String? heroTag;

  /// Coordinated Hero tag for the eyebrow + destination headline when launched
  /// from the top hero banner, keeping the text above the flying image.
  final String? titleHeroTag;
  final ValueChanged<Trip>? onReserved;
  final Color accent;
  final int initialSegment;
  final double initialScroll;

  /// Opens the booking sheet shortly after the page appears (screenshots).
  final bool openBooking;

  /// Opens the confirmation dialog shortly after the page appears.
  final bool openConfirm;

  /// Plays a scripted scroll + booking-sheet sequence (motion reel).
  final bool reel;

  /// Shows a one-time [GlassTip] pointing at the favourite button.
  final bool showTip;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late final ScrollController _scroll =
      ScrollController(initialScrollOffset: widget.initialScroll);
  final ValueNotifier<double> _offset = ValueNotifier<double>(0);

  late bool _favorite = widget.isFavorite;
  late int _segment = widget.initialSegment;
  late bool _pastHero = widget.initialScroll > 200;
  bool _tipVisible = false;
  Timer? _tipTimer;
  Timer? _confirmTimer;

  // Reservation state.
  late DateTime _checkIn = _defaultCheckIn();
  int _nights = 4;
  late int _guests = widget.destination.maxGuests.clamp(1, 2);

  static DateTime _defaultCheckIn() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(const Duration(days: 21));
  }

  Destination get _d => widget.destination;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      _offset.value = _scroll.offset;
      final past = _scroll.offset > 220;
      if (past != _pastHero) setState(() => _pastHero = past);
      if (_tipVisible && _scroll.offset > 60) {
        setState(() => _tipVisible = false);
      }
    });
    if (widget.showTip &&
        !widget.openBooking &&
        !widget.openConfirm &&
        !widget.reel) {
      _tipTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) setState(() => _tipVisible = true);
      });
    }
    if (widget.openConfirm) {
      _confirmTimer = Timer(const Duration(milliseconds: 1300), () {
        if (mounted) _showConfirmation(_d.pricePerNight * _nights * 1.12);
      });
    }
    if (widget.reel) _runReel();
    if (widget.openBooking) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (mounted) _showBookingSheet();
        });
      });
    }
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    _confirmTimer?.cancel();
    _scroll.dispose();
    _offset.dispose();
    super.dispose();
  }

  Future<void> _runReel() async {
    Future<void> pause(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));
    await pause(800);
    if (!mounted) return;
    await _scroll.animateTo(
      560,
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeInOutCubic,
    );
    await pause(250);
    if (!mounted) return;
    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOutCubic,
    );
    await pause(250);
    if (!mounted) return;
    _showBookingSheet();
    await pause(2300);
    if (!mounted) return;
    Navigator.of(context).pop(); // sheet
    await pause(700);
    if (!mounted) return;
    Navigator.of(context).pop(); // detail
  }

  void _toggleFavorite() {
    setState(() {
      _favorite = !_favorite;
      _tipVisible = false;
    });
    widget.onFavoriteToggle();
  }

  void _notify(BuildContext ctx, String message, IconData icon) {
    HapticFeedback.selectionClick();
    GlassToast.show(
      ctx,
      message: message,
      icon: Icon(icon, size: 17),
      type: GlassToastType.neutral,
      position: GlassToastPosition.top,
    );
  }

  void _messageHost() {
    Navigator.push(
      context,
      CupertinoPageRoute<void>(
        builder: (context) => ConciergePage(
          accent: widget.accent,
          hostName: _d.hostName,
          stayName: _d.name,
        ),
      ),
    );
  }

  static const _months = [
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

  String _fmt(DateTime d) => '${_months[d.month - 1]} ${d.day}';

  String get _stayLabel {
    final out = _checkIn.add(Duration(days: _nights));
    return '${_fmt(_checkIn)} – ${_fmt(out)} · '
        '$_guests ${_guests == 1 ? 'guest' : 'guests'}';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final heroHeight = media.size.height * 0.64;

    return wanderlustDarkScope(
      context,
      Builder(
        builder: (darkContext) => GlassScaffold(
          background: NavyBackdrop(accent: widget.accent),
          topEdgeFade: false,
          statusBarStyle: GlassStatusBarStyle.light,
          appBar: GlassAppBar(
            scrollController: _scroll,
            // Keep surfaceStyle constant so GlassScaffold never remounts body
            // when scrolling past the parallax hero.
            surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
            backdropBlurSigma: _pastHero ? 20.0 : 0.0,
            backdropTint: _pastHero ? null : const Color(0x00000000),
            bottomBorder: _pastHero ? null : BorderSide.none,
            leading: GlassIconButton(
              useOwnLayer: true,
              icon: const Icon(CupertinoIcons.back),
              onPressed: () => Navigator.of(darkContext).pop(),
            ),
            actions: [
              GlassPullDownButton(
                icon: const Icon(CupertinoIcons.share),
                semanticLabel: 'Share',
                menuWidth: 232,
                items: [
                  GlassMenuItem(
                    title: 'Copy Link',
                    icon: const Icon(CupertinoIcons.link),
                    onTap: () => _notify(
                      darkContext,
                      'Link copied for ${_d.name}',
                      CupertinoIcons.link,
                    ),
                  ),
                  GlassMenuItem(
                    title: 'Message a Friend',
                    icon: const Icon(CupertinoIcons.chat_bubble),
                    onTap: () => _notify(
                      darkContext,
                      'Shared ${_d.name}',
                      CupertinoIcons.chat_bubble,
                    ),
                  ),
                  const GlassMenuDivider(),
                  GlassMenuItem(
                    title: 'Add to a Trip',
                    icon: const Icon(CupertinoIcons.bag_badge_plus),
                    onTap: _showBookingSheet,
                  ),
                ],
              ),
              const SizedBox(width: 8),
              GlassTip(
                isVisible: _tipVisible,
                arrowEdge: GlassPopoverArrowEdge.top,
                icon: const Icon(CupertinoIcons.heart_fill),
                title: 'Save this stay',
                message:
                    'Keep it in Saved and we will watch the price for you.',
                onDismiss: () => setState(() => _tipVisible = false),
                child: GlassIconButton(
                  useOwnLayer: true,
                  icon: Icon(
                    _favorite
                        ? CupertinoIcons.heart_fill
                        : CupertinoIcons.heart,
                    color: _favorite
                        ? CupertinoColors.systemRed
                        : CupertinoColors.white,
                  ),
                  onPressed: _toggleFavorite,
                ),
              ),
            ],
          ),
          bottomBar: _ReserveBar(
            price: _d.pricePerNight,
            stayLabel: _stayLabel,
            accent: widget.accent,
            onReserve: _showBookingSheet,
          ),
          bottomBarHeight: 92,
          body: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: _DetailHero(
                  destination: _d,
                  heroTag: widget.heroTag,
                  titleHeroTag: widget.titleHeroTag,
                  height: heroHeight,
                  offset: _offset,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FactsRow(destination: _d),
                      const SizedBox(height: 22),
                      GlassSegmentedControl(
                        segments: const [
                          GlassSegment(label: 'Overview'),
                          GlassSegment(label: 'Amenities'),
                          GlassSegment(label: 'Reviews'),
                        ],
                        selectedIndex: _segment,
                        onSegmentSelected: (i) => setState(() => _segment = i),
                      ),
                      const SizedBox(height: 24),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: KeyedSubtree(
                          key: ValueKey<int>(_segment),
                          child: switch (_segment) {
                            0 => _Overview(destination: _d),
                            1 => _Amenities(destination: _d),
                            _ => _Reviews(destination: _d),
                          },
                        ),
                      ),
                      const SizedBox(height: 28),
                      _HostCard(
                        destination: _d,
                        accent: widget.accent,
                        onMessage: _messageHost,
                      ),
                      const SizedBox(height: 28),
                      const _GoodToKnow(),
                      SizedBox(height: media.padding.bottom + 130),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Booking
  // ---------------------------------------------------------------------------

  void _showBookingSheet() {
    GlassModalSheet.show<void>(
      context: context,
      detents: const {GlassSheetDetent.fitted},
      builder: (sheetContext) => wanderlustDarkScope(
        sheetContext,
        StatefulBuilder(
          builder: (context, setSheetState) {
            void update(VoidCallback fn) {
              setSheetState(fn);
              setState(() {});
            }

            final subtotal = _d.pricePerNight * _nights;
            final fees = subtotal * 0.12;
            final total = subtotal + fees;
            const label = CupertinoColors.white;
            const secondary = Color(0x99FFFFFF);

            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Reserve',
                              style: WanderlustType.display(26, color: label),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _d.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GlassIconButton(
                        useOwnLayer: true,
                        quality: GlassQuality.premium,
                        settings: kWanderlustDarkGlass,
                        size: 38,
                        iconSize: 16,
                        iconColor: label,
                        semanticLabel: 'Close booking',
                        icon: const Icon(CupertinoIcons.xmark),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  GlassDatePicker.graphical(
                    initialDateTime: _checkIn,
                    minimumDate: DateTime.now(),
                    tintColor: widget.accent,
                    onDateTimeChanged: (d) => update(() => _checkIn = d),
                  ),
                  const SizedBox(height: 14),
                  _stepperRow(
                    'Nights',
                    '$_nights',
                    GlassStepper(
                      value: _nights.toDouble(),
                      min: 1,
                      max: 21,
                      onChanged: (v) => update(() => _nights = v.round()),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _stepperRow(
                    'Guests',
                    '$_guests of ${_d.maxGuests}',
                    GlassStepper(
                      value: _guests.toDouble(),
                      min: 1,
                      max: _d.maxGuests.toDouble(),
                      onChanged: (v) => update(() => _guests = v.round()),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _totalRow(
                    '${_money(_d.pricePerNight)} × $_nights nights',
                    _money(subtotal),
                  ),
                  _totalRow('Taxes & fees', _money(fees)),
                  const SizedBox(height: 6),
                  _totalRow('Total', _money(total), bold: true),
                  const SizedBox(height: 18),
                  GlassButton.custom(
                    useOwnLayer: true,
                    size: GlassButtonSize.large,
                    style: GlassButtonStyle.prominent,
                    tintColor: widget.accent,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      widget.onReserved?.call(
                        Trip(
                          destination: _d,
                          start: _checkIn,
                          nights: _nights,
                          guests: _guests,
                        ),
                      );
                      _showConfirmation(total);
                    },
                    child: const Text(
                      'Confirm reservation',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _stepperRow(String title, String value, Widget stepper) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: CupertinoColors.white,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          value,
          style: const TextStyle(fontSize: 15, color: Color(0x99FFFFFF)),
        ),
        const Spacer(),
        stepper,
      ],
    );
  }

  Widget _totalRow(String title, String value, {bool bold = false}) {
    final style = TextStyle(
      fontSize: bold ? 17 : 15,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      color: bold ? CupertinoColors.white : const Color(0xB3FFFFFF),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(title, style: style),
          const Spacer(),
          Text(value, style: style),
        ],
      ),
    );
  }

  void _showConfirmation(double total) {
    GlassDialog.show<void>(
      context: context,
      title: 'Reservation confirmed',
      message: '${_d.name}\n$_stayLabel\nTotal ${_money(total)}',
      barrierColor: CupertinoColors.black.withValues(alpha: 0.5),
      actions: [
        GlassDialogAction(
          label: 'Done',
          isPrimary: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Hero
// -----------------------------------------------------------------------------

class _DetailHero extends StatelessWidget {
  const _DetailHero({
    required this.destination,
    required this.heroTag,
    required this.titleHeroTag,
    required this.height,
    required this.offset,
  });

  final Destination destination;
  final String? heroTag;
  final String? titleHeroTag;
  final double height;
  final ValueNotifier<double> offset;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      destination.heroImage,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const ColoredBox(color: _kNavy),
    );
    final headline = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          destination.location.toUpperCase(),
          style: WanderlustType.eyebrow(
            color: const Color(0xE0FFFFFF),
          ).copyWith(
            decoration: TextDecoration.none,
            shadows: const [
              Shadow(color: Color(0x80000000), blurRadius: 10),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          destination.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: WanderlustType.heroTitle(
            41,
            color: CupertinoColors.white,
          ).copyWith(
            decoration: TextDecoration.none,
            shadows: const [
              Shadow(color: Color(0x73000000), blurRadius: 20),
            ],
          ),
        ),
      ],
    );
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<double>(
            valueListenable: offset,
            builder: (context, y, child) => Transform.translate(
              offset: Offset(0, y.clamp(0, height) * 0.35),
              child: child,
            ),
            child: heroTag != null ? Hero(tag: heroTag!, child: image) : image,
          ),
          // Navy fade into the content below.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x00000000),
                  Color(0x000A1929),
                  Color(0xCC0A1929),
                  _kNavy,
                ],
                stops: [0.0, 0.22, 0.5, 0.82, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (titleHeroTag != null)
                  Hero(
                    tag: titleHeroTag!,
                    flightShuttleBuilder: (
                      flightContext,
                      animation,
                      direction,
                      fromContext,
                      toContext,
                    ) =>
                        DefaultTextStyle(
                      style: const TextStyle(decoration: TextDecoration.none),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: headline,
                      ),
                    ),
                    child: headline,
                  )
                else
                  headline,
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.star_fill,
                      size: 14,
                      color: CupertinoColors.systemOrange,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${destination.rating}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.white,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        '  ·  ${destination.reviewCount} reviews  ·  '
                        '${destination.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xCCFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Content
// -----------------------------------------------------------------------------

const Color _cardFill = Color(0x0FFFFFFF);
const Color _cardStroke = Color(0x1AFFFFFF);

BoxDecoration _cardDecoration([double radius = 22]) => BoxDecoration(
      color: _cardFill,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _cardStroke),
    );

Widget _sectionTitle(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: WanderlustType.display(24, color: CupertinoColors.white),
      ),
    );

class _FactsRow extends StatelessWidget {
  const _FactsRow({required this.destination});

  final Destination destination;

  @override
  Widget build(BuildContext context) {
    Widget fact(IconData icon, int value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: _cardDecoration(20),
            child: Column(
              children: [
                Icon(icon, size: 20, color: const Color(0xB3FFFFFF)),
                const SizedBox(height: 8),
                Text(
                  '$value',
                  style: WanderlustType.price(
                    22,
                    color: CupertinoColors.white,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0x99FFFFFF),
                  ),
                ),
              ],
            ),
          ),
        );

    return Row(
      children: [
        fact(
          CupertinoIcons.person_2,
          destination.maxGuests,
          destination.maxGuests == 1 ? 'Guest' : 'Guests',
        ),
        const SizedBox(width: 10),
        fact(
          CupertinoIcons.bed_double,
          destination.bedrooms,
          destination.bedrooms == 1 ? 'Bedroom' : 'Bedrooms',
        ),
        const SizedBox(width: 10),
        fact(
          CupertinoIcons.drop,
          destination.bathrooms,
          destination.bathrooms == 1 ? 'Bath' : 'Baths',
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.destination});

  final Destination destination;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('About this stay'),
        Text(
          destination.longDescription,
          style: const TextStyle(
            fontSize: 16,
            height: 1.6,
            color: Color(0xCCFFFFFF),
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in destination.amenities.take(4))
              _AmenityChip(label: a),
          ],
        ),
      ],
    );
  }
}

IconData _amenityIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('pool') || n.contains('ocean') || n.contains('snorkel')) {
    return CupertinoIcons.drop_fill;
  }
  if (n.contains('spa') || n.contains('onsen') || n.contains('hammam')) {
    return CupertinoIcons.sparkles;
  }
  if (n.contains('chef') || n.contains('kaiseki') || n.contains('dinner')) {
    return CupertinoIcons.flame_fill;
  }
  if (n.contains('view') || n.contains('terrace') || n.contains('deck')) {
    return CupertinoIcons.eye_fill;
  }
  if (n.contains('boat') || n.contains('transfer')) {
    return CupertinoIcons.tram_fill;
  }
  if (n.contains('concierge') || n.contains('tour') || n.contains('tea')) {
    return CupertinoIcons.bell_fill;
  }
  return CupertinoIcons.checkmark_seal_fill;
}

class _AmenityChip extends StatelessWidget {
  const _AmenityChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: _cardDecoration(14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_amenityIcon(label), size: 15, color: const Color(0xCCFFFFFF)),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: CupertinoColors.white),
          ),
        ],
      ),
    );
  }
}

class _Amenities extends StatelessWidget {
  const _Amenities({required this.destination});

  final Destination destination;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('What this place offers'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final a in destination.amenities) _AmenityChip(label: a),
          ],
        ),
      ],
    );
  }
}

class _Reviews extends StatelessWidget {
  const _Reviews({required this.destination});

  final Destination destination;

  static const _reviews = [
    (
      'Sarah J.',
      5,
      'Absolutely stunning. The views were breathtaking and the service '
          'impeccable from the moment we arrived.',
      '2 weeks ago',
    ),
    (
      'Michael C.',
      5,
      'The perfect getaway — every detail was thoughtfully considered.',
      '1 month ago',
    ),
    (
      'Emma W.',
      4,
      'Beautiful location and wonderful hosts. We would return in a heartbeat.',
      '2 months ago',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Guest reviews'),
        for (final (name, stars, text, ago) in _reviews)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Avatar(initial: name[0], size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: CupertinoColors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ago,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0x99FFFFFF),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < stars; i++)
                        const Icon(
                          CupertinoIcons.star_fill,
                          size: 13,
                          color: CupertinoColors.systemOrange,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: Color(0xCCFFFFFF),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initial, required this.size});

  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7B5CFF), Color(0xFF0A84FF)],
        ),
      ),
      child: Text(
        initial,
        style: WanderlustType.display(
          size * 0.44,
          color: CupertinoColors.white,
          height: 1.0,
        ),
      ),
    );
  }
}

class _HostCard extends StatelessWidget {
  const _HostCard({
    required this.destination,
    required this.accent,
    required this.onMessage,
  });

  final Destination destination;
  final Color accent;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(24),
      child: Row(
        children: [
          _Avatar(initial: destination.hostName[0], size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HOSTED BY',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w600,
                    color: Color(0x99FFFFFF),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  destination.hostName,
                  style: WanderlustType.display(
                    19,
                    weight: FontWeight.w600,
                    color: CupertinoColors.white,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          GlassButton.custom(
            useOwnLayer: true,
            size: GlassButtonSize.large,
            onTap: onMessage,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.chat_bubble_fill,
                    size: 15,
                    color: CupertinoColors.white,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Message',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoodToKnow extends StatelessWidget {
  const _GoodToKnow();

  @override
  Widget build(BuildContext context) {
    Widget row(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: Color(0xB3FFFFFF),
              ),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Good to know'),
        GlassGroupedSection(
          surfaceStyle: GlassSurfaceStyle.solid,
          margin: EdgeInsets.zero,
          children: [
            GlassDisclosureGroup(
              leading: const Icon(CupertinoIcons.clock),
              title: const Text('Check-in & check-out'),
              children: [
                row(
                  'Check-in from 3:00 PM, check-out by 11:00 AM. '
                  'Early arrival can be arranged with your host.',
                ),
              ],
            ),
            GlassDisclosureGroup(
              leading: const Icon(CupertinoIcons.doc_text),
              title: const Text('House rules'),
              children: [
                row(
                  'No parties or events. Quiet hours after 10:00 PM. '
                  'Pets considered on request.',
                ),
              ],
            ),
            GlassDisclosureGroup(
              leading: const Icon(CupertinoIcons.arrow_uturn_left),
              title: const Text('Cancellation'),
              children: [
                row(
                  'Free cancellation up to 14 days before arrival. '
                  'After that, the first night is non-refundable.',
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Reserve bar
// -----------------------------------------------------------------------------

class _ReserveBar extends StatelessWidget {
  const _ReserveBar({
    required this.price,
    required this.stayLabel,
    required this.accent,
    required this.onReserve,
  });

  final double price;
  final String stayLabel;
  final Color accent;
  final VoidCallback onReserve;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom > 0 ? bottom - 6 : 14),
      // Concentric geometry: R_outer (36) = R_inner (24 for 48pt large pill) + 12.
      child: GlassContainer(
        useOwnLayer: true,
        quality: GlassQuality.premium,
        settings: kWanderlustDarkGlass,
        shape: const LiquidRoundedSuperellipse(borderRadius: 36),
        padding: const EdgeInsets.fromLTRB(22, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _money(price),
                          style: WanderlustType.price(
                            24,
                            color: CupertinoColors.white,
                            height: 1.08,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          '/ night',
                          style:
                              TextStyle(fontSize: 13, color: Color(0xB3FFFFFF)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xB3FFFFFF),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GlassButton.custom(
              useOwnLayer: true,
              quality: GlassQuality.premium,
              size: GlassButtonSize.large,
              style: GlassButtonStyle.prominent,
              tintColor: accent,
              onTap: onReserve,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'Reserve',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

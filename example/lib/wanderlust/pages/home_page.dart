import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/destinations_data.dart';
import '../models/destination.dart';
import '../theme/wanderlust_type.dart';
import 'concierge_page.dart';
import 'detail_page.dart';
import 'trips_section.dart';

/// How the destination feed is laid out.
enum FeedViewMode { large, compact, grid }

/// How the destination feed is ordered.
enum FeedSort { recommended, priceLow, priceHigh, rating }

const List<GlassPaletteOption<Color>> kAccentSwatches = [
  GlassPaletteOption.color(
    value: CupertinoColors.systemBlue,
    color: CupertinoColors.systemBlue,
    semanticLabel: 'Blue',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemIndigo,
    color: CupertinoColors.systemIndigo,
    semanticLabel: 'Indigo',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemPink,
    color: CupertinoColors.systemPink,
    semanticLabel: 'Pink',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemOrange,
    color: CupertinoColors.systemOrange,
    semanticLabel: 'Orange',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemTeal,
    color: CupertinoColors.systemTeal,
    semanticLabel: 'Teal',
  ),
];

const List<GlassPaletteOption<FeedViewMode>> kViewModeOptions = [
  GlassPaletteOption.icon(
    value: FeedViewMode.large,
    icon: CupertinoIcons.rectangle_fill,
    semanticLabel: 'Large cards',
  ),
  GlassPaletteOption.icon(
    value: FeedViewMode.compact,
    icon: CupertinoIcons.rectangle_grid_1x2_fill,
    semanticLabel: 'Compact cards',
  ),
  GlassPaletteOption.icon(
    value: FeedViewMode.grid,
    icon: CupertinoIcons.square_grid_2x2_fill,
    semanticLabel: 'Grid',
  ),
];

String _formatPrice(double price) {
  final digits = price.round().toString();
  final buf = StringBuffer('\$');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// Always-dark glass scope: the hero and photo overlays stay cinematic
/// regardless of the app's appearance.
Widget _darkScope(BuildContext context, Widget child) =>
    wanderlustDarkScope(context, child);

/// The main home page: a cinematic hero pager over a scrolling collection of
/// luxury stays.
///
/// Showcases glass *over* photography: floating chrome on a full-bleed hero,
/// a concentric dark-glass booking panel with a prominent action, sleek
/// [GlassPageControl], category [GlassToggle.button] chips, a sort & view
/// [GlassPullDownButton] with an inline [GlassPalettePicker], a morphing
/// [GlassModalSheet] filter sheet and a scroll-to-minimize
/// [GlassTabBar.minimizable].
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.brightness,
    required this.accent,
    required this.onBrightnessChanged,
    required this.onAccentChanged,
    this.onExit,
    this.initialCategory,
    this.initialViewMode = FeedViewMode.grid,
    this.initialSort = FeedSort.recommended,
    this.initialTab = 0,
    this.initialOpen = '',
    this.initialHeroPage = 0,
    this.initialScroll = 0,
    this.initialDetailSegment = 0,
    this.reel = false,
    this.tabReel = false,
  });

  final Brightness brightness;
  final Color accent;
  final ValueChanged<Brightness> onBrightnessChanged;
  final ValueChanged<Color> onAccentChanged;

  /// Optional back/exit handler shown when Wanderlust is pushed from the
  /// Example Catalog (`example/lib/main.dart`). Null in standalone mode.
  final VoidCallback? onExit;

  /// Auto-opens a surface after launch (`sort`, `profile`, `filter`,
  /// `detail`, `booking`, `confirm`, `concierge`) for repeatable captures.
  final String initialOpen;
  final String? initialCategory;
  final FeedViewMode initialViewMode;
  final FeedSort initialSort;
  final int initialTab;
  final int initialHeroPage;
  final double initialScroll;
  final int initialDetailSegment;

  /// Plays a scripted tour of the app (used to record the motion reel).
  final bool reel;

  /// Plays an ultra-slow macro tour of [GlassTabBar] refraction and lifted
  /// magnifying lens drag across outline -> filled icons.
  final bool tabReel;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final ScrollController _scroll =
      ScrollController(initialScrollOffset: widget.initialScroll);
  final GlassTabBarMinimizeController _minimize = GlassTabBarMinimizeController(
    behavior: GlassBarMinimizeBehavior.onScrollDown,
  );
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<int> _reelPage = ValueNotifier<int>(0);
  final GlassMenuController _sortMenu = GlassMenuController();
  final GlassMenuController _profileMenu = GlassMenuController();
  final GlobalKey _tabBarKey = GlobalKey();
  final Set<String> _favoriteIds = {'7', '8'};
  late final List<Trip> _trips = _seedTrips();

  static List<Trip> _seedTrips() {
    Destination byId(String id) =>
        sampleDestinations.firstWhere((d) => d.id == id);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      Trip(
        destination: byId('9'),
        start: today.add(const Duration(days: 38)),
        nights: 4,
        guests: 2,
      ),
      Trip(
        destination: byId('7'),
        start: today.add(const Duration(days: 112)),
        nights: 5,
        guests: 4,
      ),
      Trip(
        destination: byId('1'),
        start: today.subtract(const Duration(days: 64)),
        nights: 3,
        guests: 2,
      ),
    ];
  }

  late int _selectedTab = widget.initialTab;
  late String? _category = widget.initialCategory;
  late FeedViewMode _viewMode = widget.initialViewMode;
  late FeedSort _sort = widget.initialSort;
  late bool _pastHero = widget.initialTab != 0 || widget.initialScroll > 500;
  double _heroHeight = 700;

  // Filter-sheet state.
  double _maxPrice = 2500;
  int _guests = 1;
  int _stayType = 0;
  bool _instantBook = false;
  final Set<String> _amenities = {};

  static const double _largeHeight = 440;
  static const double _compactHeight = 280;
  static const double _gridHeight = 270;

  @override
  void initState() {
    super.initState();
    _minimize.attach(_scroll);
    _scroll.addListener(_onScroll);
    _searchController.addListener(() => setState(() {}));
    if (widget.reel) _runReel();
    if (widget.tabReel) _runTabBarReel();
    if (widget.initialOpen.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          switch (widget.initialOpen) {
            case 'sort':
              _sortMenu.open();
            case 'profile':
              _profileMenu.open();
            case 'filter':
              _showFilterSheet(context, null);
            case 'detail' || 'booking' || 'confirm':
              _openDetail(sampleDestinations.first);
            case 'concierge':
              _openConcierge();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _reelPage.dispose();
    _scroll.removeListener(_onScroll);
    _searchController.dispose();
    _minimize.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _runReel() async {
    Future<void> pause(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));
    await pause(1000);
    if (!mounted) return;
    _reelPage.value = 1;
    await pause(1500);
    if (!mounted) return;
    _profileMenu.open();
    await pause(950);
    widget.onAccentChanged(CupertinoColors.systemPink);
    await pause(900);
    _profileMenu.close();
    await pause(550);
    if (!mounted) return;
    // Scroll slowly into the colorful photo grid so viewers see live curved-rim
    // refraction through GlassTabBar plus scroll-to-minimize collapse.
    await _scroll.animateTo(
      _heroHeight + 220,
      duration: const Duration(milliseconds: 2200),
      curve: Curves.easeInOutSine,
    );
    await pause(450);
    if (!mounted) return;
    // Slowly glide back up over the vivid cards so GlassTabBar smoothly expands
    // back open with full refraction across the floating pill, bringing the
    // Collections chip row and Sort & View trigger button cleanly into view.
    await _scroll.animateTo(
      _heroHeight + 60,
      duration: const Duration(milliseconds: 1800),
      curve: Curves.easeInOutSine,
    );
    await pause(450);
    if (!mounted) return;
    // Open the Sort & View pull-down menu while its trigger button is visibly
    // anchored in the chip row above the photo grid.
    _sortMenu.open();
    await pause(1250);
    if (!mounted) return;
    _sortMenu.close();
    await pause(450);
    if (!mounted) return;
    // Showcase smooth tab-bar lens glide across Saved -> Trips -> Explore.
    setState(() {
      _selectedTab = 1;
      _pastHero = true;
    });
    await pause(900);
    if (!mounted) return;
    setState(() {
      _selectedTab = 2;
      _pastHero = true;
    });
    await pause(1000);
    if (!mounted) return;
    setState(() {
      _selectedTab = 0;
      _pastHero = false;
    });
    await pause(500);
    if (!mounted) return;
    _openDetail(sampleDestinations.first);
  }

  Future<void> _runTabBarReel() async {
    final clock = Stopwatch()..start();
    Future<void> pause(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));

    Future<void> glidePointer(
      int pointer,
      Offset from,
      Offset to,
      int durationMs,
    ) async {
      const stepMs = 16;
      final steps = (durationMs / stepMs).round().clamp(1, 500);
      var prev = from;
      for (var i = 1; i <= steps; i++) {
        await pause(stepMs);
        if (!mounted) return;
        final t = Curves.easeInOutSine.transform(i / steps);
        final next = Offset.lerp(from, to, t)!;
        WidgetsBinding.instance.handlePointerEvent(
          PointerMoveEvent(
            timeStamp: clock.elapsed,
            pointer: pointer,
            position: next,
            delta: next - prev,
          ),
        );
        prev = next;
      }
    }

    await pause(700);
    if (!mounted || !_scroll.hasClients) return;

    // 1. Ultra-slow scroll over colorful photography so curved-rim refraction
    //    inside the full floating pill is unmistakably legible.
    await _scroll.animateTo(
      _scroll.offset + 240,
      duration: const Duration(milliseconds: 2400),
      curve: Curves.easeInOutSine,
    );
    await pause(350);
    if (!mounted || !_scroll.hasClients) return;
    await _scroll.animateTo(
      _scroll.offset - 200,
      duration: const Duration(milliseconds: 2200),
      curve: Curves.easeInOutSine,
    );
    await pause(450);
    if (!mounted) return;

    // 2. Real synthetic pointer press & ultra-slow drag across the 3 tabs
    //    (Explore -> Saved -> Trips -> Explore) so viewers see the lifted
    //    magnifying crystal lens bend the icons and morph outline -> fill.
    final renderObj = _tabBarKey.currentContext?.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return;
    final origin = renderObj.localToGlobal(Offset.zero);
    final size = renderObj.size;
    // Exact GlassTabBar.minimizable geometry: horizontalPadding=21,
    // verticalPadding=20, barHeight=62, spacing=8, trailing circle=62.
    final pillLeft = origin.dx + 21.0;
    final pillWidth = size.width - 112.0;
    final centerY = origin.dy + size.height * 0.50;
    final tab0 = Offset(pillLeft + pillWidth * 0.17, centerY);
    final tab1 = Offset(pillLeft + pillWidth * 0.50, centerY);
    final tab2 = Offset(pillLeft + pillWidth * 0.83, centerY);

    const pointer = 91;
    WidgetsBinding.instance.handlePointerEvent(
      PointerDownEvent(
        timeStamp: clock.elapsed,
        pointer: pointer,
        position: tab0,
      ),
    );
    await pause(700);
    if (!mounted) return;
    await glidePointer(pointer, tab0, tab1, 3000);
    await pause(750);
    if (!mounted) return;
    await glidePointer(pointer, tab1, tab2, 3000);
    await pause(750);
    if (!mounted) return;
    await glidePointer(pointer, tab2, tab0, 2500);
    await pause(400);
    if (!mounted) return;
    WidgetsBinding.instance.handlePointerEvent(
      PointerUpEvent(
        timeStamp: clock.elapsed,
        pointer: pointer,
        position: tab0,
      ),
    );
    await pause(700);
  }

  List<String> get _categories {
    final seen = <String>[];
    for (final d in sampleDestinations) {
      if (!seen.contains(d.category)) seen.add(d.category);
    }
    return seen;
  }

  List<Destination> get _visible {
    final query = _searchController.text.trim().toLowerCase();
    final list = sampleDestinations.where((d) {
      if (_selectedTab == 1 && !_favoriteIds.contains(d.id)) return false;
      if (_category != null && d.category != _category) return false;
      if (d.pricePerNight > _maxPrice) return false;
      if (d.maxGuests < _guests) return false;
      if (_stayType == 1 && d.bedrooms < 2) return false;
      if (_stayType == 2 && d.bedrooms > 1) return false;
      for (final a in _amenities) {
        if (!d.amenities.any((x) => x.toLowerCase().contains(a))) return false;
      }
      if (query.isNotEmpty &&
          !d.name.toLowerCase().contains(query) &&
          !d.location.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    switch (_sort) {
      case FeedSort.recommended:
        break;
      case FeedSort.priceLow:
        list.sort((a, b) => a.pricePerNight.compareTo(b.pricePerNight));
      case FeedSort.priceHigh:
        list.sort((a, b) => b.pricePerNight.compareTo(a.pricePerNight));
      case FeedSort.rating:
        list.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return list;
  }

  bool get _hasActiveFilters =>
      _maxPrice < 2500 ||
      _guests > 1 ||
      _stayType != 0 ||
      _instantBook ||
      _amenities.isNotEmpty;

  void _onScroll() {
    final past = _selectedTab != 0 || _scroll.offset > _heroHeight - 150;
    if (past != _pastHero) setState(() => _pastHero = past);
  }

  void _toggleFavorite(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_favoriteIds.add(id)) _favoriteIds.remove(id);
    });
  }

  void _openDetail(
    Destination destination, {
    String? heroTag,
    String? titleHeroTag,
  }) {
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) => DetailPage(
          destination: destination,
          heroTag: heroTag,
          titleHeroTag: titleHeroTag,
          isFavorite: _favoriteIds.contains(destination.id),
          onFavoriteToggle: () => _toggleFavorite(destination.id),
          onReserved: (trip) => setState(() => _trips.insert(0, trip)),
          accent: widget.accent,
          initialSegment: widget.initialDetailSegment,
          openBooking: widget.initialOpen == 'booking',
          openConfirm: widget.initialOpen == 'confirm',
          reel: widget.reel,
          initialScroll:
              widget.initialOpen == 'detail' ? widget.initialScroll : 0,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 360),
      ),
    );
  }

  void _confirmCancel(Trip trip) {
    final past = trip.isPast;
    GlassDialog.show<void>(
      context: context,
      title: past ? 'Remove from history?' : 'Cancel this trip?',
      message: past
          ? '${trip.destination.name} will be removed from your past stays.'
          : '${trip.destination.name} will be cancelled. Free cancellation '
              'applies up to 14 days before arrival.',
      actions: [
        GlassDialogAction(
          label: 'Keep',
          onPressed: () => Navigator.of(context).pop(),
        ),
        GlassDialogAction(
          label: past ? 'Remove' : 'Cancel Trip',
          isDestructive: true,
          onPressed: () {
            Navigator.of(context).pop();
            setState(() => _trips.remove(trip));
          },
        ),
      ],
    );
  }

  void _openConcierge() {
    Navigator.push(
      context,
      CupertinoPageRoute<void>(
        builder: (context) => ConciergePage(accent: widget.accent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final topPad = media.padding.top;
    final bottomPad = media.padding.bottom;
    _heroHeight = media.size.height * 0.9;
    final list = _visible;
    final onHero = !_pastHero;
    final chromeColor = (isDark || onHero)
        ? CupertinoColors.white
        : CupertinoColors.label.resolveFrom(context);
    final forceDarkHeroChrome = !isDark && onHero;

    return GlassScaffold(
      background:
          isDark ? NavyBackdrop(accent: widget.accent) : const IvoryBackdrop(),
      topEdgeFade: false,
      statusBarStyle: (isDark || onHero)
          ? GlassStatusBarStyle.light
          : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        scrollController: _scroll,
        // Keep surfaceStyle constant so GlassScaffold never changes body tree
        // depth (and never remounts CustomScrollView) when crossing _pastHero.
        // While over the dark hero photo, suppress the light scroll-under blur,
        // tint, and hairline so there is zero top-edge grey smear in Light Mode.
        surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
        backdropBlurSigma: onHero ? 0.0 : 20.0,
        backdropTint: onHero ? const Color(0x00000000) : null,
        bottomBorder: onHero ? BorderSide.none : null,
        leading: widget.onExit == null
            ? null
            : _buildExitButton(forceDarkHeroChrome, chromeColor),
        title: Text(
          'WANDERLUST',
          style: WanderlustType.eyebrow(color: chromeColor, size: 13.5),
        ),
        actions: [_buildProfileMenu(isDark, onHero, chromeColor)],
      ),
      bottomBar: GlassTabBar.minimizable(
        key: _tabBarKey,
        selectedIndex: _selectedTab,
        onTabSelected: (i) {
          if (widget.tabReel) return;
          setState(() {
            _selectedTab = i;
            _pastHero = i != 0;
            if (_scroll.hasClients) _scroll.jumpTo(0);
          });
        },
        minimizeController: _minimize,
        scrollController: _scroll,
        onMinimizedTabTap: _minimize.expand,
        trailingButton: GlassTabBarTrailingButton(
          icon: const Icon(CupertinoIcons.sparkles),
          label: 'Concierge',
          onTap: _openConcierge,
        ),
        tabs: const [
          GlassTab(
            label: 'Explore',
            icon: Icon(CupertinoIcons.compass),
            activeIcon: Icon(CupertinoIcons.compass_fill),
          ),
          GlassTab(
            label: 'Saved',
            icon: Icon(CupertinoIcons.heart),
            activeIcon: Icon(CupertinoIcons.heart_fill),
          ),
          GlassTab(
            label: 'Trips',
            icon: Icon(CupertinoIcons.bag),
            activeIcon: Icon(CupertinoIcons.bag_fill),
          ),
        ],
      ),
      body: GlassSwipeActionScope(
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            if (_selectedTab == 0)
              SliverToBoxAdapter(
                child: _HeroPager(
                  height: _heroHeight,
                  topPadding: topPad,
                  bottomReserve: 34,
                  accent: widget.accent,
                  featured: sampleDestinations.take(5).toList(),
                  autoPage: widget.reel ? _reelPage : null,
                  favorites: _favoriteIds,
                  initialPage: widget.initialHeroPage,
                  onOpen: (d, tag, titleTag) => _openDetail(
                    d,
                    heroTag: tag,
                    titleHeroTag: titleTag,
                  ),
                  onFavorite: _toggleFavorite,
                ),
              )
            else
              SliverToBoxAdapter(child: SizedBox(height: topPad + 70)),
            SliverToBoxAdapter(child: _buildSectionHeader(list.length)),
            if (_selectedTab != 2)
              SliverToBoxAdapter(child: _buildSearchField()),
            if (_selectedTab != 2) SliverToBoxAdapter(child: _buildChipRow()),
            if (_selectedTab == 2 && _trips.isNotEmpty)
              SliverToBoxAdapter(
                child: TripsList(
                  trips: _trips,
                  accent: widget.accent,
                  onOpen: (d, tag) => _openDetail(d, heroTag: tag),
                  onCancel: _confirmCancel,
                ),
              )
            else if (_selectedTab == 2)
              SliverToBoxAdapter(
                child: _buildEmptyState(
                  icon: CupertinoIcons.bag,
                  title: 'No trips booked yet',
                  message:
                      'Reserve a stay and it will appear here with your itinerary.',
                ),
              )
            else if (list.isEmpty)
              SliverToBoxAdapter(
                child: _buildEmptyState(
                  icon: _selectedTab == 1
                      ? CupertinoIcons.heart
                      : CupertinoIcons.search,
                  title: _selectedTab == 1
                      ? 'Nothing saved yet'
                      : 'No stays match',
                  message: _selectedTab == 1
                      ? 'Tap the heart on any stay to keep it here.'
                      : 'Try removing a filter or searching somewhere new.',
                ),
              )
            else
              _buildFeed(list),
            SliverToBoxAdapter(child: SizedBox(height: bottomPad + 150)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Header controls
  // ---------------------------------------------------------------------------

  Widget _buildExitButton(bool forceDarkHeroChrome, Color chromeColor) {
    final button = GlassIconButton(
      useOwnLayer: true,
      settings: forceDarkHeroChrome ? kWanderlustDarkGlass : null,
      icon: Icon(CupertinoIcons.back, color: chromeColor),
      semanticLabel: 'Back to Demos',
      onPressed: widget.onExit,
    );
    return forceDarkHeroChrome ? _darkScope(context, button) : button;
  }

  Widget _buildSectionHeader(int count) {
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = label.withValues(alpha: 0.6);
    final title = _selectedTab == 0
        ? 'Collections'
        : (_selectedTab == 1 ? 'Saved' : 'Trips');
    return Padding(
      padding: EdgeInsets.fromLTRB(22, _selectedTab == 0 ? 92 : 28, 22, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_selectedTab == 0)
                  Text(
                    'HANDPICKED STAYS',
                    style: WanderlustType.eyebrow(color: secondary),
                  ),
                if (_selectedTab == 0) const SizedBox(height: 6),
                Text(title, style: WanderlustType.display(34, color: label)),
              ],
            ),
          ),
          if (_selectedTab != 2)
            Text(
              count == 1 ? '1 stay' : '$count stays',
              style: TextStyle(fontSize: 14, color: secondary),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: GlassSearchBar(
        controller: _searchController,
        placeholder: 'Search destinations…',
      ),
    );
  }

  Widget _buildProfileMenu(bool isDark, bool onHero, Color chromeColor) {
    final forceDarkHeroChrome = !isDark && onHero;
    final button = GlassPullDownButton(
      controller: _profileMenu,
      icon: Icon(CupertinoIcons.person_crop_circle, color: chromeColor),
      semanticLabel: 'Appearance & Concierge',
      settings: forceDarkHeroChrome ? kWanderlustDarkGlass : null,
      menuWidth: 256,
      items: [
        GlassPalettePicker<Color>(
          title: 'Accent Colour',
          value: widget.accent,
          onChanged: widget.onAccentChanged,
          options: kAccentSwatches,
        ),
        const GlassMenuDivider(),
        GlassMenuItem(
          title: isDark ? 'Light Appearance' : 'Dark Appearance',
          icon: Icon(
            isDark ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_fill,
          ),
          onTap: () => widget.onBrightnessChanged(
            isDark ? Brightness.light : Brightness.dark,
          ),
        ),
        GlassMenuItem(
          title: 'Concierge',
          icon: const Icon(CupertinoIcons.sparkles),
          onTap: _openConcierge,
        ),
      ],
    );
    return forceDarkHeroChrome ? _darkScope(context, button) : button;
  }

  Widget _buildChipRow() {
    final categories = _categories;
    return SizedBox(
      height: 60,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 20, right: 8),
              children: [
                _chip(null, 'All', CupertinoIcons.square_grid_2x2_fill),
                for (final c in categories) _chip(c, c, _iconForCategory(c)),
              ],
            ),
          ),
          _buildSortMenu(),
          const SizedBox(width: 6),
          _buildFilterButton(),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  IconData _iconForCategory(String c) => switch (c) {
        'Beach' => CupertinoIcons.sun_max_fill,
        'Coast' => CupertinoIcons.drop_fill,
        'Mountain' => CupertinoIcons.triangle_fill,
        'Culture' => CupertinoIcons.sparkles,
        'City' => CupertinoIcons.building_2_fill,
        'Desert' => CupertinoIcons.flame_fill,
        'Jungle' => CupertinoIcons.tree,
        _ => CupertinoIcons.location_fill,
      };

  Widget _chip(String? value, String label, IconData icon) {
    final selected = _category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Center(
        child: GlassToggle.button(
          useOwnLayer: true,
          value: selected,
          semanticsInMutuallyExclusiveGroup: true,
          icon: Icon(icon, size: 15),
          label: label,
          onChanged: (_) => setState(() => _category = value),
        ),
      ),
    );
  }

  Widget _buildSortMenu() {
    Widget sortItem(FeedSort s, String title, IconData icon) {
      final active = _sort == s;
      return GlassMenuItem(
        title: title,
        icon: Icon(icon),
        trailing: active ? const Icon(CupertinoIcons.checkmark) : null,
        semanticsSelected: active,
        onTap: () => setState(() => _sort = s),
      );
    }

    return GlassPullDownButton(
      controller: _sortMenu,
      icon: const Icon(CupertinoIcons.arrow_up_arrow_down),
      semanticLabel: 'Sort & View',
      menuWidth: 264,
      items: [
        GlassPalettePicker<FeedViewMode>(
          value: _viewMode,
          onChanged: (m) => setState(() => _viewMode = m),
          options: kViewModeOptions,
        ),
        const GlassMenuDivider(),
        sortItem(FeedSort.recommended, 'Recommended', CupertinoIcons.sparkles),
        sortItem(
          FeedSort.priceLow,
          'Price: Low to High',
          CupertinoIcons.arrow_down_circle,
        ),
        sortItem(
          FeedSort.priceHigh,
          'Price: High to Low',
          CupertinoIcons.arrow_up_circle,
        ),
        sortItem(FeedSort.rating, 'Top Rated', CupertinoIcons.star_fill),
      ],
    );
  }

  Widget _buildFilterButton() {
    return GlassMorphTrigger(
      builder: (context, anchor) => GlassIconButton(
        useOwnLayer: true,
        style: _hasActiveFilters
            ? GlassButtonStyle.prominent
            : GlassButtonStyle.filled,
        icon: const Icon(CupertinoIcons.slider_horizontal_3),
        semanticLabel: 'Filters',
        onPressed: () => _showFilterSheet(context, anchor),
      ),
    );
  }

  void _showFilterSheet(BuildContext context, GlassMorphAnchor? anchor) {
    GlassModalSheet.show<void>(
      context: context,
      morphFrom: anchor,
      detents: const {GlassSheetDetent.fitted},
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback fn) {
            setSheetState(fn);
            setState(() {});
          }

          final label = CupertinoColors.label.resolveFrom(context);
          final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
          final count = _visible.length;

          Widget section(String title, Widget child, {String? trailing}) =>
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: label,
                          ),
                        ),
                        const Spacer(),
                        if (trailing != null)
                          Text(
                            trailing,
                            style: TextStyle(fontSize: 14, color: secondary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    child,
                  ],
                ),
              );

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
                            'Filters',
                            style: WanderlustType.display(26, color: label),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            count == 1
                                ? '1 stay matches'
                                : '$count stays available',
                            style: TextStyle(fontSize: 13.5, color: secondary),
                          ),
                        ],
                      ),
                    ),
                    GlassIconButton(
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      size: 38,
                      iconSize: 16,
                      iconColor: label,
                      semanticLabel: 'Close filters',
                      icon: const Icon(CupertinoIcons.xmark),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                section(
                  'Max price per night',
                  GlassSlider(
                    value: _maxPrice,
                    min: 300,
                    max: 2500,
                    onChanged: (v) => update(() => _maxPrice = v),
                  ),
                  trailing: _maxPrice >= 2500 ? 'Any' : _formatPrice(_maxPrice),
                ),
                section(
                  'Place type',
                  GlassSegmentedControl(
                    segments: const [
                      GlassSegment(label: 'Any'),
                      GlassSegment(label: 'Family'),
                      GlassSegment(label: 'Retreat'),
                    ],
                    selectedIndex: _stayType,
                    onSegmentSelected: (i) => update(() => _stayType = i),
                  ),
                ),
                section(
                  'Guests',
                  Row(
                    children: [
                      Text(
                        _guests == 1 ? '1 guest' : '$_guests guests',
                        style: TextStyle(fontSize: 16, color: label),
                      ),
                      const Spacer(),
                      GlassStepper(
                        value: _guests.toDouble(),
                        min: 1,
                        max: 10,
                        onChanged: (v) => update(() => _guests = v.round()),
                      ),
                    ],
                  ),
                ),
                section(
                  'Amenities',
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (key, name, icon) in const [
                        ('pool', 'Pool', CupertinoIcons.drop_fill),
                        ('spa', 'Spa', CupertinoIcons.sparkles),
                        ('chef', 'Chef', CupertinoIcons.flame_fill),
                        ('view', 'Views', CupertinoIcons.eye_fill),
                      ])
                        GlassToggle.button(
                          useOwnLayer: true,
                          value: _amenities.contains(key),
                          icon: Icon(icon, size: 15),
                          label: name,
                          onChanged: (on) => update(() {
                            if (on) {
                              _amenities.add(key);
                            } else {
                              _amenities.remove(key);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 22),
                  child: Row(
                    children: [
                      Text(
                        'Instant Book',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: label,
                        ),
                      ),
                      const Spacer(),
                      GlassSwitch(
                        useOwnLayer: true,
                        value: _instantBook,
                        onChanged: (v) => update(() => _instantBook = v),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: GlassButton.custom(
                        useOwnLayer: true,
                        size: GlassButtonSize.large,
                        onTap: () => update(() {
                          _maxPrice = 2500;
                          _guests = 1;
                          _stayType = 0;
                          _instantBook = false;
                          _amenities.clear();
                        }),
                        child: Text(
                          'Clear',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: label,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: GlassButton.custom(
                        useOwnLayer: true,
                        size: GlassButtonSize.large,
                        style: GlassButtonStyle.prominent,
                        onTap: () => Navigator.of(sheetContext).pop(),
                        child: Text(
                          count == 1 ? 'Show 1 stay' : 'Show $count stays',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Feed
  // ---------------------------------------------------------------------------

  Widget _buildFeed(List<Destination> list) {
    if (_viewMode == FeedViewMode.grid) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: _gridHeight,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) => _DestinationCard(
              destination: list[i],
              heroTag: 'card_${list[i].id}',
              mode: _viewMode,
              height: _gridHeight,
              isFavorite: _favoriteIds.contains(list[i].id),
              onTap: () => _openDetail(list[i], heroTag: 'card_${list[i].id}'),
              onFavorite: () => _toggleFavorite(list[i].id),
            ),
            childCount: list.length,
          ),
        ),
      );
    }
    final height =
        _viewMode == FeedViewMode.large ? _largeHeight : _compactHeight;
    final gap = _viewMode == FeedViewMode.large ? 20.0 : 16.0;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, i) => Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: _DestinationCard(
              destination: list[i],
              heroTag: 'card_${list[i].id}',
              mode: _viewMode,
              height: height,
              isFavorite: _favoriteIds.contains(list[i].id),
              onTap: () => _openDetail(list[i], heroTag: 'card_${list[i].id}'),
              onFavorite: () => _toggleFavorite(list[i].id),
            ),
          ),
          childCount: list.length,
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: GlassContainer(
        useOwnLayer: true,
        shape: const LiquidRoundedSuperellipse(borderRadius: 30),
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        child: Column(
          children: [
            Icon(icon, size: 40, color: widget.accent),
            const SizedBox(height: 14),
            Text(
              title,
              style: WanderlustType.display(
                22,
                weight: FontWeight.w600,
                color: label,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.35, color: secondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-bleed, seamlessly looping hero pager: edge-to-edge photography with
/// subtle swipe parallax, airy luxury SF Pro Display headline, stationary
/// hoisted concentric dark-glass booking panel, and a sleek compact
/// [GlassPageControl] that glides smoothly without jumping.
class _HeroPager extends StatefulWidget {
  const _HeroPager({
    required this.height,
    required this.topPadding,
    required this.bottomReserve,
    required this.accent,
    required this.featured,
    required this.favorites,
    required this.initialPage,
    this.autoPage,
    required this.onOpen,
    required this.onFavorite,
  });

  final double height;
  final double topPadding;
  final double bottomReserve;
  final Color accent;
  final List<Destination> featured;
  final Set<String> favorites;
  final int initialPage;
  final ValueListenable<int>? autoPage;
  final void Function(
    Destination destination,
    String heroTag,
    String titleHeroTag,
  ) onOpen;
  final ValueChanged<String> onFavorite;

  @override
  State<_HeroPager> createState() => _HeroPagerState();
}

class _HeroPagerState extends State<_HeroPager> {
  static const int _kLoopMultiplier = 1000;

  late final int _loopBase = widget.featured.length * _kLoopMultiplier;
  late int _virtualPage =
      _loopBase + (widget.initialPage % widget.featured.length);
  late int _targetVirtualPage = _virtualPage;
  late int _page = widget.initialPage % widget.featured.length;
  late final PageController _pages = PageController(initialPage: _virtualPage);
  bool _programmaticScroll = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    widget.autoPage?.addListener(_onAutoPage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final d in widget.featured) {
        precacheImage(AssetImage(d.heroImage), context);
      }
    }
  }

  void _onAutoPage() {
    _animateToTargetPage(widget.autoPage!.value);
  }

  Future<void> _animateToTargetPage(int targetRealPage) async {
    final count = widget.featured.length;
    if (count <= 1) return;
    final normalized = targetRealPage % count;
    // Always glide forward along the loop (including 4 -> 0 wrap) so tapping
    // GlassPageControl never whips backward across intermediate slides.
    final forwardDelta = (normalized - _page + count) % count;
    final step = forwardDelta == 0 ? 1 : forwardDelta;
    _targetVirtualPage += step;
    final destinationVirtual = _targetVirtualPage;
    setState(() => _page = destinationVirtual % count);
    _programmaticScroll = true;
    try {
      if (_pages.hasClients) {
        await _pages.animateToPage(
          destinationVirtual,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeInOutCubic,
        );
      }
    } finally {
      if (mounted && _targetVirtualPage == destinationVirtual) {
        _programmaticScroll = false;
        _virtualPage = destinationVirtual;
      }
    }
  }

  void _handlePageChanged(int virtualIndex) {
    _virtualPage = virtualIndex;
    if (_programmaticScroll) return;
    _targetVirtualPage = virtualIndex;
    final realIndex = virtualIndex % widget.featured.length;
    if (realIndex != _page) {
      setState(() => _page = realIndex);
    }
  }

  @override
  void dispose() {
    widget.autoPage?.removeListener(_onAutoPage);
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.featured[_page];
    final isFavorite = widget.favorites.contains(current.id);

    final heroBackdrop = Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pages,
          allowImplicitScrolling: true,
          onPageChanged: _handlePageChanged,
          itemBuilder: (context, i) {
            final d = widget.featured[i % widget.featured.length];
            final photo = Image.asset(
              d.heroImage,
              fit: BoxFit.cover,
              alignment: Alignment.center,
            );
            return Hero(
              tag: 'hero_banner_${d.id}_$i',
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
                    final progress = animation.value;
                    final t = 1.0 - progress;
                    final bottomBase = Color.lerp(
                      const Color(0xFF050A12),
                      const Color(0xFF0A1929),
                      progress,
                    )!;
                    return ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(40.0 * t),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Transform.scale(
                            scale: 1.0 + 0.07 * t,
                            child: child,
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  const Color(0x6B000000),
                                  const Color(0x00000000),
                                  const Color(0x00000000),
                                  bottomBase.withValues(alpha: 0.65),
                                  bottomBase.withValues(alpha: 0.90),
                                  bottomBase,
                                ],
                                stops: const [0.0, 0.2, 0.45, 0.72, 0.88, 1.0],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Image.asset(
                    d.heroImage,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                );
              },
              child: AnimatedBuilder(
                animation: _pages,
                builder: (context, child) {
                  double delta = 0.0;
                  if (_pages.hasClients && _pages.position.haveDimensions) {
                    delta = ((_pages.page ?? _virtualPage.toDouble()) - i)
                        .clamp(-1.0, 1.0);
                  }
                  return ClipRect(
                    child: Transform.translate(
                      offset: Offset(delta * 26.0, 0),
                      child: Transform.scale(scale: 1.07, child: child),
                    ),
                  );
                },
                child: photo,
              ),
            );
          },
        ),
        // Cinematic scrims: a soft top fade for the app bar and a deep
        // bottom fade that lets the glass panel and type sit on the photo.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x73000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x99050A12),
                  Color(0xE6050A12),
                  Color(0xFF050A12),
                ],
                stops: [0.0, 0.16, 0.3, 0.55, 0.82, 1.0],
              ),
            ),
          ),
        ),
      ],
    );

    final heroOverlay = Positioned(
      left: 22,
      right: 22,
      bottom: widget.bottomReserve,
      child: _darkScope(
        context,
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Editorial location, title & summary — pinned to bottomLeft so
            // 1-line vs 2-line titles grow upward and never bounce the glass
            // booking panel or page control below.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  ...previousChildren,
                  if (currentChild != null) currentChild,
                ],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: child,
              ),
              child: _HeroTitleBlock(
                key: ValueKey<String>(current.id),
                destination: current,
                titleHeroTag: 'hero_title_${current.id}_$_virtualPage',
              ),
            ),
            const SizedBox(height: 18),
            // Concentric stationary dark-glass booking panel:
            // R_outer (36) = R_inner (24 for 48pt large pill) + padding (12).
            GlassContainer(
              useOwnLayer: true,
              quality: GlassQuality.premium,
              settings: kWanderlustDarkGlass,
              shape: const LiquidRoundedSuperellipse(borderRadius: 36),
              padding: const EdgeInsets.fromLTRB(22, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          ...previousChildren,
                          if (currentChild != null) currentChild,
                        ],
                      ),
                      child: _HeroPriceBlock(
                        key: ValueKey<String>(current.id),
                        destination: current,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassIconButton(
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    settings: LiquidGlassSettings.ios27Clear,
                    buttonSize: GlassButtonSize.large,
                    style: GlassButtonStyle.clear,
                    icon: Icon(
                      isFavorite
                          ? CupertinoIcons.heart_fill
                          : CupertinoIcons.heart,
                      color: isFavorite
                          ? CupertinoColors.systemRed
                          : CupertinoColors.white,
                    ),
                    onPressed: () => widget.onFavorite(current.id),
                  ),
                  const SizedBox(width: 8),
                  GlassButton.custom(
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    size: GlassButtonSize.large,
                    style: GlassButtonStyle.prominent,
                    tintColor: widget.accent,
                    onTap: () => widget.onOpen(
                      current,
                      'hero_banner_${current.id}_$_virtualPage',
                      'hero_title_${current.id}_$_virtualPage',
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Explore',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(CupertinoIcons.arrow_right, size: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Stationary sleek iOS 27 GlassPageControl — preserves native dot
            // spring transition without ever remounting.
            Center(
              child: GlassPageControl(
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: kWanderlustDarkGlass,
                height: 30,
                dotSize: 6.5,
                spacing: 7.5,
                activeColor: CupertinoColors.white,
                inactiveColor: const Color(0x59FFFFFF),
                count: widget.featured.length,
                currentPage: _page,
                onPageChanged: _animateToTargetPage,
              ),
            ),
          ],
        ),
      ),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
      child: SizedBox(
        height: widget.height,
        child: GlassBackdropGroup.hoisted(
          backdrop: heroBackdrop,
          overlay: heroOverlay,
        ),
      ),
    );
  }
}

class _HeroTitleBlock extends StatelessWidget {
  const _HeroTitleBlock({
    super.key,
    required this.destination,
    required this.titleHeroTag,
  });

  final Destination destination;
  final String titleHeroTag;

  @override
  Widget build(BuildContext context) {
    final headline = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          destination.location.toUpperCase(),
          style:
              WanderlustType.eyebrow(color: const Color(0xE0FFFFFF)).copyWith(
            decoration: TextDecoration.none,
            shadows: const [Shadow(color: Color(0x80000000), blurRadius: 10)],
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
            shadows: const [Shadow(color: Color(0x73000000), blurRadius: 20)],
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Coordinated Title Hero: painted above the photo+scrim Hero in the
        // Overlay so the eyebrow & destination headline glide smoothly into
        // DetailPage without ever being covered by the flying image.
        Hero(
          tag: titleHeroTag,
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
        ),
        const SizedBox(height: 10),
        Text(
          destination.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15.5,
            height: 1.38,
            color: Color(0xD9FFFFFF),
            shadows: [Shadow(color: Color(0x80000000), blurRadius: 10)],
          ),
        ),
      ],
    );
  }
}

class _HeroPriceBlock extends StatelessWidget {
  const _HeroPriceBlock({super.key, required this.destination});

  final Destination destination;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                CupertinoIcons.star_fill,
                size: 12,
                color: CupertinoColors.systemOrange,
              ),
              const SizedBox(width: 4),
              Text(
                '${destination.rating} · ${destination.reviewCount} reviews',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xCCFFFFFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatPrice(destination.pricePerNight),
                style: WanderlustType.price(
                  25,
                  color: CupertinoColors.white,
                  height: 1.08,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '/ night',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xB3FFFFFF),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DestinationCard extends StatelessWidget {
  const _DestinationCard({
    required this.destination,
    required this.heroTag,
    required this.mode,
    required this.height,
    required this.isFavorite,
    required this.onTap,
    required this.onFavorite,
  });

  final Destination destination;
  final String heroTag;
  final FeedViewMode mode;
  final double height;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final grid = mode == FeedViewMode.grid;
    const primaryInk = CupertinoColors.white;
    const secondaryInk = Color(0xCCFFFFFF);

    // Photography cards always use dark translucent glass overlays + crisp
    // white typography (matching Apple Photos / Apple TV+ editorial cards) so
    // images stay luminous in both Light and Dark appearance.
    final caption = _darkScope(
      context,
      GlassContainer(
        useOwnLayer: true,
        settings: kWanderlustCardGlass,
        shape: LiquidRoundedSuperellipse(borderRadius: grid ? 20 : 26),
        padding: EdgeInsets.symmetric(
          horizontal: grid ? 12 : 16,
          vertical: grid ? 10 : 14,
        ),
        child: grid
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    destination.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: WanderlustType.display(
                      15,
                      weight: FontWeight.w600,
                      color: primaryInk,
                      height: 1.16,
                      letterSpacing: -0.25,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_formatPrice(destination.pricePerNight)} /night',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: secondaryInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        CupertinoIcons.star_fill,
                        size: 10.5,
                        color: CupertinoColors.systemOrange,
                      ),
                      const SizedBox(width: 2.5),
                      Text(
                        '${destination.rating}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: primaryInk,
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          destination.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: WanderlustType.display(
                            20,
                            weight: FontWeight.w600,
                            color: primaryInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          destination.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: secondaryInk,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              CupertinoIcons.star_fill,
                              size: 13,
                              color: CupertinoColors.systemOrange,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${destination.rating}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: primaryInk,
                              ),
                            ),
                            Text(
                              ' (${destination.reviewCount})',
                              style: const TextStyle(
                                fontSize: 13,
                                color: secondaryInk,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatPrice(destination.pricePerNight),
                        style: WanderlustType.price(22, color: primaryInk),
                      ),
                      const Text(
                        '/night',
                        style: TextStyle(fontSize: 12.5, color: secondaryInk),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );

    final cardRadius = grid ? 28.0 : 34.0;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius),
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Hero wraps the pure photograph (not glass backdrop overlays)
              // with a smoothly interpolating corner radius into DetailPage.
              Hero(
                tag: heroTag,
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
                      final progress = animation.value;
                      final r = cardRadius * (1.0 - progress);
                      final titleOpacity = Curves.easeOut.transform(
                          ((progress - 0.35) / 0.65).clamp(0.0, 1.0));
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(r),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            child!,
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x66000000)
                                        .withValues(alpha: 0.4 * progress),
                                    const Color(0x00000000),
                                    const Color(0x000A1929),
                                    const Color(0xCC0A1929)
                                        .withValues(alpha: 0.8 * progress),
                                    const Color(0xFF0A1929)
                                        .withValues(alpha: progress),
                                  ],
                                  stops: const [0.0, 0.22, 0.5, 0.82, 1.0],
                                ),
                              ),
                            ),
                            if (titleOpacity > 0.01)
                              Positioned(
                                left: 22,
                                right: 22,
                                bottom: 48,
                                child: Opacity(
                                  opacity: titleOpacity,
                                  child: DefaultTextStyle(
                                    style: const TextStyle(
                                      decoration: TextDecoration.none,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          destination.location.toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: WanderlustType.eyebrow(
                                            color: const Color(0xE0FFFFFF),
                                          ).copyWith(
                                            decoration: TextDecoration.none,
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
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                    child: Image.asset(
                      destination.heroImage,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                    ),
                  );
                },
                child: Image.asset(
                  destination.heroImage,
                  fit: BoxFit.cover,
                  cacheWidth: grid ? 480 : 960,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(
                    color: Color(0xFF4A90E2),
                    child: Center(
                      child: Icon(
                        CupertinoIcons.photo,
                        size: 60,
                        color: Color(0x80FFFFFF),
                      ),
                    ),
                  ),
                ),
              ),
              // Soft bottom photo vignette so dark glass captions blend
              // naturally into bright beaches and twilight skies alike.
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x1A000000),
                        Color(0x00000000),
                        Color(0x00000000),
                        Color(0x52050A12),
                      ],
                      stops: [0.0, 0.22, 0.56, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: grid ? 8 : 12,
                right: grid ? 8 : 12,
                child: _darkScope(
                  context,
                  GlassIconButton(
                    useOwnLayer: true,
                    settings: kWanderlustCardGlass,
                    buttonSize:
                        grid ? GlassButtonSize.small : GlassButtonSize.medium,
                    icon: Icon(
                      isFavorite
                          ? CupertinoIcons.heart_fill
                          : CupertinoIcons.heart,
                      color: isFavorite
                          ? CupertinoColors.systemRed
                          : CupertinoColors.white,
                    ),
                    onPressed: onFavorite,
                  ),
                ),
              ),
              Positioned(
                left: grid ? 8 : 12,
                right: grid ? 8 : 12,
                bottom: grid ? 8 : 12,
                child: caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

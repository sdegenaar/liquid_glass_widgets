/// Wanderlust — Flagship Luxury Travel Showcase App
///
/// Demonstrates `liquid_glass_widgets` in a complete real-world multi-tab app:
///   • Full-bleed looping editorial hero pager with subtle swipe parallax,
///     hoisted dark-glass booking bar, and compact [GlassPageControl]
///   • iOS 27 scroll-under [GlassAppBar] blur with zero hero scroll-edge smear
///   • Adaptive Light & Dark appearance + live accent colour [GlassPalettePicker]
///   • Category [GlassToggle.button] chips, sort/view [GlassPullDownButton],
///     morphing [GlassModalSheet] filter sheet & scroll-to-minimize [GlassTabBar]
///   • Cinematic [DetailPage] with [GlassTip], [GlassSegmentedControl],
///     graphical [GlassDatePicker] booking sheet, live [TripsList] with
///     [GlassSwipeActions], and Light/Dark adaptive [ConciergePage]
///
/// Run standalone:
/// ```bash
/// cd example && flutter run -t lib/wanderlust/wanderlust_demo.dart
/// ```
library;

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'pages/home_page.dart';

export 'data/destinations_data.dart';
export 'models/destination.dart';
export 'pages/concierge_page.dart';
export 'pages/detail_page.dart';
export 'pages/home_page.dart';
export 'pages/trips_section.dart';
export 'theme/wanderlust_type.dart';

// Optional launch-time overrides for repeatable Simulator captures:
//   flutter run -t lib/wanderlust/wanderlust_demo.dart --dart-define=WL_DARK=false
const bool _kDark = bool.fromEnvironment('WL_DARK', defaultValue: true);
const String _kView = String.fromEnvironment('WL_VIEW');
const String _kCategory = String.fromEnvironment('WL_CAT');
const int _kTab = int.fromEnvironment('WL_TAB');
const int _kHero = int.fromEnvironment('WL_HERO');
const int _kScroll = int.fromEnvironment('WL_SCROLL');
const String _kOpen = String.fromEnvironment('WL_OPEN');
const int _kSeg = int.fromEnvironment('WL_SEG');
const bool _kReel = bool.fromEnvironment('WL_REEL');
const bool _kTabReel = bool.fromEnvironment('WL_TAB_REEL');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();

  runApp(
    LiquidGlassWidgets.wrap(
      child: WanderlustApp(
        initialBrightness: _kDark ? Brightness.dark : Brightness.light,
      ),
    ),
  );
}

/// Standalone root application for running Wanderlust directly via
/// `flutter run -t lib/wanderlust/wanderlust_demo.dart`.
class WanderlustApp extends StatefulWidget {
  const WanderlustApp({
    super.key,
    this.initialBrightness = Brightness.dark,
    this.initialAccent = CupertinoColors.systemBlue,
    this.home,
  });

  final Brightness initialBrightness;
  final Color initialAccent;

  /// Optional override for the home screen (used by tests & capture harnesses).
  final Widget Function(
    Brightness brightness,
    Color accent,
    ValueChanged<Brightness> onBrightnessChanged,
    ValueChanged<Color> onAccentChanged,
  )? home;

  @override
  State<WanderlustApp> createState() => _WanderlustAppState();
}

class _WanderlustAppState extends State<WanderlustApp> {
  late Brightness _brightness = widget.initialBrightness;
  late Color _accent = widget.initialAccent;

  @override
  Widget build(BuildContext context) {
    void setBrightness(Brightness b) => setState(() => _brightness = b);
    void setAccent(Color c) => setState(() => _accent = c);

    return GlassTheme(
      data: GlassThemeData.ios27(brightness: _brightness),
      child: CupertinoApp(
        title: 'Wanderlust',
        debugShowCheckedModeBanner: false,
        theme: CupertinoThemeData(
          brightness: _brightness,
          primaryColor: _accent,
        ),
        home:
            widget.home?.call(_brightness, _accent, setBrightness, setAccent) ??
                HomePage(
                  brightness: _brightness,
                  accent: _accent,
                  onBrightnessChanged: setBrightness,
                  onAccentChanged: setAccent,
                  initialCategory: _kCategory.isEmpty ? null : _kCategory,
                  initialViewMode: FeedViewMode.values.firstWhere(
                    (m) => m.name == _kView,
                    orElse: () => FeedViewMode.grid,
                  ),
                  initialHeroPage: _kHero,
                  initialScroll: _kScroll.toDouble(),
                  initialTab: _kTab,
                  initialOpen: _kOpen,
                  initialDetailSegment: _kSeg,
                  reel: _kReel,
                  tabReel: _kTabReel,
                ),
      ),
    );
  }
}

/// Route-ready Wanderlust showcase widget for pushing inside the Example
/// Catalog (`example/lib/main.dart`).
///
/// Owns its local appearance and accent state while inheriting initial
/// brightness from the parent catalog and offering a clean back button to
/// return to the Demos list.
class WanderlustDemo extends StatefulWidget {
  const WanderlustDemo({
    super.key,
    this.initialBrightness,
    this.initialAccent = CupertinoColors.systemBlue,
  });

  final Brightness? initialBrightness;
  final Color initialAccent;

  @override
  State<WanderlustDemo> createState() => _WanderlustDemoState();
}

class _WanderlustDemoState extends State<WanderlustDemo> {
  Brightness? _brightness;
  late Color _accent = widget.initialAccent;

  @override
  Widget build(BuildContext context) {
    final activeBrightness = _brightness ??
        widget.initialBrightness ??
        GlassTheme.brightnessOf(context);
    final parentTheme = GlassTheme.maybeOf(context)?.data;
    final localTheme = (parentTheme ?? const GlassThemeData.ios27())
        .copyWith(brightness: activeBrightness);

    return GlassTheme(
      data: localTheme,
      child: CupertinoTheme(
        data: CupertinoThemeData(
          brightness: activeBrightness,
          primaryColor: _accent,
        ),
        child: HomePage(
          brightness: activeBrightness,
          accent: _accent,
          onBrightnessChanged: (b) => setState(() => _brightness = b),
          onAccentChanged: (c) => setState(() => _accent = c),
          onExit: Navigator.of(context).canPop()
              ? () => Navigator.of(context).pop()
              : null,
        ),
      ),
    );
  }
}

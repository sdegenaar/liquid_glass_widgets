// Frame timings of premium glass over moving content, for comparing glass
// settings with each other on a real device.
//
// Run in profile mode on a physical device (the iOS simulator only runs debug
// builds, and its timings say little about a phone GPU):
//
//   cd example
//   flutter drive --profile --no-dds --endless-trace-buffer -d <device> \
//     --driver=test_driver/perf_glass_driver.dart \
//     --target=integration_test/perf_glass_test.dart
//
// The driver writes one summary per scene and configuration to
// build/glass-perf/, including the raster thread times and, on Metal, the GPU
// time Impeller's GPUTracer records for every frame.
//
// Optional defines:
//   --dart-define=BENCH_ROUNDS=3        rounds over all configurations
//   --dart-define=BENCH_DARK=true       dark appearance (ios27Dark)
//   --dart-define=BENCH_CONFIGS=a,b     only these configurations
//   --dart-define=BENCH_SCENES=scroll   only these scenes (scroll, cards, modal, modal_sheet_drag, menu_morph)
//   --dart-define=BENCH_PAUSE_MS=0      pause between scenes (for recordings)
//   --dart-define=BENCH_OVERLAY=true    Flutter's performance overlay (recordings)
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_driver/flutter_driver.dart' as driver
    show Timeline, TimelineSummary;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _rounds = int.fromEnvironment('BENCH_ROUNDS', defaultValue: 3);
const _dark = bool.fromEnvironment('BENCH_DARK');
const _modesEnv = String.fromEnvironment('BENCH_MODES');
const _onlyConfigs = String.fromEnvironment('BENCH_CONFIGS');
const _onlyScenes = String.fromEnvironment('BENCH_SCENES');
const _pauseMs = int.fromEnvironment('BENCH_PAUSE_MS', defaultValue: 0);
const _overlay = bool.fromEnvironment('BENCH_OVERLAY');
const _noBarGroup = bool.fromEnvironment('BENCH_NO_BAR_GROUP');

bool _activeDark = _dark;

/// A glass configuration under test.
class _Config {
  const _Config(this.name, this.quality, this.settings, {this.group = false});

  final String name;
  final GlassQuality quality;
  final LiquidGlassSettings settings;

  /// Whether the glass reads the backdrop together (GlassBackdropGroup).
  final bool group;
}

LiquidGlassSettings _ios27For(bool dark) =>
    dark ? LiquidGlassSettings.ios27Dark : LiquidGlassSettings.ios27Light;

LiquidGlassSettings _ios26StyleFor(bool dark) =>
    dark ? LiquidGlassSettings.ios26Dark : LiquidGlassSettings.ios26Light;

List<_Config> _configsFor(bool dark) {
  final ios27 = _ios27For(dark);
  final ios26Style = _ios26StyleFor(dark);
  return <_Config>[
    const _Config('standard', GlassQuality.standard, LiquidGlassSettings()),
    const _Config('ios26', GlassQuality.premium, LiquidGlassSettings()),
    _Config('ios26_style', GlassQuality.premium, ios26Style),
    _Config('ios27_nofrost', GlassQuality.premium, ios27.copyWith(frost: 0)),
    _Config(
      'ios27_weight1',
      GlassQuality.premium,
      ios27.copyWith(frostWeight: 1),
    ),
    _Config('ios27', GlassQuality.premium, ios27),
    _Config(
      'ios27_legacy_face',
      GlassQuality.premium,
      ios27.copyWith(sizeAdaptive: false),
    ),
    // No blur under the frost: the ghost runs at its floor sigma.
    _Config('ios27_noblur', GlassQuality.premium, ios27.copyWith(blur: 0)),
    const _Config(
      'ios26_group',
      GlassQuality.premium,
      LiquidGlassSettings(),
      group: true,
    ),
    _Config('ios26_style_group', GlassQuality.premium, ios26Style, group: true),
    _Config('ios27_group', GlassQuality.premium, ios27, group: true),
  ]
      .where(
        (c) => _onlyConfigs.isEmpty || _onlyConfigs.split(',').contains(c.name),
      )
      .toList();
}

bool _runs(String scene, {bool optIn = false}) =>
    _onlyScenes.isEmpty ? !optIn : _onlyScenes.split(',').contains(scene);

GlassThemeSettings _themeSettings(LiquidGlassSettings s) => GlassThemeSettings(
      glassColor: s.glassColor,
      thickness: s.thickness,
      blur: s.blur,
      blurWeight: s.blurWeight,
      frost: s.frost,
      frostOpacity: s.frostOpacity,
      frostClamp: s.frostClamp,
      frostWeight: s.frostWeight,
      chromaticAberration: s.chromaticAberration,
      lightAngle: s.lightAngle,
      lightIntensity: s.lightIntensity,
      ambientStrength: s.ambientStrength,
      fresnelStrength: s.fresnelStrength,
      refractiveIndex: s.refractiveIndex,
      saturation: s.saturation,
      specularSharpness: s.specularSharpness,
      edgeAbsorption: s.edgeAbsorption,
      rimShade: s.rimShade,
      rimShadeEnds: s.rimShadeEnds,
      rimLight: s.rimLight,
      lensModel: s.lensModel,
      sizeAdaptive: s.sizeAdaptive,
    );

const _images = [
  'assets/news_images/ai_mit.jpg',
  'assets/news_images/apple_bloomberg.jpg',
  'assets/news_images/climate_reuters.jpg',
  'assets/news_images/markets_wsj.jpg',
  'assets/news_images/science_nature.jpg',
  'assets/news_images/soccer_bbc.jpg',
  'assets/news_images/spacex_verge.jpg',
];

/// The bench screen: a photo and text list scrolling under an app bar with
/// three icon buttons, a floating button and a bottom tab bar, all glass.
/// With [cards], every row of the list is itself a glass card, so glass
/// moves with the content.
class _BenchScreen extends StatelessWidget {
  const _BenchScreen({
    super.key,
    required this.config,
    required this.cards,
    this.largeCards = false,
    this.withMenu = false,
  });

  final _Config config;
  final bool cards;
  final bool largeCards;
  final bool withMenu;

  @override
  Widget build(BuildContext context) {
    final ink = _activeDark ? Colors.white : Colors.black;
    return Scaffold(
      backgroundColor:
          _activeDark ? const Color(0xFF101014) : const Color(0xFFF4F2EE),
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: SafeArea(
          bottom: false,
          child: GlassAppBar(
            groupBackdrop: !_noBarGroup,
            title: Text(config.name, style: TextStyle(color: ink)),
            actions: [
              for (final icon in const [
                CupertinoIcons.search,
                CupertinoIcons.bell,
                CupertinoIcons.add,
              ])
                GlassIconButton(
                  icon: Icon(icon, color: ink),
                  onPressed: () {},
                  useOwnLayer: true,
                ),
            ],
          ),
        ),
      ),
      body: ListView.builder(
        key: const ValueKey('bench-list'),
        padding: const EdgeInsets.fromLTRB(16, 120, 16, 140),
        itemCount: 200,
        itemBuilder: (context, i) {
          final row = Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  _images[i % _images.length],
                  width: 88,
                  height: 64,
                  fit: BoxFit.cover,
                  cacheWidth: 264,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Headline number $i with a longer title that wraps',
                      maxLines: 2,
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Source · ${i % 12 + 1} min read',
                      style: TextStyle(color: ink.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
            ],
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: largeCards
                ? GlassContainer.card(
                    useOwnLayer: true,
                    height: 172,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        row,
                        Text(
                          'Extended article deck for large platter card $i '
                          'spanning 172 pt height to exercise size-adaptive '
                          'large-surface optics.',
                          maxLines: 2,
                          style: TextStyle(
                            color: ink.withValues(alpha: 0.72),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                : cards
                    ? GlassContainer.card(
                        useOwnLayer: true,
                        padding: const EdgeInsets.all(10),
                        child: row,
                      )
                    : row,
          );
        },
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: withMenu
            ? GlassMenu(
                quality: config.quality,
                settings: config.settings,
                triggerBuilder: (context, toggleMenu) => GlassIconButton(
                  key: const ValueKey('bench-menu-trigger'),
                  icon: Icon(CupertinoIcons.ellipsis, color: ink),
                  onPressed: toggleMenu,
                  useOwnLayer: true,
                ),
                items: [
                  for (var i = 0; i < 6; i++)
                    GlassMenuItem(
                      title: 'Action ${i + 1}',
                      icon: Icon(CupertinoIcons.star, color: ink),
                      onTap: () {},
                    ),
                ],
              )
            : GlassIconButton(
                icon: Icon(CupertinoIcons.pencil, color: ink),
                onPressed: () {},
                useOwnLayer: true,
              ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: GlassTabBar.bottom(
          groupBackdrop: !_noBarGroup,
          tabs: const [
            GlassTab(icon: Icon(CupertinoIcons.house), label: 'Home'),
            GlassTab(icon: Icon(CupertinoIcons.news), label: 'News'),
            GlassTab(icon: Icon(CupertinoIcons.person), label: 'Profile'),
          ],
          selectedIndex: 0,
          onTabSelected: (_) {},
        ),
      ),
    );
  }
}

/// GlassScaffold benchmark screen exercising scoped Pass-1 frost hoisting
/// (GlassBackdropHoistSlot + shared Pass-2 glassKey) across floating chrome.
class _ScaffoldBenchScreen extends StatelessWidget {
  const _ScaffoldBenchScreen({
    super.key,
    required this.config,
    required this.groupBars,
  });

  final _Config config;
  final bool groupBars;

  @override
  Widget build(BuildContext context) {
    final ink = _activeDark ? Colors.white : Colors.black;
    return GlassScaffold(
      backgroundColor:
          _activeDark ? const Color(0xFF101014) : const Color(0xFFF4F2EE),
      edgeFade: false,
      appBar: GlassAppBar(
        groupBackdrop: groupBars,
        surfaceStyle: GlassAppBarSurfaceStyle.transparent,
        leading: GlassIconButton(
          icon: Icon(CupertinoIcons.chevron_back, color: ink),
          onPressed: () {},
          useOwnLayer: true,
        ),
        title: Text(config.name, style: TextStyle(color: ink)),
        actions: [
          for (final icon in const [
            CupertinoIcons.search,
            CupertinoIcons.bell,
            CupertinoIcons.add,
          ])
            GlassIconButton(
              icon: Icon(icon, color: ink),
              onPressed: () {},
              useOwnLayer: true,
            ),
        ],
      ),
      body: ListView.builder(
        key: const ValueKey('bench-list'),
        padding: const EdgeInsets.fromLTRB(16, 120, 16, 140),
        itemCount: 200,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  _images[i % _images.length],
                  width: 88,
                  height: 64,
                  fit: BoxFit.cover,
                  cacheWidth: 264,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Headline number $i with a longer title that wraps',
                      maxLines: 2,
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Source · ${i % 12 + 1} min read',
                      style: TextStyle(color: ink.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomBar: GlassTabBar.bottom(
        groupBackdrop: groupBars,
        tabs: const [
          GlassTab(icon: Icon(CupertinoIcons.house), label: 'Home'),
          GlassTab(icon: Icon(CupertinoIcons.news), label: 'News'),
          GlassTab(icon: Icon(CupertinoIcons.person), label: 'Profile'),
        ],
        selectedIndex: 0,
        onTabSelected: (_) {},
      ),
    );
  }
}

/// Scrolling premium glass cards hosted inside [GlassBackdropGroup.hoisted]
/// over a colorful tiled photo backdrop. Exercises moving hoisted Pass-1
/// surfaces and off-screen [ListView] `cacheExtent` behavior.
class _HoistedCardsBenchScreen extends StatelessWidget {
  const _HoistedCardsBenchScreen({
    super.key,
    required this.config,
  });

  final _Config config;

  @override
  Widget build(BuildContext context) {
    final ink = _activeDark ? Colors.white : Colors.black;
    return Scaffold(
      backgroundColor:
          _activeDark ? const Color(0xFF101014) : const Color(0xFFF4F2EE),
      body: GlassBackdropGroup.hoisted(
        backdrop: Positioned.fill(
          child: Column(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Image.asset(
                    _images[i % _images.length],
                    fit: BoxFit.cover,
                    width: double.infinity,
                    cacheWidth: 420,
                  ),
                ),
            ],
          ),
        ),
        overlay: Positioned.fill(
          child: ListView.builder(
            key: const ValueKey('bench-list'),
            padding: const EdgeInsets.fromLTRB(16, 80, 16, 100),
            itemCount: 120,
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassContainer.card(
                useOwnLayer: true,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(CupertinoIcons.sparkles, color: ink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hoisted glass card $i',
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Scrolling inside GlassBackdropGroup.hoisted',
                            style: TextStyle(
                              color: ink.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _app(
  _Config config, {
  required bool cards,
  bool largeCards = false,
  bool withMenu = false,
  bool useGlassScaffold = false,
  bool scaffoldGroupBars = true,
  bool useHoistedCards = false,
}) {
  final variant = GlassThemeVariant(
    settings: _themeSettings(config.settings),
    quality: config.quality,
  );
  final app = LiquidGlassWidgets.wrap(
    theme: GlassThemeData(light: variant, dark: variant),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: _overlay,
      theme: ThemeData(
        brightness: _activeDark ? Brightness.dark : Brightness.light,
      ),
      home: useHoistedCards
          ? _HoistedCardsBenchScreen(
              key: ValueKey('hoisted-cards-${config.name}-$_activeDark'),
              config: config,
            )
          : useGlassScaffold
              ? _ScaffoldBenchScreen(
                  key: ValueKey(
                      'scaffold-${config.name}-$scaffoldGroupBars-$_activeDark'),
                  config: config,
                  groupBars: scaffoldGroupBars,
                )
              : _BenchScreen(
                  key: ValueKey(
                      '${config.name}-$cards-$largeCards-$withMenu-$_activeDark'),
                  config: config,
                  cards: cards,
                  largeCards: largeCards,
                  withMenu: withMenu,
                ),
    ),
  );
  return config.group && !useGlassScaffold && !useHoistedCards
      ? GlassBackdropGroup(child: app)
      : app;
}

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _fling(WidgetTester tester, double dy) async {
  await tester.fling(
    find.byKey(const ValueKey('bench-list')),
    Offset(0, -dy),
    2500,
    warnIfMissed: false,
  );
  await _pumpFor(tester, const Duration(milliseconds: 1500));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Real frames from the engine: with the default policy the test drives the
  // frames itself, and those never reach the rasterizer.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('glass frame timings', (tester) async {
    // The monitor reports sustained over-budget frames as a FlutterError,
    // which fails a test; here slow frames are the measurement.
    await LiquidGlassWidgets.initialize(enablePerformanceMonitor: false);

    Future<void> scene(
      String name,
      _Config config,
      int round, {
      required bool cards,
      bool largeCards = false,
      bool withMenu = false,
      bool useGlassScaffold = false,
      bool scaffoldGroupBars = true,
      bool useHoistedCards = false,
      required Future<void> Function() action,
    }) async {
      await tester.pumpWidget(
        _app(
          config,
          cards: cards,
          largeCards: largeCards,
          withMenu: withMenu,
          useGlassScaffold: useGlassScaffold,
          scaffoldGroupBars: scaffoldGroupBars,
          useHoistedCards: useHoistedCards,
        ),
      );
      await _pumpFor(tester, const Duration(milliseconds: 1500));
      // Warm-up outside the measurement: first use of every shader and image.
      await _fling(tester, 400);
      await _fling(tester, -400);
      // Frame build (Dart), raster and GPU (Embedder) events, summarized
      // here so only the numbers travel back to the driver. Run with
      // --endless-trace-buffer: a scene is more than the ring buffer holds.
      final timeline = await binding.traceTimeline(
        action,
        streams: const ['Dart', 'Embedder'],
      );
      final summary = driver.TimelineSummary.summarize(
        driver.Timeline.fromJson(timeline.toJson()),
      ).summaryJson
        ..removeWhere((key, value) => value is List);
      final reportKey = '$name|${config.name}|$round';
      (binding.reportData ??= {})[reportKey] = summary;
      debugPrint(
        '[BENCH] $reportKey '
        'build=${(summary['average_frame_build_time_millis'] as num?)?.toStringAsFixed(2)}ms '
        'raster=${(summary['average_frame_rasterizer_time_millis'] as num?)?.toStringAsFixed(2)}ms '
        '(p90=${(summary['90th_percentile_frame_rasterizer_time_millis'] as num?)?.toStringAsFixed(2)}ms) '
        'gpu=${(summary['average_gpu_frame_time'] as num?)?.toStringAsFixed(2)}ms '
        '(p90=${(summary['90th_percentile_gpu_frame_time'] as num?)?.toStringAsFixed(2)}ms) '
        'gpu%=${(summary['average_gpu_usage'] as num?)?.toStringAsFixed(1)}% '
        'vram=${(summary['average_gpu_memory_mb'] as num?)?.toStringAsFixed(1)}MB',
      );
      if (_pauseMs > 0) {
        await _pumpFor(tester, const Duration(milliseconds: _pauseMs));
      }
    }

    final modes = _modesEnv.isEmpty
        ? <bool>[_dark]
        : _modesEnv
            .split(',')
            .map((m) => m.trim().toLowerCase() == 'dark')
            .toList();

    for (final modeDark in modes) {
      _activeDark = modeDark;
      final modeSuffix =
          _modesEnv.isEmpty ? '' : (modeDark ? '|dark' : '|light');
      final configs = _configsFor(modeDark);
      for (var round = 0; round < _rounds; round++) {
        // Rotate the order every round, so drift in device temperature doesn't
        // always land on the same configuration.
        final order = [
          ...configs.skip(round % configs.length),
          ...configs.take(round % configs.length),
        ];
        for (final config in order) {
          final taggedName = _Config(
            '${config.name}$modeSuffix',
            config.quality,
            config.settings,
            group: config.group,
          );
          if (_runs('scroll')) {
            await scene('scroll', taggedName, round, cards: false,
                action: () async {
              for (var i = 0; i < 4; i++) {
                await _fling(tester, 1400);
                await _fling(tester, -1400);
              }
            });
          }
          if (_runs('scaffold_hoist', optIn: true)) {
            await scene(
              'scaffold_hoist',
              taggedName,
              round,
              cards: false,
              useGlassScaffold: true,
              scaffoldGroupBars: true,
              action: () async {
                for (var i = 0; i < 4; i++) {
                  await _fling(tester, 1400);
                  await _fling(tester, -1400);
                }
              },
            );
          }
          if (_runs('scaffold_nogroup', optIn: true)) {
            await scene(
              'scaffold_nogroup',
              taggedName,
              round,
              cards: false,
              useGlassScaffold: true,
              scaffoldGroupBars: false,
              action: () async {
                for (var i = 0; i < 4; i++) {
                  await _fling(tester, 1400);
                  await _fling(tester, -1400);
                }
              },
            );
          }
          if (_runs('cards')) {
            await scene('cards', taggedName, round, cards: true,
                action: () async {
              for (var i = 0; i < 3; i++) {
                await _fling(tester, 1400);
                await _fling(tester, -1400);
              }
            });
          }
          if (_runs('large_cards', optIn: true)) {
            await scene(
              'large_cards',
              taggedName,
              round,
              cards: true,
              largeCards: true,
              action: () async {
                for (var i = 0; i < 3; i++) {
                  await _fling(tester, 1400);
                  await _fling(tester, -1400);
                }
              },
            );
          }
          if (_runs('hoisted_cards', optIn: true)) {
            await scene(
              'hoisted_cards',
              taggedName,
              round,
              cards: false,
              useHoistedCards: true,
              action: () async {
                for (var i = 0; i < 3; i++) {
                  await _fling(tester, 1400);
                  await _fling(tester, -1400);
                }
              },
            );
          }
          if (_runs('modal')) {
            await scene('modal', taggedName, round, cards: false,
                action: () async {
              final context = tester.element(find.byType(ListView));
              for (var i = 0; i < 3; i++) {
                GlassModalSheet.show<void>(
                  context: context,
                  settings: config.settings,
                  quality: config.quality,
                  builder: (context) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Sheet'),
                  ),
                );
                await _pumpFor(tester, const Duration(milliseconds: 1200));
                Navigator.of(context).pop();
                await _pumpFor(tester, const Duration(milliseconds: 900));
              }
            });
          }
          if (_runs('modal_sheet_drag')) {
            await scene('modal_sheet_drag', taggedName, round, cards: false,
                action: () async {
              final context = tester.element(find.byType(ListView));
              GlassModalSheet.show<void>(
                context: context,
                settings: config.settings,
                quality: config.quality,
                detents: const {
                  GlassSheetDetent.medium,
                  GlassSheetDetent.large
                },
                builder: (context) => SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Draggable Glass Sheet',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      for (var i = 0; i < 6; i++)
                        Padding(
                          key: ValueKey('sheet-row-$i'),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text('Sheet item $i'),
                        ),
                    ],
                  ),
                ),
              );
              await _pumpFor(tester, const Duration(milliseconds: 900));
              final dragTarget = find.text('Draggable Glass Sheet');
              for (var i = 0; i < 3; i++) {
                await tester.timedDrag(
                  dragTarget,
                  const Offset(0, -260),
                  const Duration(milliseconds: 450),
                  warnIfMissed: false,
                );
                await _pumpFor(tester, const Duration(milliseconds: 400));
                await tester.timedDrag(
                  dragTarget,
                  const Offset(0, 260),
                  const Duration(milliseconds: 450),
                  warnIfMissed: false,
                );
                await _pumpFor(tester, const Duration(milliseconds: 400));
              }
              Navigator.of(context).pop();
              await _pumpFor(tester, const Duration(milliseconds: 700));
            });
          }
          if (_runs('menu_morph')) {
            await scene('menu_morph', taggedName, round,
                cards: false, withMenu: true, action: () async {
              final trigger = find.byKey(const ValueKey('bench-menu-trigger'));
              for (var i = 0; i < 3; i++) {
                await tester.tap(trigger);
                await _pumpFor(tester, const Duration(milliseconds: 700));
                await tester.tap(find.text('Action 1'));
                await _pumpFor(tester, const Duration(milliseconds: 700));
              }
            });
          }
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 40)));
}

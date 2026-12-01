/// Liquid Glass Widgets — pub.dev example.
///
/// Minimal recommended iOS 27 usage with [GlassScaffold]:
/// [LiquidGlassWidgets.initialize], [LiquidGlassWidgets.wrap],
/// [GlassScaffold], [GlassAppBar], [GlassTabBar], [GlassGroupedSection],
/// [GlassSegmentedControl], [GlassSwitch], and [GlassButton].
///
///   cd example && flutter run -t example.dart

library;

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(LiquidGlassWidgets.wrap(child: const _App()));
}

class _App extends StatefulWidget {
  const _App();

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  Brightness _brightness = Brightness.light;

  void _toggle() => setState(() {
        _brightness =
            _brightness == Brightness.dark ? Brightness.light : Brightness.dark;
      });

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Liquid Glass Widgets',
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: _brightness),
      home: _HomePage(brightness: _brightness, onToggle: _toggle),
    );
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage({required this.brightness, required this.onToggle});
  final Brightness brightness;
  final VoidCallback onToggle;

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  int _tab = 0;
  int _segment = 0;
  bool _notifications = true;

  static const _tabs = [
    GlassTab(icon: Icon(CupertinoIcons.slider_horizontal_3), label: 'Controls'),
    GlassTab(icon: Icon(CupertinoIcons.layers_alt_fill), label: 'Surfaces'),
    GlassTab(icon: Icon(CupertinoIcons.sparkles), label: 'Lenses'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = widget.brightness == Brightness.dark;

    return GlassScaffold(
      background: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF0A0A2E),
                    Color(0xFF1A0A3E),
                    Color(0xFF0D1B2A),
                  ]
                : const [
                    Color(0xFFE8F0FE),
                    Color(0xFFF3E8FF),
                    Color(0xFFE8F4FD),
                  ],
          ),
        ),
      ),
      appBar: GlassAppBar(
        title: const Text('Liquid Glass'),
        actions: [
          GlassIconButton(
            onPressed: widget.onToggle,
            icon: Icon(
              isDark ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_fill,
            ),
          ),
        ],
      ),
      bottomBar: GlassTabBar.searchable(
        tabs: _tabs,
        selectedIndex: _tab,
        onTabSelected: (i) => setState(() => _tab = i),
        searchConfig: GlassSearchBarConfig(
          hintText: 'Search widgets…',
          onSearchToggle: (_) {},
          onSearchFocusChanged: (_) {},
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Scrolling content cards use GlassSurfaceStyle.solid (zero shader
            // cost) — child buttons inherit solid automatically while switches,
            // sliders, and segmented controls keep their lifted iOS 27 lenses.
            GlassContainer.card(
              surfaceStyle: GlassSurfaceStyle.solid,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'iOS 27 Liquid Glass',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'CoreAnimation-calibrated refraction, lifted lenses, and '
                    'liquid morph physics. Tap ☀/☾ to toggle Light & Dark mode.',
                    style: TextStyle(height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  GlassSegmentedControl(
                    segments: const [
                      GlassSegment(label: 'Day'),
                      GlassSegment(label: 'Week'),
                      GlassSegment(label: 'Month'),
                    ],
                    selectedIndex: _segment,
                    onSegmentSelected: (i) => setState(() => _segment = i),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      GlassButton(
                        icon: const Icon(CupertinoIcons.play_fill),
                        style: GlassButtonStyle.prominent,
                        onTap: () {},
                        label: 'Get Started',
                      ),
                      const SizedBox(width: 12),
                      GlassButton(
                        icon: const Icon(CupertinoIcons.star_fill),
                        onTap: () {},
                        label: 'Star on GitHub',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              header: const Text('WIDGET CATEGORIES'),
              children: [
                MergeSemantics(
                  child: GlassListTile(
                    leading: const Icon(CupertinoIcons.bell_fill),
                    title: const Text('Notifications'),
                    subtitle: const Text('Lifted crystal GlassSwitch lens'),
                    trailing: GlassSwitch(
                      value: _notifications,
                      onChanged: (v) => setState(() => _notifications = v),
                    ),
                  ),
                ),
                const GlassListTile(
                  leading: Icon(CupertinoIcons.square_grid_2x2_fill),
                  title: Text('Containers'),
                  subtitle: Text(
                      'GlassGroupedSection · GlassContainer · GlassListTile'),
                ),
                const GlassListTile(
                  leading: Icon(CupertinoIcons.hand_point_left_fill),
                  title: Text('Interactive'),
                  subtitle: Text(
                      'GlassButton · GlassToggle.button · GlassSwitch · GlassSlider'),
                ),
                const GlassListTile(
                  leading: Icon(CupertinoIcons.layers_alt_fill),
                  title: Text('Surfaces'),
                  subtitle: Text('GlassTabBar · GlassAppBar · GlassToolbar'),
                ),
                const GlassListTile(
                  leading: Icon(CupertinoIcons.rectangle_stack_fill),
                  title: Text('Overlays'),
                  subtitle: Text(
                      'GlassModalSheet · GlassMenu · GlassDialog · GlassToast'),
                ),
                const GlassListTile(
                  leading: Icon(CupertinoIcons.textformat),
                  title: Text('Input & Pickers'),
                  subtitle:
                      Text('GlassTextField · GlassSearchBar · GlassDatePicker'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

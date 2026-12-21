/// Liquid Glass Widgets — pub.dev example.
///
/// Minimal zero-boilerplate iOS 27 usage featuring [GlassScaffold],
/// [GlassAppBar], [GlassTabBar.searchable], [GlassContainer.card],
/// [GlassGroupedSection], [GlassSwitch], [GlassSlider],
/// [GlassSegmentedControl], [GlassColorWell], [GlassPalettePicker],
/// [GlassTip], and droplet-morphed [GlassModalSheet].
///
///   cd example && flutter run -t example.dart

library;

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  // Shaders lazily compile on first mount. For zero first-frame transition on
  // iOS/macOS, optionally await LiquidGlassWidgets.initialize() before runApp.
  runApp(LiquidGlassWidgets.wrap(child: const _ExampleApp()));
}

class _ExampleApp extends StatefulWidget {
  const _ExampleApp();

  @override
  State<_ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<_ExampleApp> {
  Brightness _brightness = Brightness.dark;
  Color _accent = CupertinoColors.systemBlue;

  void _toggleBrightness() => setState(() {
        _brightness =
            _brightness == Brightness.dark ? Brightness.light : Brightness.dark;
      });

  @override
  Widget build(BuildContext context) {
    return GlassTheme(
      data: GlassThemeData.ios27(brightness: _brightness),
      child: CupertinoApp(
        title: 'Liquid Glass Widgets',
        debugShowCheckedModeBanner: false,
        theme: CupertinoThemeData(
          brightness: _brightness,
          primaryColor: _accent,
        ),
        home: _HomePage(
          brightness: _brightness,
          accent: _accent,
          onAccentChanged: (c) => setState(() => _accent = c),
          onToggleBrightness: _toggleBrightness,
        ),
      ),
    );
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage({
    required this.brightness,
    required this.accent,
    required this.onAccentChanged,
    required this.onToggleBrightness,
  });

  final Brightness brightness;
  final Color accent;
  final ValueChanged<Color> onAccentChanged;
  final VoidCallback onToggleBrightness;

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  int _tab = 0;
  int _range = 0;
  bool _notifications = true;
  double _intensity = 0.68;
  bool _showTip = true;

  static const _tabs = [
    GlassTab(icon: Icon(CupertinoIcons.compass_fill), label: 'Explore'),
    GlassTab(icon: Icon(CupertinoIcons.sparkles), label: 'Studio'),
    GlassTab(icon: Icon(CupertinoIcons.slider_horizontal_3), label: 'Controls'),
  ];

  static const _swatches = [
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
                    Color(0xFF061529),
                    Color(0xFF0D2B45),
                    Color(0xFF1B1438),
                  ]
                : const [
                    Color(0xFFD8EEFF),
                    Color(0xFFEBE4FF),
                    Color(0xFFFFEFE2),
                  ],
          ),
        ),
      ),
      appBar: GlassAppBar(
        title: const Text('iOS 27 Liquid Glass'),
        actions: [
          GlassColorWell(
            color: widget.accent,
            popoverBuilder: (context, close) => Padding(
              padding: const EdgeInsets.all(12),
              child: GlassPalettePicker<Color>(
                title: 'Accent',
                style: GlassPaletteStyle.palette,
                value: widget.accent,
                onChanged: (c) {
                  widget.onAccentChanged(c);
                  close();
                },
                options: _swatches,
              ),
            ),
          ),
          GlassIconButton(
            onPressed: widget.onToggleBrightness,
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
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          GlassTip.inline(
            isVisible: _showTip,
            icon: Icon(CupertinoIcons.sparkles, color: widget.accent),
            title: 'Zero-Boilerplate Liquid Glass',
            message:
                'Tap the colour ring above to live-tint every glass control, or press any switch/slider to lift its crystal lens.',
            onDismiss: () => setState(() => _showTip = false),
          ),
          if (_showTip) const SizedBox(height: 16),

          // Scrolling content cards use GlassSurfaceStyle.solid (zero shader
          // cost) while switches, sliders, and segmented controls keep their
          // lifted iOS 27 optical lenses.
          GlassGroupedSection(
            surfaceStyle: GlassSurfaceStyle.solid,
            margin: EdgeInsets.zero,
            header: const Text('INTERACTIVE LENSES'),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'Day'),
                    GlassSegment(label: 'Week'),
                    GlassSegment(label: 'Month'),
                  ],
                  selectedIndex: _range,
                  onSegmentSelected: (i) => setState(() => _range = i),
                ),
              ),
              MergeSemantics(
                child: GlassListTile(
                  leading: Icon(CupertinoIcons.bell_fill, color: widget.accent),
                  title: const Text('Notifications'),
                  subtitle: const Text('Lifted crystal GlassSwitch lens'),
                  trailing: GlassSwitch(
                    value: _notifications,
                    onChanged: (v) => setState(() => _notifications = v),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: GlassSlider(
                  value: _intensity,
                  activeColor: widget.accent,
                  onChanged: (v) => setState(() => _intensity = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GlassMorphTrigger(
            builder: (context, anchor) => GlassButton.custom(
              useOwnLayer: true,
              size: GlassButtonSize.large,
              style: GlassButtonStyle.prominent,
              tintColor: widget.accent,
              onTap: () => GlassModalSheet.show<void>(
                context: context,
                morphFrom: anchor,
                detents: const {GlassSheetDetent.fitted},
                builder: (sheetCtx) => Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Liquid Morph Sheet',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Droplet-morphed straight from the button with iOS 27 spring physics.',
                      ),
                      const SizedBox(height: 18),
                      GlassButton.custom(
                        size: GlassButtonSize.large,
                        style: GlassButtonStyle.prominent,
                        tintColor: widget.accent,
                        onTap: () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('Open Morph Sheet'),
            ),
          ),
        ],
      ),
    );
  }
}

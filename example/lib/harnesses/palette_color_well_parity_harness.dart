import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Live iOS 27.0 Impeller visual parity harness mirroring `PaletteProbe.swift`:
/// - Row of 4 `GlassColorWell`s (opaque blue, 45% alpha pink, green, white)
/// - Grouped solid row with trailing bare `GlassColorWell`
/// - Auto-opened `GlassMenu` containing `Tag Color` (5 colour swatches),
///   `Alignment` (4 SF-Symbol-equivalent icons), and standard menu actions.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      child: const _PaletteParityApp(),
    ),
  );
}

class _PaletteParityApp extends StatelessWidget {
  const _PaletteParityApp();

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: brightness),
      home: const _PaletteParityScreen(),
    );
  }
}

class _PaletteParityScreen extends StatefulWidget {
  const _PaletteParityScreen();

  @override
  State<_PaletteParityScreen> createState() => _PaletteParityScreenState();
}

const _kQaMode = String.fromEnvironment('QA_MODE', defaultValue: 'menu');

class _PaletteParityScreenState extends State<_PaletteParityScreen> {
  final _menuController = GlassMenuController();
  final _popoverController = GlassPopoverController();
  Color _selectedColor = CupertinoColors.systemOrange;
  String _selectedAlignment = 'left';

  static const _colors = <GlassPaletteOption<Color>>[
    GlassPaletteOption.color(
      value: CupertinoColors.systemRed,
      color: CupertinoColors.systemRed,
      semanticLabel: 'Red',
    ),
    GlassPaletteOption.color(
      value: CupertinoColors.systemOrange,
      color: CupertinoColors.systemOrange,
      semanticLabel: 'Orange',
    ),
    GlassPaletteOption.color(
      value: CupertinoColors.systemYellow,
      color: CupertinoColors.systemYellow,
      semanticLabel: 'Yellow',
    ),
    GlassPaletteOption.color(
      value: CupertinoColors.systemGreen,
      color: CupertinoColors.systemGreen,
      semanticLabel: 'Green',
    ),
    GlassPaletteOption.color(
      value: CupertinoColors.systemBlue,
      color: CupertinoColors.systemBlue,
      semanticLabel: 'Blue',
    ),
  ];

  static const _icons = <GlassPaletteOption<String>>[
    GlassPaletteOption.icon(
      value: 'left',
      icon: CupertinoIcons.text_alignleft,
      semanticLabel: 'Left',
    ),
    GlassPaletteOption.icon(
      value: 'center',
      icon: CupertinoIcons.text_aligncenter,
      semanticLabel: 'Center',
    ),
    GlassPaletteOption.icon(
      value: 'right',
      icon: CupertinoIcons.text_alignright,
      semanticLabel: 'Right',
    ),
    GlassPaletteOption.icon(
      value: 'justify',
      icon: CupertinoIcons.text_justify,
      semanticLabel: 'Justify',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        if (_kQaMode == 'popover') {
          _popoverController.open();
        } else {
          _menuController.open();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            CupertinoColors.systemBlue,
            CupertinoColors.systemIndigo,
            CupertinoColors.systemPink,
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            // 1. Standalone circular GlassColorWell triggers
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GlassColorWell(
                  color: CupertinoColors.systemBlue,
                  onPressed: () {},
                ),
                const SizedBox(width: 14),
                GlassColorWell(
                  color: CupertinoColors.systemPink.withValues(alpha: 0.45),
                  supportsAlpha: true,
                  onPressed: () {},
                ),
                const SizedBox(width: 14),
                GlassColorWell(
                  color: CupertinoColors.systemGreen,
                  onPressed: () {},
                ),
                const SizedBox(width: 14),
                GlassColorWell(
                  color: CupertinoColors.white,
                  onPressed: () {},
                ),
              ],
            ),
            const SizedBox(height: 20),
            // 2. Solid grouped row with inherited bare 28 pt GlassColorWell
            SizedBox(
              width: 320,
              child: InheritedGlassSurfaceStyle(
                surfaceStyle: GlassSurfaceStyle.solid,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: isDark
                        ? const Color(0xCC1C1C1E)
                        : const Color(0xDDF2F2F7),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Accent Color',
                          style: TextStyle(
                            fontSize: 17,
                            color: isDark
                                ? CupertinoColors.white
                                : CupertinoColors.black,
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const Spacer(),
                        GlassColorWell(
                          color: _selectedColor,
                          popoverController: _popoverController,
                          arrowEdge: GlassPopoverArrowEdge.top,
                          popoverWidth: 260,
                          popoverBuilder: (context, close) => Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                            child: GlassPalettePicker<Color>(
                              title: 'Accent Color',
                              style: GlassPaletteStyle.palette,
                              wrap: true,
                              crossAxisCount: 5,
                              value: _selectedColor,
                              onChanged: (c) {
                                setState(() => _selectedColor = c);
                                close();
                              },
                              options: const [
                                ..._colors,
                                GlassPaletteOption.color(
                                  value: CupertinoColors.systemTeal,
                                  color: CupertinoColors.systemTeal,
                                  semanticLabel: 'Teal',
                                ),
                                GlassPaletteOption.color(
                                  value: CupertinoColors.systemIndigo,
                                  color: CupertinoColors.systemIndigo,
                                  semanticLabel: 'Indigo',
                                ),
                                GlassPaletteOption.color(
                                  value: CupertinoColors.systemPurple,
                                  color: CupertinoColors.systemPurple,
                                  semanticLabel: 'Purple',
                                ),
                                GlassPaletteOption.color(
                                  value: CupertinoColors.systemPink,
                                  color: CupertinoColors.systemPink,
                                  semanticLabel: 'Pink',
                                ),
                                GlassPaletteOption.color(
                                  value: CupertinoColors.white,
                                  color: CupertinoColors.white,
                                  semanticLabel: 'White',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            // 3. GlassMenu with colour & icon GlassPalettePickers
            GlassMenu(
              controller: _menuController,
              triggerBuilder: (context, toggle) => GlassButton.custom(
                onTap: toggle,
                width: 160,
                height: 36,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      CupertinoIcons.paintbrush_fill,
                      size: 16,
                      color: isDark
                          ? CupertinoColors.white
                          : CupertinoColors.black,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Palette Menu',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                        color: isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
              items: [
                GlassPalettePicker<Color>(
                  title: 'Tag Color',
                  value: _selectedColor,
                  onChanged: (c) => setState(() => _selectedColor = c),
                  options: _colors,
                ),
                GlassPalettePicker<String>(
                  title: 'Alignment',
                  value: _selectedAlignment,
                  onChanged: (a) => setState(() => _selectedAlignment = a),
                  options: _icons,
                ),
                GlassMenuItem(
                  title: 'Rename',
                  icon: const Icon(CupertinoIcons.pencil),
                  onTap: () {},
                ),
                GlassMenuItem(
                  title: 'Duplicate',
                  icon: const Icon(CupertinoIcons.plus_square_on_square),
                  onTap: () {},
                ),
                GlassMenuItem(
                  title: 'Delete',
                  icon: const Icon(CupertinoIcons.trash),
                  isDestructive: true,
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

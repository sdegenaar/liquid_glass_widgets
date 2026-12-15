import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const bool _kStartDark = bool.fromEnvironment('DARK');
const String _kMode = String.fromEnvironment('MODE', defaultValue: 'popover');

/// Live iOS 27.0 TipKit parity harness for [GlassTip] and [GlassTip.inline].
///
/// Matches the native SwiftUI TipKit calibration scene (`.popoverTip` with
/// `.tipBackgroundInteraction(.enabled)` and inline `TipView`).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: false,
      child: const GlassTipParityApp(),
    ),
  );
}

/// Root widget for the TipKit parity harness.
class GlassTipParityApp extends StatefulWidget {
  /// Creates the harness root.
  const GlassTipParityApp({super.key});

  @override
  State<GlassTipParityApp> createState() => _GlassTipParityAppState();
}

class _GlassTipParityAppState extends State<GlassTipParityApp> {
  bool _dark = _kStartDark;
  bool _showPopoverTip = true;
  bool _showInlineTip = true;
  bool _showInlineArrowTip = true;

  @override
  Widget build(BuildContext context) {
    final brightness = _dark ? Brightness.dark : Brightness.light;
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: brightness),
      home: GlassTheme(
        data: const GlassThemeData.ios27(),
        child: CupertinoPageScaffold(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _dark
                        ? const [
                            Color(0xFF1F4B8F),
                            Color(0xFF5A2575),
                            Color(0xFF7A4420),
                          ]
                        : const [
                            Color(0xFF8AB8FF),
                            Color(0xFFC596F0),
                            Color(0xFFF6C79F),
                          ],
                  ),
                ),
              ),
              if (_kMode == 'popover')
                Center(
                  child: GlassTip(
                    isVisible: _showPopoverTip,
                    arrowEdge: GlassPopoverArrowEdge.bottom,
                    icon: const Icon(CupertinoIcons.star_fill),
                    title: 'Tap to Favorite',
                    message:
                        'Keep your most used items pinned at the top for quick access.',
                    actions: [
                      GlassTipAction(
                        label: 'Customize',
                        onPressed: () {},
                      ),
                      GlassTipAction(
                        label: 'Learn More',
                        isPrimary: true,
                        onPressed: () {},
                      ),
                    ],
                    onDismiss: () => setState(() => _showPopoverTip = false),
                    child: GlassIconButton(
                      icon: const Icon(CupertinoIcons.star_fill),
                      size: 58,
                      useOwnLayer: true,
                      onPressed: () =>
                          setState(() => _showPopoverTip = !_showPopoverTip),
                    ),
                  ),
                )
              else
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                    child: Column(
                      children: [
                        GlassTip.inline(
                          isVisible: _showInlineTip,
                          surfaceStyle: GlassSurfaceStyle.solid,
                          icon: const Icon(CupertinoIcons.tag_fill),
                          title: 'Organize with Tags',
                          message:
                              'Group related items together using color tags in the toolbar.',
                          actions: [
                            GlassTipAction(
                              label: 'Add Tag',
                              onPressed: () {},
                            ),
                          ],
                          onDismiss: () =>
                              setState(() => _showInlineTip = false),
                        ),
                        const SizedBox(height: 20),
                        GlassTip.inline(
                          isVisible: _showInlineArrowTip,
                          surfaceStyle: GlassSurfaceStyle.solid,
                          arrowEdge: GlassPopoverArrowEdge.bottom,
                          title: 'Quick Search',
                          message: 'Swipe down anywhere to search.',
                          onDismiss: () =>
                              setState(() => _showInlineArrowTip = false),
                        ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                top: 56,
                right: 16,
                child: GlassIconButton(
                  icon: Icon(
                      _dark ? CupertinoIcons.sun_max : CupertinoIcons.moon),
                  size: 36,
                  useOwnLayer: true,
                  onPressed: () => setState(() => _dark = !_dark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const bool _kStartDark = bool.fromEnvironment('DARK');

/// Interactive parity harness for [GlassButtonStyle.clear] and
/// [GlassButtonSize] (`mini`, `small`, `medium`, `large`) matching the native
/// iOS 27.0 `UIButton.Configuration` layout at `y = 78 pt` on iPhone 18 Pro.
///
/// Run on iOS Simulator or physical iPhone:
/// ```bash
/// cd example
/// flutter run -t lib/harnesses/button_clear_size_parity_harness.dart
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: false,
      child: const ButtonClearSizeParityApp(),
    ),
  );
}

/// Root widget for the clear button style and button size parity harness.
class ButtonClearSizeParityApp extends StatefulWidget {
  /// Creates the harness root.
  const ButtonClearSizeParityApp({super.key});

  @override
  State<ButtonClearSizeParityApp> createState() =>
      _ButtonClearSizeParityAppState();
}

class _ButtonClearSizeParityAppState extends State<ButtonClearSizeParityApp> {
  bool? _overrideDark = _kStartDark ? true : null;
  String _lastAction = 'Tap any button';
  int _tapCount = 0;

  void _record(String label) {
    setState(() {
      _tapCount++;
      _lastAction = '$label (#$_tapCount)';
    });
  }

  @override
  Widget build(BuildContext context) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark = _overrideDark ?? platformDark;
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final labelColor = isDark ? CupertinoColors.white : CupertinoColors.black;

    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: brightness),
      home: GlassTheme(
        data: GlassThemeData(
          brightness: brightness,
          style: GlassStyle.ios27,
        ),
        child: CupertinoPageScaffold(
          backgroundColor: CupertinoColors.transparent,
          child: DefaultTextStyle(
            style: TextStyle(
              color: labelColor,
              fontFamily: 'CupertinoSystemText',
              fontSize: 17,
            ),
            child: IconTheme(
              data: IconThemeData(color: labelColor),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: _StripedBackdropPainter(isDark: isDark),
                  ),
                  AdaptiveLiquidGlassLayer(
                    quality: GlassQuality.premium,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 78),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 14,
                          children: [
                            // Row 1: Style comparison at medium
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 10,
                              children: [
                                GlassButton.custom(
                                  style: GlassButtonStyle.filled,
                                  size: GlassButtonSize.medium,
                                  quality: GlassQuality.premium,
                                  onTap: () => _record('filled'),
                                  child: const Text('Action'),
                                ),
                                GlassButton.custom(
                                  style: GlassButtonStyle.clear,
                                  size: GlassButtonSize.medium,
                                  quality: GlassQuality.premium,
                                  onTap: () => _record('clear'),
                                  child: const Text('Action'),
                                ),
                                GlassButton.custom(
                                  style: GlassButtonStyle.prominent,
                                  size: GlassButtonSize.medium,
                                  quality: GlassQuality.premium,
                                  onTap: () => _record('prominent'),
                                  child: const Text('Action'),
                                ),
                                GlassButton.custom(
                                  style: GlassButtonStyle.clear,
                                  tintColor: CupertinoColors.systemBlue,
                                  size: GlassButtonSize.medium,
                                  quality: GlassQuality.premium,
                                  onTap: () => _record('clearTint'),
                                  child: const Text('Action'),
                                ),
                              ],
                            ),

                            // Rows 2..5: filled/clear text & icon presets
                            for (final sz in GlassButtonSize.values)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 12,
                                children: [
                                  GlassButton.custom(
                                    style: GlassButtonStyle.filled,
                                    size: sz,
                                    quality: GlassQuality.premium,
                                    onTap: () => _record('filled.${sz.name}'),
                                    child: const Text('Button'),
                                  ),
                                  GlassButton.custom(
                                    style: GlassButtonStyle.clear,
                                    size: sz,
                                    quality: GlassQuality.premium,
                                    onTap: () => _record('clear.${sz.name}'),
                                    child: const Text('Button'),
                                  ),
                                  GlassIconButton(
                                    icon: const Icon(CupertinoIcons.plus),
                                    style: GlassButtonStyle.clear,
                                    buttonSize: sz,
                                    quality: GlassQuality.premium,
                                    onPressed: () =>
                                        _record('clearIcon.${sz.name}'),
                                  ),
                                  GlassIconButton(
                                    icon: const Icon(CupertinoIcons.star_fill),
                                    style: GlassButtonStyle.filled,
                                    buttonSize: sz,
                                    quality: GlassQuality.premium,
                                    onPressed: () =>
                                        _record('filledIcon.${sz.name}'),
                                  ),
                                ],
                              ),

                            // Row 6: Tall script (Thai) under th locale
                            Builder(
                              builder: (innerContext) => Localizations.override(
                                context: innerContext,
                                locale: const Locale('th'),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 10,
                                  children: [
                                    for (final sz in GlassButtonSize.values)
                                      GlassButton.custom(
                                        style: GlassButtonStyle.clear,
                                        size: sz,
                                        quality: GlassQuality.premium,
                                        onTap: () => _record('thai.${sz.name}'),
                                        child: const Text('ตั้งค่า'),
                                      ),
                                  ],
                                ),
                              ),
                            ),

                            // Row 7: Icon + label combo across all sizes
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 8,
                              children: [
                                for (final sz in GlassButtonSize.values)
                                  GlassButton.custom(
                                    style: GlassButtonStyle.clear,
                                    size: sz,
                                    quality: GlassQuality.premium,
                                    onTap: () => _record('play.${sz.name}'),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 4,
                                      children: [
                                        Icon(CupertinoIcons.play_fill),
                                        Text('Play'),
                                      ],
                                    ),
                                  ),
                              ],
                            ),

                            // Row 8: Neutral light/dark card
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? CupertinoColors.black
                                    : CupertinoColors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: AdaptiveLiquidGlassLayer(
                                quality: GlassQuality.premium,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 18,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 14,
                                    children: [
                                      GlassButton.custom(
                                        style: GlassButtonStyle.filled,
                                        size: GlassButtonSize.medium,
                                        quality: GlassQuality.premium,
                                        onTap: () => _record('neutral.filled'),
                                        child: const Text('Action'),
                                      ),
                                      GlassButton.custom(
                                        style: GlassButtonStyle.clear,
                                        size: GlassButtonSize.medium,
                                        quality: GlassQuality.premium,
                                        onTap: () => _record('neutral.clear'),
                                        child: const Text('Action'),
                                      ),
                                      GlassButton.custom(
                                        style: GlassButtonStyle.prominent,
                                        size: GlassButtonSize.medium,
                                        quality: GlassQuality.premium,
                                        onTap: () =>
                                            _record('neutral.prominent'),
                                        child: const Text('Action'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Row 9: Large hero clear vs filled vs icon for 4x crops
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 16,
                              children: [
                                GlassButton.custom(
                                  style: GlassButtonStyle.filled,
                                  size: GlassButtonSize.large,
                                  quality: GlassQuality.premium,
                                  onTap: () => _record('hero.filled'),
                                  child: const Text('Regular'),
                                ),
                                GlassButton.custom(
                                  style: GlassButtonStyle.clear,
                                  size: GlassButtonSize.large,
                                  quality: GlassQuality.premium,
                                  onTap: () => _record('hero.clear'),
                                  child: const Text('Clear Glass'),
                                ),
                                GlassIconButton(
                                  icon: const Icon(CupertinoIcons.heart_fill),
                                  style: GlassButtonStyle.clear,
                                  buttonSize: GlassButtonSize.large,
                                  quality: GlassQuality.premium,
                                  onPressed: () => _record('hero.clearIcon'),
                                ),
                              ],
                            ),

                            // Row 10: Disabled clear button
                            GlassButton.custom(
                              style: GlassButtonStyle.clear,
                              size: GlassButtonSize.medium,
                              quality: GlassQuality.premium,
                              enabled: false,
                              onTap: () {},
                              child: const Text('Disabled'),
                            ),

                            // Row 11: GlassQuality.standard sanity row (vivid + neutral)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 12,
                              children: [
                                GlassButton.custom(
                                  style: GlassButtonStyle.clear,
                                  size: GlassButtonSize.medium,
                                  quality: GlassQuality.standard,
                                  onTap: () => _record('standard.vivid'),
                                  child: const Text('Std Vivid'),
                                ),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? CupertinoColors.black
                                        : CupertinoColors.white,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    child: GlassButton.custom(
                                      style: GlassButtonStyle.clear,
                                      size: GlassButtonSize.medium,
                                      quality: GlassQuality.standard,
                                      onTap: () => _record('standard.neutral'),
                                      child: const Text('Std Neutral'),
                                    ),
                                  ),
                                ),
                                GlassButton.custom(
                                  style: GlassButtonStyle.clear,
                                  size: GlassButtonSize.medium,
                                  quality: GlassQuality.minimal,
                                  onTap: () => _record('minimal.vivid'),
                                  child: const Text('Minimal'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Interactive bottom bar (below comparison rows)
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 42,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GlassButton.custom(
                          style: GlassButtonStyle.clear,
                          size: GlassButtonSize.small,
                          quality: GlassQuality.premium,
                          onTap: () {},
                          child: Text(_lastAction),
                        ),
                        GlassButton.custom(
                          style: GlassButtonStyle.filled,
                          size: GlassButtonSize.small,
                          quality: GlassQuality.premium,
                          onTap: () => setState(() => _overrideDark = !isDark),
                          child: Text(isDark ? 'Light' : 'Dark'),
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
    );
  }
}

class _StripedBackdropPainter extends CustomPainter {
  const _StripedBackdropPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = isDark
        ? const <Color>[
            Color.from(alpha: 1, red: 0.08, green: 0.16, blue: 0.34),
            Color.from(alpha: 1, red: 0.14, green: 0.42, blue: 0.46),
            Color.from(alpha: 1, red: 0.48, green: 0.22, blue: 0.42),
            Color.from(alpha: 1, red: 0.56, green: 0.34, blue: 0.14),
            Color.from(alpha: 1, red: 0.18, green: 0.44, blue: 0.26),
          ]
        : const <Color>[
            Color.from(alpha: 1, red: 0.16, green: 0.46, blue: 0.90),
            Color.from(alpha: 1, red: 0.20, green: 0.72, blue: 0.68),
            Color.from(alpha: 1, red: 0.92, green: 0.46, blue: 0.38),
            Color.from(alpha: 1, red: 0.96, green: 0.76, blue: 0.26),
            Color.from(alpha: 1, red: 0.48, green: 0.38, blue: 0.88),
          ];
    const stripeW = 26.0;
    var x = -size.height;
    var i = 0;
    final paint = Paint();
    while (x < size.width + size.height) {
      paint.color = colors[i % colors.length];
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + stripeW, 0)
        ..lineTo(x + stripeW - 180, size.height)
        ..lineTo(x - 180, size.height)
        ..close();
      canvas.drawPath(path, paint);
      x += stripeW;
      i++;
    }
  }

  @override
  bool shouldRepaint(_StripedBackdropPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

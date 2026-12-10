import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Parity harness for continuous backdrop-luma adaptive `uFace` modulation in
/// [GlassContentAwareScope], aligned 1:1 with the native iOS 27.0 9-band grey
/// ramp (`0.000`–`1.000`) plus two `120 pt` control platters (which remain
/// anchored to system appearance because `h > 64 pt`).
///
/// Tap `Scroll` to inspect live critically damped spring adaptation while a
/// floating `44 pt` pill glides across dark, mid-grey, and pure white bands.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: false,
      child: const AdaptiveLumaFaceParityApp(),
    ),
  );
}

/// Root widget for the backdrop-luma adaptive face optics parity harness.
class AdaptiveLumaFaceParityApp extends StatefulWidget {
  /// Creates the parity harness root widget.
  const AdaptiveLumaFaceParityApp({super.key});

  @override
  State<AdaptiveLumaFaceParityApp> createState() =>
      _AdaptiveLumaFaceParityAppState();
}

class _AdaptiveLumaFaceParityAppState extends State<AdaptiveLumaFaceParityApp> {
  static const List<double> _greys = <double>[
    0.000,
    0.125,
    0.250,
    0.375,
    0.500,
    0.625,
    0.750,
    0.875,
    1.000,
  ];

  bool? _overrideDark;
  bool _scrollDemo = false;

  @override
  Widget build(BuildContext context) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark = _overrideDark ?? platformDark;
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final fixedSettings =
        isDark ? LiquidGlassSettings.ios27Dark : LiquidGlassSettings.ios27Light;
    final labelColor = isDark ? CupertinoColors.white : CupertinoColors.black;

    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: brightness),
      home: GlassTheme(
        data: GlassThemeData(brightness: brightness, style: GlassStyle.ios27),
        child: CupertinoPageScaffold(
          backgroundColor:
              isDark ? CupertinoColors.black : CupertinoColors.white,
          child: GlassContentAwareScope(
            key: ValueKey<bool>(_scrollDemo),
            sampleInterval: const Duration(milliseconds: 50),
            backgroundColor:
                isDark ? CupertinoColors.black : CupertinoColors.white,
            child: _scrollDemo
                ? _buildScrollDemo(isDark, labelColor)
                : _buildRampComparison(isDark, fixedSettings, labelColor),
          ),
        ),
      ),
    );
  }

  Widget _buildRampComparison(
    bool isDark,
    LiquidGlassSettings fixedSettings,
    Color labelColor,
  ) {
    const double topY = 68;
    const double bandH = 62;
    final double platterY = topY + _greys.length * bandH + 14;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Stack(
          children: [
            // Sampled backdrop region (strictly beneath the glass controls).
            Positioned.fill(
              child: GlassContentAwareContent(
                child: Stack(
                  children: [
                    for (var i = 0; i < _greys.length; i++)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: topY + i * bandH,
                        height: bandH,
                        child: ColoredBox(
                          color: Color.from(
                            alpha: 1.0,
                            red: _greys[i],
                            green: _greys[i],
                            blue: _greys[i],
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      width: w / 2,
                      top: platterY,
                      height: 150,
                      child: const ColoredBox(
                        color: Color.from(
                          alpha: 1.0,
                          red: 0.08,
                          green: 0.08,
                          blue: 0.08,
                        ),
                      ),
                    ),
                    Positioned(
                      left: w / 2,
                      width: w / 2,
                      top: platterY,
                      height: 150,
                      child: const ColoredBox(
                        color: Color.from(
                          alpha: 1.0,
                          red: 0.92,
                          green: 0.92,
                          blue: 0.92,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 9 small 44 pt capsules (left) + 34 pt pills (right), each reading
            // continuous L_bar from the single shared scope capture.
            for (var i = 0; i < _greys.length; i++) ...[
              Positioned(
                left: 28,
                top: topY + i * bandH + 9,
                width: 156,
                height: 44,
                child: GlassContentAwareBrightness(
                  gridColumns: 2,
                  gridRows: 1,
                  builder: (context, _, __) => AdaptiveLiquidGlassLayer(
                    quality: GlassQuality.premium,
                    settings: fixedSettings,
                    child: AdaptiveGlass(
                      quality: GlassQuality.premium,
                      useOwnLayer: true,
                      settings: fixedSettings,
                      shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                      child: Center(
                        child: Text(
                          _greys[i].toStringAsFixed(3),
                          style: TextStyle(
                            color: labelColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 210,
                top: topY + i * bandH + 14,
                width: 164,
                height: 34,
                child: GlassContentAwareBrightness(
                  gridColumns: 2,
                  gridRows: 1,
                  builder: (context, _, __) => AdaptiveLiquidGlassLayer(
                    quality: GlassQuality.premium,
                    settings: fixedSettings,
                    child: AdaptiveGlass(
                      quality: GlassQuality.premium,
                      useOwnLayer: true,
                      settings: fixedSettings,
                      shape: const LiquidRoundedSuperellipse(borderRadius: 17),
                      child: Center(
                        child: Text(
                          'Btn ${_greys[i].toStringAsFixed(2)}',
                          style: TextStyle(
                            color: labelColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],

            // Bottom row: two large 120 pt platters (h > 64 pt stays anchored).
            Positioned(
              left: 16,
              top: platterY + 15,
              width: w / 2 - 32,
              height: 120,
              child: GlassContentAwareBrightness(
                gridColumns: 2,
                gridRows: 2,
                builder: (context, _, __) => AdaptiveLiquidGlassLayer(
                  quality: GlassQuality.premium,
                  settings: fixedSettings,
                  child: AdaptiveGlass(
                    quality: GlassQuality.premium,
                    useOwnLayer: true,
                    settings: fixedSettings,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 28),
                    child: Center(
                      child: Text(
                        '120pt Dark BG',
                        style: TextStyle(color: labelColor, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: w / 2 + 16,
              top: platterY + 15,
              width: w / 2 - 32,
              height: 120,
              child: GlassContentAwareBrightness(
                gridColumns: 2,
                gridRows: 2,
                builder: (context, _, __) => AdaptiveLiquidGlassLayer(
                  quality: GlassQuality.premium,
                  settings: fixedSettings,
                  child: AdaptiveGlass(
                    quality: GlassQuality.premium,
                    useOwnLayer: true,
                    settings: fixedSettings,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 28),
                    child: Center(
                      child: Text(
                        '120pt Light BG',
                        style: TextStyle(color: labelColor, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Mode controls along bottom safe area (outside comparison region).
            Positioned(
              left: 20,
              right: 20,
              bottom: 18,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GlassButton.custom(
                    width: 96,
                    height: 30,
                    quality: GlassQuality.standard,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 15),
                    onTap: () => setState(() => _scrollDemo = true),
                    child: const Text('Scroll', style: TextStyle(fontSize: 13)),
                  ),
                  GlassButton.custom(
                    width: 84,
                    height: 30,
                    quality: GlassQuality.standard,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 15),
                    onTap: () => setState(() => _overrideDark = !isDark),
                    child: Text(
                      isDark ? 'Light' : 'Dark',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScrollDemo(bool isDark, Color labelColor) {
    return Stack(
      children: [
        Positioned.fill(
          child: GlassContentAwareContent(
            child: ListView.builder(
              itemCount: _greys.length,
              itemBuilder: (_, i) => Container(
                height: 220,
                color: Color.from(
                  alpha: 1.0,
                  red: _greys[i],
                  green: _greys[i],
                  blue: _greys[i],
                ),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.only(left: 24),
                child: Text(
                  'Band ${_greys[i].toStringAsFixed(3)}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: _greys[i] < 0.5
                        ? CupertinoColors.white
                        : CupertinoColors.black,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 32,
          right: 32,
          bottom: 72,
          height: 52,
          child: GlassContentAwareBrightness(
            builder: (context, brightness, _) {
              final listenable =
                  GlassContentAwareScope.maybeBackdropLumaOf(context);
              return GlassContainer(
                quality: GlassQuality.premium,
                useOwnLayer: true,
                shape: const LiquidRoundedSuperellipse(borderRadius: 26),
                child: Center(
                  child: listenable == null
                      ? const Text('No scope')
                      : ValueListenableBuilder<double?>(
                          valueListenable: listenable,
                          builder: (_, luma, __) => Text(
                            '${brightness.name} · L=${luma?.toStringAsFixed(3) ?? "—"}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                ),
              );
            },
          ),
        ),
        Positioned(
          left: 20,
          bottom: 18,
          child: GlassButton.custom(
            width: 96,
            height: 30,
            quality: GlassQuality.standard,
            shape: const LiquidRoundedSuperellipse(borderRadius: 15),
            onTap: () => setState(() => _scrollDemo = false),
            child: Text(
              'Ramp',
              style: TextStyle(fontSize: 13, color: labelColor),
            ),
          ),
        ),
      ],
    );
  }
}

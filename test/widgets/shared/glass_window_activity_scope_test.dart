import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  group('GlassWindowActivityScope', () {
    testWidgets('defaults to true when no scope is in tree', (tester) async {
      bool? active;
      bool? maybeActive;

      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (context) {
              active = GlassWindowActivityScope.appearsActiveOf(context);
              maybeActive =
                  GlassWindowActivityScope.maybeAppearsActiveOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(active, isTrue);
      expect(maybeActive, isNull);
    });

    testWidgets('propagates explicit appearsActive override and rebuilds',
        (tester) async {
      final observed = <bool>[];
      var appearsActive = true;
      late StateSetter setHostState;

      await tester.pumpWidget(
        CupertinoApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassWindowActivityScope(
                appearsActive: appearsActive,
                child: Builder(
                  builder: (inner) {
                    observed
                        .add(GlassWindowActivityScope.appearsActiveOf(inner));
                    return AdaptiveGlass(
                      shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                      settings: const LiquidGlassSettings(
                        rimLight: 1.0,
                        lightIntensity: 1.0,
                        thickness: 32.0,
                        chromaticAberration: 0.4,
                        saturation: 1.4,
                      ),
                      child: const SizedBox(width: 100, height: 44),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(observed, [true]);

      setHostState(() => appearsActive = false);
      await tester.pump();
      expect(observed, [true, false]);

      setHostState(() => appearsActive = true);
      await tester.pump();
      expect(observed, [true, false, true]);
    });

    testWidgets('responds to AppLifecycleState transitions automatically',
        (tester) async {
      bool? active;
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassWindowActivityScope(
            child: Builder(
              builder: (context) {
                active = GlassWindowActivityScope.appearsActiveOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(active, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(active, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(active, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(active, isTrue);
    });

    test('attenuateSettings dims specular, refraction, and aberration cleanly',
        () {
      const base = LiquidGlassSettings(
        blur: 8.0,
        frost: 14.0,
        rimLight: 1.0,
        lightIntensity: 0.8,
        thickness: 32.0,
        chromaticAberration: 0.5,
        saturation: 1.4,
      );
      final dimmed = GlassWindowActivityScope.attenuateSettings(base);

      expect(dimmed.blur, equals(base.blur));
      expect(dimmed.frost, equals(base.frost));
      expect(dimmed.rimLight, closeTo(0.35, 1e-6));
      expect(dimmed.lightIntensity, closeTo(0.28, 1e-6));
      expect(dimmed.chromaticAberration, equals(0.0));
      expect(dimmed.thickness, closeTo(32.0 * 0.45, 1e-6));
      expect(dimmed.saturation, closeTo(1.18, 1e-6));
    });

    testWidgets(
        'AdaptiveLiquidGlassLayer attenuates once without double-attenuating grouped children',
        (tester) async {
      const base = LiquidGlassSettings(
        rimLight: 1.0,
        lightIntensity: 1.0,
        thickness: 32.0,
        chromaticAberration: 0.5,
      );
      LiquidGlassSettings? inheritedInLayer;
      bool? isWindowAttenuated;

      await tester.pumpWidget(
        CupertinoApp(
          home: GlassWindowActivityScope(
            appearsActive: false,
            child: AdaptiveLiquidGlassLayer(
              settings: base,
              quality: GlassQuality.standard,
              child: Builder(
                builder: (context) {
                  final inh = context.dependOnInheritedWidgetOfExactType<
                      InheritedLiquidGlass>();
                  inheritedInLayer = inh?.settings;
                  isWindowAttenuated = inh?.isWindowAttenuated;
                  return AdaptiveGlass.grouped(
                    shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                    child: const SizedBox(width: 120, height: 44),
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(isWindowAttenuated, isTrue);
      expect(inheritedInLayer?.rimLight, closeTo(0.35, 1e-6));
      expect(inheritedInLayer?.chromaticAberration, equals(0.0));
      // Grouped LightweightLiquidGlass should receive single-attenuated thickness
      // (standard quality skips premium->standard normalization).
      final lwg = tester.widget<LightweightLiquidGlass>(
        find.byType(LightweightLiquidGlass),
      );
      expect(lwg.settings?.thickness, closeTo(32.0 * 0.45, 1e-6));
    });
  });
}

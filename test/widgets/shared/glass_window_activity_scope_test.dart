import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_face_optics.dart';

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

    test('attenuateSettings matches macOS 27 inactive NSGlassEffectView optics',
        () {
      const base = LiquidGlassSettings(
        glassColor: Color(0x80FFFFFF),
        blur: 8.0,
        frost: 14.0,
        rimLight: 1.0,
        rimShade: 1.0,
        lightIntensity: 0.8,
        fresnelStrength: 0.5,
        ambientStrength: 0.2,
        ambientRim: 0.3,
        thickness: 32.0,
        chromaticAberration: 0.5,
        saturation: 1.4,
        shadowElevation: 1.0,
        shadow: [
          BoxShadow(color: Color(0x1A000000), blurRadius: 10),
        ],
      );
      final dimmed = GlassWindowActivityScope.attenuateSettings(base);

      // Blur, frost, outer hairline border, and dome thickness stay live.
      expect(dimmed.blur, equals(base.blur));
      expect(dimmed.frost, equals(base.frost));
      expect(dimmed.rimShade, equals(base.rimShade));
      expect(dimmed.thickness, equals(base.thickness));

      // Specular rim/key/Fresnel/ambient, chromatic aberration, and exterior
      // shadow collapse to zero; veil alpha & saturation soften calmly.
      expect(dimmed.rimLight, equals(0.0));
      expect(dimmed.lightIntensity, equals(0.0));
      expect(dimmed.fresnelStrength, equals(0.0));
      expect(dimmed.ambientStrength, equals(0.0));
      expect(dimmed.ambientRim, equals(0.0));
      expect(dimmed.chromaticAberration, equals(0.0));
      expect(dimmed.shadow, isEmpty);
      expect(dimmed.shadowElevation, equals(0.0));
      expect(dimmed.effectiveShadow, isEmpty);
      expect(dimmed.glassColor.a, closeTo(base.glassColor.a * 0.72, 1e-4));
      expect(dimmed.saturation, closeTo(1.18, 1e-6));
    });

    test(
        'attenuateSettings measurably attenuates ios27Light & ios27Dark while preserving adaptive dome optics',
        () {
      for (final preset in const [
        LiquidGlassSettings.ios27Light,
        LiquidGlassSettings.ios27Dark,
      ]) {
        final dimmed = GlassWindowActivityScope.attenuateSettings(preset);
        expect(dimmed.rimLight, equals(0.0));
        expect(dimmed.rimShade, equals(preset.rimShade));
        expect(dimmed.thickness, equals(32.0));
        expect(dimmed.effectiveShadow, isEmpty);
        expect(dimmed.glassColor.a, lessThan(preset.glassColor.a));
        expect(dimmed.saturation, lessThan(preset.saturation));

        // CoreAnimation adaptive dome baseline & uFace must stay active.
        expect(
          resolveEffectiveGlassThickness(dimmed, 62.0),
          closeTo(resolveEffectiveGlassThickness(preset, 62.0), 1e-4),
        );
        final optics = resolveGlassFaceOptics(dimmed, 62.0);
        expect(optics.isActive, isTrue);
      }
    });

    testWidgets(
        'AdaptiveLiquidGlassLayer attenuates once without double-attenuating grouped children',
        (tester) async {
      const base = LiquidGlassSettings(
        glassColor: Color(0x80FFFFFF),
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
      expect(inheritedInLayer?.rimLight, equals(0.0));
      expect(inheritedInLayer?.chromaticAberration, equals(0.0));
      expect(inheritedInLayer?.effectiveShadow, isEmpty);
      // Grouped LightweightLiquidGlass should receive single-attenuated alpha
      // (0.72x once, NOT 0.72^2 = 0.5184x).
      final lwg = tester.widget<LightweightLiquidGlass>(
        find.byType(LightweightLiquidGlass),
      );
      expect(
        lwg.settings?.glassColor.a,
        closeTo(base.glassColor.a * 0.72, 1e-3),
      );
      expect(lwg.settings?.thickness, equals(32.0));
    });
  });
}

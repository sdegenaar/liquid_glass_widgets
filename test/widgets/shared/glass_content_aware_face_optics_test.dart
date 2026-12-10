import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_backdrop_luma_scope.dart';
import 'package:liquid_glass_widgets/src/engine/glass_face_optics.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';

Uint8List _rgbaOf(int width, int height, int r, int g, int b, {int a = 255}) {
  final out = Uint8List(width * height * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

double _evalShaderFaceLuma(ResolvedGlassFaceOptics face, double inputLuma) {
  final mapped =
      (face.faceBlack + (face.faceWhite - face.faceBlack) * inputLuma)
          .clamp(0.0, 1.0);
  final capped =
      face.faceMaxLuma > 0.001 ? math.min(mapped, face.faceMaxLuma) : mapped;
  if (face.faceFillAlpha > 0.001) {
    return capped + (1.0 - capped) * face.faceFillAlpha;
  }
  if (face.faceFillAlpha < -0.001) {
    return capped * (1.0 + face.faceFillAlpha);
  }
  return capped;
}

class _SpyValueNotifier<T> extends ValueNotifier<T> {
  _SpyValueNotifier(super.value);

  bool get activelyListened => hasListeners;
}

class _PremiumLayerProbe extends SingleChildRenderObjectWidget {
  const _PremiumLayerProbe({required this.settings});

  final LiquidGlassSettings settings;

  @override
  RenderLiquidGlassLayer createRenderObject(BuildContext context) {
    return RenderLiquidGlassLayer(
      renderShader: null,
      devicePixelRatio: 3,
      settings: settings,
      shadows: const [],
      link: GeometryRenderLink(),
    )..backdropLumaListenable = GlassBackdropLumaScope.maybeOf(context);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassLayer renderObject,
  ) {
    renderObject
      ..settings = settings
      ..backdropLumaListenable = GlassBackdropLumaScope.maybeOf(context);
  }
}

Future<void> _runSample(
  WidgetTester tester,
  GlassContentAwareScopeState scope,
) {
  return tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await scope.sampleNow();
  });
}

void main() {
  group('GlassContentAwareScope luminance & hysteresis math', () {
    test('quantizeBackdropLuma snaps to 1/32 steps and guards invalid inputs',
        () {
      expect(GlassContentAwareScope.backdropLumaQuantizationSteps, equals(32));
      expect(GlassContentAwareScope.quantizeBackdropLuma(0.0), equals(0.0));
      expect(GlassContentAwareScope.quantizeBackdropLuma(1.0), equals(1.0));
      expect(
        GlassContentAwareScope.quantizeBackdropLuma(0.5 + 0.01),
        equals(0.5),
      );
      expect(
        GlassContentAwareScope.quantizeBackdropLuma(1.0 / 32.0 + 0.004),
        equals(1.0 / 32.0),
      );
      expect(GlassContentAwareScope.quantizeBackdropLuma(-0.4), equals(0.0));
      expect(GlassContentAwareScope.quantizeBackdropLuma(1.8), equals(1.0));
      expect(
        GlassContentAwareScope.quantizeBackdropLuma(double.nan),
        equals(0.0),
      );
      expect(
        GlassContentAwareScope.quantizeBackdropLuma(double.infinity),
        equals(0.0),
      );
      expect(
        GlassContentAwareScope.quantizeBackdropLuma(double.negativeInfinity),
        equals(0.0),
      );
    });

    test('resolveSmallGlassBrightness matches UIKit hysteresis thresholds', () {
      expect(GlassContentAwareScope.lightModeDarkThreshold, equals(0.210));
      expect(GlassContentAwareScope.lightModeLightThreshold, equals(0.492));
      expect(GlassContentAwareScope.darkModeDarkThreshold, equals(0.584));
      expect(GlassContentAwareScope.darkModeLightThreshold, equals(0.867));

      // Light mode: flips dark <= 0.210, sticky inside (0.210, 0.492), flips light >= 0.492.
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.210,
          current: Brightness.light,
          systemBrightness: Brightness.light,
        ),
        Brightness.dark,
      );
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.35,
          current: Brightness.light,
          systemBrightness: Brightness.light,
        ),
        Brightness.light,
      );
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.35,
          current: Brightness.dark,
          systemBrightness: Brightness.light,
        ),
        Brightness.dark,
      );
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.492,
          current: Brightness.dark,
          systemBrightness: Brightness.light,
        ),
        Brightness.light,
      );

      // Dark mode: flips dark <= 0.584, sticky inside (0.584, 0.867), flips light >= 0.867.
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.584,
          current: Brightness.light,
          systemBrightness: Brightness.dark,
        ),
        Brightness.dark,
      );
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.72,
          current: Brightness.light,
          systemBrightness: Brightness.dark,
        ),
        Brightness.light,
      );
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.72,
          current: Brightness.dark,
          systemBrightness: Brightness.dark,
        ),
        Brightness.dark,
      );
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: 0.867,
          current: Brightness.dark,
          systemBrightness: Brightness.dark,
        ),
        Brightness.light,
      );

      // Non-finite input preserves current verdict.
      expect(
        GlassContentAwareScope.resolveSmallGlassBrightness(
          backdropLuma: double.nan,
          current: Brightness.dark,
          systemBrightness: Brightness.light,
        ),
        Brightness.dark,
      );
    });

    test(
      'computeMeanLuminance composites premultiplied alpha over background '
      'and handles degenerate buffers',
      () {
        const cells = <Rect>[Rect.fromLTWH(0, 0, 4, 1)];
        expect(
          GlassContentAwareScope.computeMeanLuminance(
            rgba: _rgbaOf(4, 1, 0, 0, 0),
            width: 4,
            height: 1,
            cellRects: cells,
            background: const Color(0xFFFFFFFF),
          ),
          closeTo(0.0, 1e-6),
        );
        expect(
          GlassContentAwareScope.computeMeanLuminance(
            rgba: _rgbaOf(4, 1, 255, 255, 255),
            width: 4,
            height: 1,
            cellRects: cells,
            background: const Color(0xFF000000),
          ),
          closeTo(1.0, 1e-6),
        );
        // Transparent pixels substitute the fallback page background.
        expect(
          GlassContentAwareScope.computeMeanLuminance(
            rgba: _rgbaOf(4, 1, 0, 0, 0, a: 0),
            width: 4,
            height: 1,
            cellRects: cells,
            background: const Color(0xFFFFFFFF),
          ),
          closeTo(1.0, 1e-6),
        );
        // 50% premultiplied black over opaque white yields ~0.50 sRGB luma.
        expect(
          GlassContentAwareScope.computeMeanLuminance(
            rgba: _rgbaOf(4, 1, 0, 0, 0, a: 128),
            width: 4,
            height: 1,
            cellRects: cells,
            background: const Color(0xFFFFFFFF),
          ),
          closeTo(127.0 / 255.0, 0.01),
        );
        // Truncated buffer returns fallback background luminance cleanly.
        expect(
          GlassContentAwareScope.computeMeanLuminance(
            rgba: Uint8List(4),
            width: 4,
            height: 4,
            cellRects: cells,
            background: const Color(0xFFFFFFFF),
          ),
          closeTo(1.0, 1e-6),
        );
      },
    );
  });

  group('resolveGlassFaceOptics — continuous small-glass modulation', () {
    const stops = <double>[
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
    const nativeDark = <int>[32, 60, 87, 111, 131, 148, 162, 174, 182];
    const nativeLight = <int>[140, 151, 167, 182, 196, 211, 225, 239, 253];

    test('tracks live iOS 27.0 small dark and light ramps within 2 LSB RMSE',
        () {
      var darkSqErr = 0.0;
      var lightSqErr = 0.0;
      for (var i = 0; i < stops.length; i++) {
        final l = stops[i];
        final darkFace = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark,
          44,
          backdropLuma: l,
        );
        expect(darkFace.isActive, isTrue);
        expect(darkFace.faceFillAlpha, lessThanOrEqualTo(0.0));
        final predDark = _evalShaderFaceLuma(darkFace, l) * 255.0;
        darkSqErr += math.pow(predDark - nativeDark[i], 2);
        // Split-contrast protection: even when a pure-white highlight peeks
        // behind a mostly dark pill, post-smoke output stays capped at <= 0.72.
        expect(
          _evalShaderFaceLuma(darkFace, 1.0),
          lessThanOrEqualTo(0.72 + 1e-6),
          reason: 'split-contrast white pixel at backdropLuma=$l',
        );

        final lightFace = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Light,
          44,
          backdropLuma: l,
        );
        expect(lightFace.isActive, isTrue);
        expect(lightFace.faceFillAlpha, greaterThan(0.0));
        final predLight = _evalShaderFaceLuma(lightFace, l) * 255.0;
        lightSqErr += math.pow(predLight - nativeLight[i], 2);
      }
      expect(math.sqrt(darkSqErr / stops.length), lessThan(1.5));
      expect(math.sqrt(lightSqErr / stops.length), lessThan(1.5));
    });

    test(
      'modulates at h <= 64 pt, feathers smoothly across 64..72 pt, and keeps '
      'large platters (h >= 72 pt), null/non-finite luma, clear mode, and iOS 26 baselines coherent',
      () {
        final smallDark = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark,
          kSmallGlassAdaptiveMaxExtent,
          backdropLuma: 0.9,
        );
        final smallBaseline = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark,
          kSmallGlassAdaptiveMaxExtent,
        );
        expect(smallDark.uFace, isNot(equals(smallBaseline.uFace)));

        // Smooth feather across 64..72 pt prevents a single-frame snap during
        // height morphs (full weight at 64 pt, strictly anchored at >= 72 pt).
        double? prevOut;
        for (var h = kSmallGlassAdaptiveMaxExtent;
            h <= kSmallGlassAdaptiveFadeEnd;
            h += 0.5) {
          final f = resolveGlassFaceOptics(
            LiquidGlassSettings.ios27Dark,
            h,
            backdropLuma: 1.0,
          );
          expect(f.faceWhite, greaterThan(f.faceBlack));
          final out = _evalShaderFaceLuma(f, 1.0);
          if (prevOut != null) {
            expect(
              (out - prevOut).abs(),
              lessThan(0.025),
              reason: 'step to $h',
            );
          }
          prevOut = out;
        }
        final midRamp = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark,
          68.0,
          backdropLuma: 1.0,
        );
        final midBaseline = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark,
          68.0,
        );
        expect(midRamp.uFace, isNot(equals(midBaseline.uFace)));

        for (final h in const [kSmallGlassAdaptiveFadeEnd, 100.0, 160.0]) {
          for (final settings in const [
            LiquidGlassSettings.ios27Dark,
            LiquidGlassSettings.ios27Light,
            LiquidGlassSettings.ios26Dark,
            LiquidGlassSettings.ios26Light,
          ]) {
            final withLuma = resolveGlassFaceOptics(
              settings,
              h,
              backdropLuma: 0.9,
            );
            final withoutLuma = resolveGlassFaceOptics(settings, h);
            expect(withLuma.uFace, equals(withoutLuma.uFace), reason: 'h=$h');
          }
        }

        expect(
          resolveGlassFaceOptics(
            LiquidGlassSettings.ios26Dark,
            44,
            backdropLuma: 1.0,
          ).faceFillAlpha,
          lessThan(
            resolveGlassFaceOptics(
              LiquidGlassSettings.ios26Dark,
              44,
              backdropLuma: 0.0,
            ).faceFillAlpha,
          ),
        );
        expect(
          resolveGlassFaceOptics(
            LiquidGlassSettings.ios26Light,
            44,
            backdropLuma: 1.0,
          ).faceFillAlpha,
          lessThan(
            resolveGlassFaceOptics(
              LiquidGlassSettings.ios26Light,
              44,
              backdropLuma: 0.0,
            ).faceFillAlpha,
          ),
        );

        for (final bad in const [double.nan, double.infinity]) {
          expect(
            resolveGlassFaceOptics(
              LiquidGlassSettings.ios27Dark,
              44,
              backdropLuma: bad,
            ).uFace,
            equals(smallBaseline.uFace),
          );
        }

        expect(
          resolveGlassFaceOptics(
            LiquidGlassSettings.ios27Clear,
            44,
            backdropLuma: 0.5,
          ).isActive,
          isFalse,
        );

        // Visibility fade still dissolves modulated face smoothly toward identity.
        final halfVis = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark.copyWith(visibility: 0.5),
          44,
          backdropLuma: 1.0,
        );
        final fullVis = resolveGlassFaceOptics(
          LiquidGlassSettings.ios27Dark,
          44,
          backdropLuma: 1.0,
        );
        expect(
            halfVis.faceFillAlpha, closeTo(fullVis.faceFillAlpha * 0.5, 1e-6));
      },
    );
  });

  group('GlassContentAwareScope spring & zero-rebuild transport', () {
    testWidgets(
      'snaps first sample, smoothly springs subsequent bucket change with zero '
      'overshoot and zero builder rebuilds, and settles cleanly with no frame scheduled',
      (tester) async {
        final bgColor = ValueNotifier<Color>(const Color(0xFF000000));
        addTearDown(bgColor.dispose);
        ValueListenable<double?>? listenable;
        var builderCalls = 0;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassContentAwareScope(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GlassContentAwareContent(
                      child: ValueListenableBuilder<Color>(
                        valueListenable: bgColor,
                        builder: (_, c, __) => ColoredBox(color: c),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    top: 20,
                    width: 160,
                    height: 44,
                    child: GlassContentAwareBrightness(
                      // Keep contrast vote anchored so we isolate spring rebuild count.
                      flipDuration: Duration.zero,
                      builder: (context, _, __) {
                        builderCalls++;
                        listenable =
                            GlassContentAwareScope.maybeBackdropLumaOf(context);
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final scope = tester.state<GlassContentAwareScopeState>(
          find.byType(GlassContentAwareScope),
        );
        await _runSample(tester, scope);
        await tester.pump();
        expect(listenable, isNotNull);
        expect(listenable!.value, equals(0.0));

        // Transition to dark-mid grey (#404040 ≈ 0.25) so brightness does not flip;
        // verify spring animates monotonically without rebuilding builder.
        final callsBeforeStep = builderCalls;
        bgColor.value = const Color(0xFF404040);
        await tester.pump();
        await _runSample(tester, scope);
        await tester.pump();

        // Advance ~50 ms — perceptible onset, well short of target, zero overshoot.
        await tester.pump(const Duration(milliseconds: 50));
        final at50ms = listenable!.value!;
        expect(at50ms, greaterThan(0.01));
        expect(at50ms, lessThan(0.25));

        final observed = <double>[at50ms];
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 25));
          observed.add(listenable!.value!);
        }
        for (var i = 1; i < observed.length; i++) {
          expect(observed[i], greaterThanOrEqualTo(observed[i - 1] - 1e-6));
          expect(observed[i], lessThanOrEqualTo(0.25 + 1e-6));
        }
        expect(listenable!.value, equals(0.25));
        expect(builderCalls, equals(callsBeforeStep));
        expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
      },
    );

    testWidgets(
      'clears listenable without build-phase error when brightnessOverride attaches '
      'and detaches render-object listeners on unmount',
      (tester) async {
        final override = ValueNotifier<Brightness?>(null);
        final overrideSignal = ValueNotifier<Brightness>(Brightness.dark);
        addTearDown(override.dispose);
        addTearDown(overrideSignal.dispose);
        ValueListenable<double?>? listenable;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassContentAwareScope(
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: GlassContentAwareContent(
                      child: ColoredBox(color: Color(0xFF808080)),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    top: 20,
                    width: 120,
                    height: 44,
                    child: ValueListenableBuilder<Brightness?>(
                      valueListenable: override,
                      builder: (_, ov, __) => GlassContentAwareBrightness(
                        brightnessOverride: ov == null ? null : overrideSignal,
                        builder: (context, _, __) {
                          listenable =
                              GlassContentAwareScope.maybeBackdropLumaOf(
                            context,
                          );
                          return const SizedBox.expand();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final scope = tester.state<GlassContentAwareScopeState>(
          find.byType(GlassContentAwareScope),
        );
        await _runSample(tester, scope);
        await tester.pump();
        expect(listenable!.value, closeTo(0.5, 1e-6));

        override.value = Brightness.dark;
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(listenable!.value, isNull);

        // Verify LightweightLiquidGlass attaches and cleans up its luma listener.
        final spy = _SpyValueNotifier<double?>(0.25);
        addTearDown(spy.dispose);
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassTheme(
              data: GlassThemeData.ios27(brightness: Brightness.dark),
              child: GlassBackdropLumaScope(
                lumaListenable: spy,
                child: const Center(
                  child: SizedBox(
                    width: 120,
                    height: 44,
                    child: LightweightLiquidGlass(
                      settings: LiquidGlassSettings.ios27Dark,
                      shape: LiquidRoundedSuperellipse(borderRadius: 22),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(spy.activelyListened, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(spy.activelyListened, isFalse);
      },
    );

    testWidgets(
      'snaps immediately on subsequent bucket changes when disableAnimations is true',
      (tester) async {
        final bgColor = ValueNotifier<Color>(const Color(0xFF000000));
        addTearDown(bgColor.dispose);
        ValueListenable<double?>? listenable;

        await tester.pumpWidget(
          CupertinoApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: GlassContentAwareScope(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GlassContentAwareContent(
                        child: ValueListenableBuilder<Color>(
                          valueListenable: bgColor,
                          builder: (_, c, __) => ColoredBox(color: c),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      top: 20,
                      width: 120,
                      height: 44,
                      child: GlassContentAwareBrightness(
                        builder: (context, _, __) {
                          listenable =
                              GlassContentAwareScope.maybeBackdropLumaOf(
                            context,
                          );
                          return const SizedBox.expand();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final scope = tester.state<GlassContentAwareScopeState>(
          find.byType(GlassContentAwareScope),
        );
        await _runSample(tester, scope);
        await tester.pump();
        expect(listenable!.value, equals(0.0));

        bgColor.value = const Color(0xFF808080);
        await tester.pump();
        await _runSample(tester, scope);
        expect(listenable!.value, closeTo(0.5, 1e-6));
      },
    );

    testWidgets(
      'suppresses callback delivery for sub-1/32 bucket luminance jitter and '
      'avoids repainting large (h > 64 pt) lightweight surfaces',
      (tester) async {
        // #808080 (128/255 = 0.5020) and #828282 (130/255 = 0.5098) both round
        // to the exact same 16/32 (0.500) quantization bucket.
        final bgColor = ValueNotifier<Color>(const Color(0xFF808080));
        final key = GlobalKey();
        addTearDown(bgColor.dispose);
        final reported = <double>[];

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassContentAwareScope(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GlassContentAwareContent(
                      child: ValueListenableBuilder<Color>(
                        valueListenable: bgColor,
                        builder: (_, c, __) => ColoredBox(color: c),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    top: 20,
                    width: 120,
                    height: 44,
                    child: SizedBox.expand(key: key),
                  ),
                ],
              ),
            ),
          ),
        );

        final scope = tester.state<GlassContentAwareScopeState>(
          find.byType(GlassContentAwareScope),
        );
        final sub = scope.register(
          controlBox: () =>
              key.currentContext?.findRenderObject() as RenderBox?,
          onBrightnessChanged: (_) {},
          onBackdropLumaChanged: reported.add,
          initialBrightness: Brightness.light,
        );
        addTearDown(sub.cancel);

        await _runSample(tester, scope);
        expect(reported, equals(<double>[0.5]));
        expect(sub.backdropLuma, equals(0.5));

        bgColor.value = const Color(0xFF828282);
        await tester.pump();
        await _runSample(tester, scope);
        expect(reported, equals(<double>[0.5]));

        // Crossing into the 24/32 (0.75) bucket delivers exactly one update.
        bgColor.value = const Color(0xFFC0C0C0);
        await tester.pump();
        await _runSample(tester, scope);
        expect(reported, equals(<double>[0.5, 0.75]));
        expect(sub.backdropLuma, equals(0.75));
        sub.cancel();

        // A large platter (h = 120 pt > 64 pt) ignores luma ticks with zero repaints.
        final spy = _SpyValueNotifier<double?>(0.25);
        addTearDown(spy.dispose);
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassTheme(
              data: GlassThemeData.ios27(brightness: Brightness.dark),
              child: GlassBackdropLumaScope(
                lumaListenable: spy,
                child: const Center(
                  child: SizedBox(
                    width: 180,
                    height: 120,
                    child: LightweightLiquidGlass(
                      settings: LiquidGlassSettings.ios27Dark,
                      shape: LiquidRoundedSuperellipse(borderRadius: 28),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final platterRo = tester.renderObject(
          find.descendant(
            of: find.byType(LightweightLiquidGlass),
            matching: find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == '_LightweightGlassEffect',
            ),
          ),
        );
        expect(platterRo.debugNeedsPaint, isFalse);
        spy.value = 0.875;
        expect(platterRo.debugNeedsPaint, isFalse);
      },
    );

    testWidgets(
      'RenderLiquidGlassLayer (premium path) attaches listener, marks small '
      'surfaces dirty, skips large (>= 72 pt) surfaces, and detaches on dispose',
      (tester) async {
        final smallSpy = _SpyValueNotifier<double?>(0.25);
        final largeSpy = _SpyValueNotifier<double?>(0.25);
        addTearDown(smallSpy.dispose);
        addTearDown(largeSpy.dispose);

        final smallKey = GlobalKey();
        final largeKey = GlobalKey();

        await tester.pumpWidget(
          CupertinoApp(
            home: Column(
              children: [
                GlassBackdropLumaScope(
                  lumaListenable: smallSpy,
                  child: SizedBox(
                    key: smallKey,
                    width: 156,
                    height: 44,
                    child: const _PremiumLayerProbe(
                      settings: LiquidGlassSettings.ios27Dark,
                    ),
                  ),
                ),
                GlassBackdropLumaScope(
                  lumaListenable: largeSpy,
                  child: SizedBox(
                    key: largeKey,
                    width: 180,
                    height: 120,
                    child: const _PremiumLayerProbe(
                      settings: LiquidGlassSettings.ios27Dark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        expect(smallSpy.activelyListened, isTrue);
        expect(largeSpy.activelyListened, isTrue);

        final smallRo = tester.renderObject<RenderLiquidGlassLayer>(
          find.descendant(
            of: find.byKey(smallKey),
            matching: find.byType(_PremiumLayerProbe),
          ),
        );
        final largeRo = tester.renderObject<RenderLiquidGlassLayer>(
          find.descendant(
            of: find.byKey(largeKey),
            matching: find.byType(_PremiumLayerProbe),
          ),
        );

        expect(smallRo.debugNeedsPaint, isFalse);
        expect(largeRo.debugNeedsPaint, isFalse);

        smallSpy.value = 0.75;
        largeSpy.value = 0.75;
        expect(smallRo.debugNeedsPaint, isTrue);
        expect(largeRo.debugNeedsPaint, isFalse);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(smallSpy.activelyListened, isFalse);
        expect(largeSpy.activelyListened, isFalse);
      },
    );
  });
}

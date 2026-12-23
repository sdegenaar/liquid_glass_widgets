// Leak & lifecycle regression tests for Batch 3B: Renderer & Effects.
//
// Exercises LightweightLiquidGlass, GlassEffect, AdaptiveGlass,
// AdaptiveLiquidGlassLayer, ProgressiveBlur, GlassMaterialize, and
// GlassBackdropGroup.hoisted under strict LeakTesting (zero ignored classes).

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

final _strictLeaks =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

void main() {
  // Dedicated R8 test runs before warming process-wide singletons so
  // LeakTesting tracks both _sharedShader and _dummyImage creation + disposal.
  group('R8: LightweightLiquidGlass static preWarm / resetForTesting', () {
    testWidgets(
      'preWarm followed by resetForTesting disposes _sharedShader and _dummyImage',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        LightweightLiquidGlass.resetForTesting();
        await tester.runAsync(LightweightLiquidGlass.preWarm);
        expect(LightweightLiquidGlass.isCachedForTesting, isTrue);
        expect(LightweightLiquidGlass.dummyImage, isNotNull);

        LightweightLiquidGlass.resetForTesting();
        expect(LightweightLiquidGlass.isCachedForTesting, isFalse);
      },
    );
  });

  group('Batch 3B Renderer & Effects leaks', () {
    setUpAll(() async {
      // Pre-warm process-wide singletons outside tracked test bodies.
      await LightweightLiquidGlass.preWarm();
      await GlassEffect.preWarm();
      expect(LightweightLiquidGlass.dummyImage, isNotNull);
      expect(GlassEffect.dummyImage, isNotNull);
    });

    group('R5–R7: LightweightLiquidGlass background capture lifecycle', () {
      testWidgets(
        'auto-suspend then clearing backgroundKey disposes captured ui.Image '
        'and unbinds shared shader sampler without leaks',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          final bgKey = GlobalKey();

          Widget buildHost({required GlobalKey? activeKey}) {
            return Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  RepaintBoundary(
                    key: bgKey,
                    child: const ColoredBox(
                      color: Color(0xFF334455),
                      child: SizedBox(width: 200, height: 120),
                    ),
                  ),
                  Center(
                    child: SizedBox(
                      width: 120,
                      height: 48,
                      child: LightweightLiquidGlass(
                        shape:
                            const LiquidRoundedSuperellipse(borderRadius: 16),
                        settings: const LiquidGlassSettings(blur: 8),
                        backgroundKey: activeKey,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          await tester.pumpWidget(buildHost(activeKey: bgKey));
          // Advance enough frames to capture and auto-suspend (> 3 stable ticks).
          for (var i = 0; i < 6; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
            await tester.pump(const Duration(milliseconds: 16));
          }

          // Clear backgroundKey AFTER auto-suspend (R6: ticker is inactive).
          await tester.pumpWidget(buildHost(activeKey: null));
          await tester.pump();
          expect(tester.takeException(), isNull);

          // Unmount cleanly (R5: shared shader sampler rebound before dispose).
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'swapping keyA -> keyB -> null and pausing/resuming mid-capture leaks nothing',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          final keyA = GlobalKey();
          final keyB = GlobalKey();

          Widget buildHost({required GlobalKey? activeKey}) {
            return Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  RepaintBoundary(
                    key: keyA,
                    child: const ColoredBox(
                      color: Color(0xFF112233),
                      child: SizedBox(width: 160, height: 80),
                    ),
                  ),
                  RepaintBoundary(
                    key: keyB,
                    child: const ColoredBox(
                      color: Color(0xFF445566),
                      child: SizedBox(width: 160, height: 80),
                    ),
                  ),
                  SizedBox(
                    width: 100,
                    height: 44,
                    child: LightweightLiquidGlass(
                      shape: const LiquidRoundedSuperellipse(borderRadius: 12),
                      settings: const LiquidGlassSettings(blur: 6),
                      backgroundKey: activeKey,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            );
          }

          await tester.pumpWidget(buildHost(activeKey: keyA));
          await tester.pump(const Duration(milliseconds: 16));

          // Pause app lifecycle, rebuild while paused (must not restart ticker),
          // swap keyA -> keyB, resume, then clear mid-capture.
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();
          await tester.pumpWidget(buildHost(activeKey: keyB));
          await tester.pump();

          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));

          // Clear key while an async toImage capture may be in flight (R7).
          await tester.pumpWidget(buildHost(activeKey: null));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();

          // Re-attach keyA and immediately unmount mid-capture.
          await tester.pumpWidget(buildHost(activeKey: keyA));
          await tester.pump(const Duration(milliseconds: 16));
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    group('R1–R4: GlassEffect shader, capture & lifecycle leaks', () {
      testWidgets(
        'quality switches standard <-> minimal <-> premium and avoidsRefraction '
        'toggles dispose local shader cleanly',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          final bgKey = GlobalKey();

          Widget buildHost({
            required GlassQuality quality,
            required bool avoidsRefraction,
            required double intensity,
          }) {
            return CupertinoApp(
              home: Stack(
                children: [
                  RepaintBoundary(
                    key: bgKey,
                    child: const ColoredBox(
                      color: Color(0xFF223344),
                      child: SizedBox(width: 240, height: 120),
                    ),
                  ),
                  InheritedLiquidGlass(
                    settings: const LiquidGlassSettings(blur: 8),
                    quality: quality,
                    avoidsRefraction: avoidsRefraction,
                    child: Center(
                      child: SizedBox(
                        width: 100,
                        height: 44,
                        child: GlassEffect(
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 14),
                          settings: const LiquidGlassSettings(blur: 8),
                          quality: quality,
                          interactionIntensity: intensity,
                          backgroundKey: bgKey,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          // Start active in standard mode -> allocates _localShader & captures.
          await tester.pumpWidget(
            buildHost(
              quality: GlassQuality.standard,
              avoidsRefraction: false,
              intensity: 1.0,
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));

          // Downgrade standard -> minimal (R2/R4: disposes _localShader & image).
          await tester.pumpWidget(
            buildHost(
              quality: GlassQuality.minimal,
              avoidsRefraction: false,
              intensity: 1.0,
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));

          // Upgrade back to standard, then toggle avoidsRefraction = true (R2/R4).
          await tester.pumpWidget(
            buildHost(
              quality: GlassQuality.standard,
              avoidsRefraction: false,
              intensity: 1.0,
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));

          await tester.pumpWidget(
            buildHost(
              quality: GlassQuality.standard,
              avoidsRefraction: true,
              intensity: 1.0,
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));

          // Toggle back to premium and unmount.
          await tester.pumpWidget(
            buildHost(
              quality: GlassQuality.premium,
              avoidsRefraction: false,
              intensity: 1.0,
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));

          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'pause -> release interaction -> resume disposes _backgroundImage '
        'with zero leaks and no use-after-dispose',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          final bgKey = GlobalKey();

          Widget buildHost({required double intensity}) {
            return CupertinoApp(
              home: Stack(
                children: [
                  RepaintBoundary(
                    key: bgKey,
                    child: const ColoredBox(
                      color: Color(0xFF2A3B4C),
                      child: SizedBox(width: 240, height: 120),
                    ),
                  ),
                  Center(
                    child: SizedBox(
                      width: 100,
                      height: 44,
                      child: GlassEffect(
                        shape:
                            const LiquidRoundedSuperellipse(borderRadius: 14),
                        settings: const LiquidGlassSettings(blur: 8),
                        quality: GlassQuality.standard,
                        interactionIntensity: intensity,
                        backgroundKey: bgKey,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          // Active interaction -> captures background image.
          await tester.pumpWidget(buildHost(intensity: 1.0));
          await tester.pump(const Duration(milliseconds: 40));

          // Pause app lifecycle -> stops ticker while _backgroundImage is live.
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();

          // Release interaction while paused (R3: must still dispose image!).
          await tester.pumpWidget(buildHost(intensity: 0.0));
          await tester.pump();

          // Resume app lifecycle -> must not crash or paint disposed image.
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    });

    group('R9: ProgressiveBlur lifecycle', () {
      testWidgets(
        'mounts, updates direction/sigma/zero-sigma, and unmounts cleanly',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          Widget buildBlur({
            required double sigma,
            required ProgressiveBlurDirection direction,
          }) {
            return Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                width: 200,
                height: 80,
                child: ProgressiveBlur(
                  maxSigma: sigma,
                  direction: direction,
                ),
              ),
            );
          }

          await tester.pumpWidget(
            buildBlur(
              sigma: 20,
              direction: ProgressiveBlurDirection.topToBottom,
            ),
          );
          await tester.pump();

          await tester.pumpWidget(
            buildBlur(
              sigma: 12,
              direction: ProgressiveBlurDirection.bottomToTop,
            ),
          );
          await tester.pump();

          // Zero sigma fast-path.
          await tester.pumpWidget(
            buildBlur(
              sigma: 0,
              direction: ProgressiveBlurDirection.leftToRight,
            ),
          );
          await tester.pump();

          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    });

    group('R10: GlassMaterialize lifecycle & Duration.zero', () {
      testWidgets(
        'Duration.zero onEnd calling parent setState does not throw during build '
        'and mid-animation unmount leaks nothing',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          var visible = true;
          var endCount = 0;
          late StateSetter setHostState;

          await tester.pumpWidget(
            CupertinoApp(
              home: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return GlassMaterialize(
                    visible: visible,
                    duration: Duration.zero,
                    exitDuration: Duration.zero,
                    maintainState: false,
                    onEnd: () {
                      // Calling parent setState inside onEnd must be safe!
                      setState(() => endCount++);
                    },
                    child: const SizedBox(
                      key: ValueKey('mat-child'),
                      width: 80,
                      height: 40,
                    ),
                  );
                },
              ),
            ),
          );
          expect(find.byKey(const ValueKey('mat-child')), findsOneWidget);

          // Flip to hidden with Duration.zero -> must NOT throw during build.
          setHostState(() => visible = false);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(endCount, 1);
          expect(find.byKey(const ValueKey('mat-child')), findsNothing);

          // Flip visible with normal duration, reverse mid-flight, then unmount.
          await tester.pumpWidget(
            const CupertinoApp(
              home: GlassMaterialize(
                visible: true,
                duration: Duration(milliseconds: 250),
                exitDuration: Duration(milliseconds: 300),
                maintainState: false,
                child: SizedBox(width: 80, height: 40),
              ),
            ),
          );
          await tester.pump();
          await tester.pumpWidget(
            const CupertinoApp(
              home: GlassMaterialize(
                visible: false,
                duration: Duration(milliseconds: 250),
                exitDuration: Duration(milliseconds: 300),
                maintainState: false,
                child: SizedBox(width: 80, height: 40),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 80));

          // Unmount mid-exit animation.
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    });

    group(
        'Clean Batch 3B surfaces: AdaptiveGlass, AdaptiveLiquidGlassLayer, '
        'GlassBackdropGroup.hoisted', () {
      testWidgets(
        'live quality/reduceTransparency/hoisted transitions unmount cleanly',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          Widget buildScene({
            required GlassQuality quality,
            required bool reduceTransparency,
            required bool hoistEnabled,
          }) {
            return CupertinoApp(
              home: MediaQuery(
                data: MediaQueryData(highContrast: reduceTransparency),
                child: GlassBackdropGroup.hoisted(
                  enabled: hoistEnabled,
                  backdrop: const ColoredBox(color: Color(0xFF182028)),
                  overlay: AdaptiveLiquidGlassLayer(
                    quality: quality,
                    settings: const LiquidGlassSettings(thickness: 18, blur: 8),
                    child: Column(
                      children: [
                        AdaptiveGlass(
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 16),
                          settings:
                              const LiquidGlassSettings(thickness: 18, blur: 8),
                          quality: quality,
                          useOwnLayer: true,
                          child: const SizedBox(width: 120, height: 44),
                        ),
                        AdaptiveGlass.grouped(
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 16),
                          quality: quality,
                          child: const SizedBox(width: 120, height: 44),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          await tester.pumpWidget(
            buildScene(
              quality: GlassQuality.standard,
              reduceTransparency: false,
              hoistEnabled: true,
            ),
          );
          await tester.pump();

          await tester.pumpWidget(
            buildScene(
              quality: GlassQuality.minimal,
              reduceTransparency: true,
              hoistEnabled: false,
            ),
          );
          await tester.pump();

          await tester.pumpWidget(
            buildScene(
              quality: GlassQuality.premium,
              reduceTransparency: false,
              hoistEnabled: true,
            ),
          );
          await tester.pump();

          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    });
  });
}

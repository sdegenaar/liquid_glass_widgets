// Leak & lifecycle regression tests for Batch 3C: Adaptive Quality, Monitoring,
// Scopes & Physics Utils.
//
// Exercises GlassFocusRegion (S1), GlassEditScope (S2),
// GlassContentAwareScope & GlassContentAwareBrightness (S3, S4),
// GlassMotionScope (S5), GlassAdaptiveScope & GlassQualityAdapter (S6),
// GlassPage / GlassPageRoute, GlassSwipeActionScope, GlassMorphController,
// SingleSpringController, OffsetSpringController, and IndicatorJellyBuilder
// under strict LeakTesting (zero ignored classes).

// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';
import 'package:liquid_glass_widgets/utils/indicator_jelly.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_focus_region.dart';

final _strictLeaks =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

void main() {
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  group('S1: GlassFocusRegion swaps & mode transitions', () {
    testWidgets(
      'focusNode, notifier swaps (null <-> ext, A -> B) and observe <-> '
      'interactive switches leak zero FocusNodes, ValueNotifiers, or global listeners',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final extNodeA = FocusNode();
        final extNodeB = FocusNode();
        final observedA = FocusNode();
        final observedB = FocusNode();
        final focusNotifierA = ValueNotifier<bool>(false);
        final focusNotifierB = ValueNotifier<bool>(false);
        final hoverNotifierA = ValueNotifier<bool>(false);
        final hoverNotifierB = ValueNotifier<bool>(false);
        addTearDown(() {
          extNodeA.dispose();
          extNodeB.dispose();
          observedA.dispose();
          observedB.dispose();
          focusNotifierA.dispose();
          focusNotifierB.dispose();
          hoverNotifierA.dispose();
          hoverNotifierB.dispose();
        });

        const shape = LiquidRoundedSuperellipse(borderRadius: 12);

        Widget buildRegion({
          FocusNode? focusNode,
          FocusNode? observedFocusNode,
          ValueNotifier<bool>? isFocusedNotifier,
          ValueNotifier<bool>? isHoveredNotifier,
          bool canRequestFocus = true,
        }) {
          return CupertinoApp(
            home: Center(
              child: GlassFocusRegion(
                enabled: true,
                shape: shape,
                focusNode: focusNode,
                observedFocusNode: observedFocusNode,
                isFocusedNotifier: isFocusedNotifier,
                isHoveredNotifier: isHoveredNotifier,
                canRequestFocus: canRequestFocus,
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          );
        }

        // 1. Start interactive with owned FocusNode + owned notifiers.
        await tester.pumpWidget(buildRegion());
        await tester.pump();

        // 2. Swap null -> extNodeA + ext notifiers (must dispose internal ones).
        await tester.pumpWidget(
          buildRegion(
            focusNode: extNodeA,
            isFocusedNotifier: focusNotifierA,
            isHoveredNotifier: hoverNotifierA,
          ),
        );
        await tester.pump();

        // 3. Swap extA -> extB + canRequestFocus flip.
        await tester.pumpWidget(
          buildRegion(
            focusNode: extNodeB,
            isFocusedNotifier: focusNotifierB,
            isHoveredNotifier: hoverNotifierB,
            canRequestFocus: false,
          ),
        );
        await tester.pump();
        expect(extNodeB.canRequestFocus, isFalse);

        // 4. Swap extB -> null (must allocate owned FocusNode, NEVER dispose extB).
        await tester.pumpWidget(buildRegion());
        await tester.pump();

        // 5. Switch interactive -> observe (observedA) without null-check crash.
        await tester.pumpWidget(buildRegion(observedFocusNode: observedA));
        await tester.pump();

        // 6. Swap observedA -> observedB in observe mode.
        await tester.pumpWidget(buildRegion(observedFocusNode: observedB));
        await tester.pump();

        // 7. Switch observe -> interactive (must remove global highlight listener
        //    and initialize keyboard actions cleanly).
        await tester.pumpWidget(buildRegion(focusNode: extNodeA));
        await tester.pump();

        // 8. Unmount completely (must NOT dispose extNodeA!).
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();

        // External nodes & notifiers must all still be alive & usable.
        expect(() => extNodeA.canRequestFocus = true, returnsNormally);
        expect(() => extNodeB.canRequestFocus = true, returnsNormally);
        expect(() => focusNotifierA.value = true, returnsNormally);
        expect(() => hoverNotifierB.value = true, returnsNormally);

        // Toggling global highlight mode after unmount must not crash.
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      },
    );
  });

  group('S2: GlassEditScope controller swaps', () {
    testWidgets(
      'null -> external -> null -> externalB swaps dispose owned controller '
      'and detach listeners cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final extA = GlassEditController();
        final extB = GlassEditController();
        final modes = <GlassEditMode>[];
        addTearDown(() {
          extA.dispose();
          extB.dispose();
        });

        Widget buildScope(GlassEditController? controller) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: GlassEditScope(
              controller: controller,
              onModeChanged: modes.add,
              child: const SizedBox(width: 40, height: 40),
            ),
          );
        }

        // Start with internal owned controller.
        await tester.pumpWidget(buildScope(null));
        // Swap null -> extA (previously leaked internal GlassEditController!).
        await tester.pumpWidget(buildScope(extA));
        extA.startEditing();
        expect(modes, [GlassEditMode.active]);

        // Swap extA -> extB (must remove listener from extA).
        await tester.pumpWidget(buildScope(extB));
        extA.stopEditing();
        expect(modes, [GlassEditMode.active]);
        extB.startEditing();
        expect(modes, [GlassEditMode.active, GlassEditMode.active]);

        // Swap extB -> null (creates new internal owned controller).
        await tester.pumpWidget(buildScope(null));
        extB.stopEditing();
        expect(modes, hasLength(2));

        // Unmount disposes internal controller without touching extA/extB.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(extA.isEditing, isFalse);
        expect(extB.isEditing, isFalse);
      },
    );
  });

  group('S3 & S4: GlassContentAwareScope & GlassContentAwareBrightness', () {
    testWidgets(
      'unmount mid-sample, content detach mid-scroll, pause-scroll guard, and '
      'brightnessOverride unmount callback leak nothing',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final scopeKey = GlobalKey<GlassContentAwareScopeState>();
        final override = ValueNotifier<Brightness>(Brightness.light);
        addTearDown(override.dispose);
        var showContent = true;
        var showBrightness = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return GlassContentAwareScope(
                  key: scopeKey,
                  sampleInterval: const Duration(milliseconds: 50),
                  child: Stack(
                    children: [
                      if (showContent)
                        GlassContentAwareContent(
                          child: ListView.builder(
                            itemCount: 30,
                            itemBuilder: (_, i) => SizedBox(
                              height: 60,
                              child: ColoredBox(
                                color: i.isEven
                                    ? CupertinoColors.black
                                    : CupertinoColors.white,
                              ),
                            ),
                          ),
                        ),
                      if (showBrightness)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 44,
                          child: GlassContentAwareBrightness(
                            builder: (_, brightness, darkAmount) =>
                                const SizedBox.expand(),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        // Start a scroll gesture to activate periodic scroll timer.
        final gesture = await tester.startGesture(const Offset(100, 300));
        await gesture.moveBy(const Offset(0, -80));
        await tester.pump();
        expect(scopeKey.currentState!.isScrollSamplingActive, isTrue);

        // Detach content mid-scroll (S4: must cancel _scrollTimer immediately).
        setHostState(() => showContent = false);
        await tester.pump();
        expect(scopeKey.currentState!.isScrollSamplingActive, isFalse);

        // Re-attach content, pause app, and ensure scroll notification while
        // paused does NOT start _scrollTimer (S4).
        setHostState(() => showContent = true);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        await gesture.moveBy(const Offset(0, -40));
        await tester.pump();
        expect(scopeKey.currentState!.isScrollSamplingActive, isFalse);

        await gesture.up();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        // Trigger a sample and unmount immediately mid-capture (S3).
        final sampleFuture = tester.runAsync(
          () => scopeKey.currentState!.sampleNow(),
        );
        await tester.pumpWidget(const SizedBox());
        await sampleFuture;
        await tester.pumpAndSettle();

        // Test GlassContentAwareBrightness: onBrightnessChanged unmounting the
        // widget synchronously must not crash on disposed _flip controller.
        var mountedChild = true;
        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                if (!mountedChild) return const SizedBox.shrink();
                return GlassContentAwareBrightness(
                  brightnessOverride: override,
                  onBrightnessChanged: (_) {
                    setState(() => mountedChild = false);
                  },
                  builder: (_, __, ___) =>
                      const SizedBox(width: 40, height: 20),
                );
              },
            ),
          ),
        );
        await tester.pump();
        override.value = Brightness.dark;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('S5: GlassMotionScope stream swaps', () {
    testWidgets(
      'stream A -> B -> null swap cancels old subscriptions cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final ctrlA = StreamController<double>.broadcast();
        final ctrlB = StreamController<double>.broadcast();
        addTearDown(() async {
          await ctrlA.close();
          await ctrlB.close();
        });

        Widget buildHost(Stream<double>? stream) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: GlassMotionScope(
              lightAngle: stream,
              child: const SizedBox(width: 40, height: 40),
            ),
          );
        }

        await tester.pumpWidget(buildHost(ctrlA.stream));
        expect(ctrlA.hasListener, isTrue);

        ctrlA.add(0.5);
        await tester.pump();

        await tester.pumpWidget(buildHost(ctrlB.stream));
        expect(ctrlA.hasListener, isFalse);
        expect(ctrlB.hasListener, isTrue);

        // Swap B -> null: must cancel & null _subscription cleanly.
        await tester.pumpWidget(buildHost(null));
        expect(ctrlB.hasListener, isFalse);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('S6: GlassAdaptiveScope config rebuild & stale callbacks', () {
    testWidgets(
      'rebuilding GlassAdaptiveScope config mid-callback ignores stale adapter '
      'and detaches timings cleanly on unmount',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        GlassQualityAdapter.warmupFrames = 3;
        GlassQualityAdapter.windowSize = 3;
        GlassQualityAdapter.degradeWindowCount = 2;
        GlassQualityAdapter.upgradeWindowCount = 2;
        GlassQualityAdapter.cooldownDuration = Duration.zero;
        GlassQualityAdapter.skipInitialFrames = 0;
        GlassQualityAdapter.skipStaticProbeForTesting = true;
        GlassQualityAdapter.clearSessionCache();
        addTearDown(() {
          GlassQualityAdapter.skipStaticProbeForTesting = false;
          GlassQualityAdapter.skipInitialFrames = 30;
          GlassQualityAdapter.warmupFrames = 60;
          GlassQualityAdapter.upgradeWindowCount = 10;
          GlassQualityAdapter.clearSessionCache();
        });

        final scopeKey = GlobalKey();
        final diagnostics = <GlassAdaptiveDiagnostic>[];
        late GlassAdaptiveScopeData seen;

        Widget buildScope(
            {required int targetFrameMs, required bool frostStep}) {
          return CupertinoApp(
            home: GlassAdaptiveScope(
              key: scopeKey,
              targetFrameMs: targetFrameMs,
              frostStep: frostStep,
              onDiagnostic: diagnostics.add,
              child: Builder(
                builder: (context) {
                  seen = GlassAdaptiveScopeData.of(context);
                  return const SizedBox(width: 60, height: 60);
                },
              ),
            ),
          );
        }

        List<ui.FrameTiming> frames(int count, int rasterUs) => List.generate(
              count,
              (_) => ui.FrameTiming(
                vsyncStart: 0,
                buildStart: 0,
                buildFinish: 0,
                rasterStart: 0,
                rasterFinish: rasterUs,
                rasterFinishWallTime: rasterUs,
              ),
            );

        await tester.pumpWidget(buildScope(targetFrameMs: 16, frostStep: true));
        final oldAdapter =
            (scopeKey.currentState! as dynamic).adapter as GlassQualityAdapter;

        // Queue stale _onWarmupComplete & _onFrostChanged(false) post-frame
        // callbacks on oldAdapter, then replace the adapter BEFORE draining.
        oldAdapter.simulateFrameTimings(frames(3, 5000));
        oldAdapter.simulateFrameTimings(frames(6, 30000));
        expect(oldAdapter.frostEnabled, isFalse);

        await tester.pumpWidget(
          buildScope(targetFrameMs: 8, frostStep: false),
        );
        await tester.pump();
        await tester.pump();

        // Stale post-frame callbacks from oldAdapter must be ignored:
        // new adapter starts with frostEnabled = true and zero diagnostics.
        expect(seen.frostEnabled, isTrue);
        expect(diagnostics, isEmpty);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('Clean Batch 3C scopes, routes & physics controllers', () {
    testWidgets(
      'GlassPageRoute push/pop mid-transition and GlassSwipeActionScope unmount cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassSwipeActionScope(
              child: GlassPage(
                child: Builder(
                  builder: (context) => CupertinoButton(
                    onPressed: () {
                      Navigator.of(context).push<void>(
                        GlassPageRoute<void>(
                          builder: (_) => const GlassPage(
                            child: Center(child: Text('Second')),
                          ),
                        ),
                      );
                    },
                    child: const Text('Push'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Push'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Unmount mid-route transition.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'GlassMorphController, SingleSpringController, OffsetSpringController, '
      'and IndicatorJellyBuilder dispose cleanly mid-flight',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final morph = GlassMorphController(vsync: tester);
        final single = SingleSpringController(
          vsync: tester,
          spring: GlassSpring.snappy(),
          initialValue: 0.0,
        );
        final offset = OffsetSpringController(
          vsync: tester,
          spring: GlassSpring.snappy(),
          initialValue: Offset.zero,
        );

        morph.open();
        single.animateTo(1.0);
        offset.animateTo(const Offset(50, -30));

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: IndicatorJellyBuilder(
              target: 2.0,
              lead: 0.5,
              itemCount: 4,
              dragging: true,
              builder: (_, shape, child) =>
                  SizedBox(width: 60, height: 40, child: child),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 32));

        // Dispose controllers and unmount IndicatorJellyBuilder mid-flight.
        morph.dispose();
        single.dispose();
        offset.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });
}

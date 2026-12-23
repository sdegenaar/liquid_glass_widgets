// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:ui' show FrameTiming;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_frost_budget.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_scroll_edge_budget.dart';
import 'package:liquid_glass_widgets/theme/glass_theme_helpers.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';

List<FrameTiming> _frames(int count, int rasterUs) => List.generate(
      count,
      (_) => FrameTiming(
        vsyncStart: 0,
        buildStart: 0,
        buildFinish: 0,
        rasterStart: 0,
        rasterFinish: rasterUs,
        rasterFinishWallTime: rasterUs,
      ),
    );

void main() {
  setUp(() {
    GlassQualityAdapter.warmupFrames = 3;
    GlassQualityAdapter.windowSize = 3;
    GlassQualityAdapter.degradeWindowCount = 2;
    GlassQualityAdapter.upgradeWindowCount = 2;
    GlassQualityAdapter.cooldownDuration = Duration.zero;
    GlassQualityAdapter.skipInitialFrames = 0;
    GlassQualityAdapter.skipStaticProbeForTesting = true;
    GlassQualityAdapter.clearSessionCache();
  });

  tearDown(() {
    GlassQualityAdapter.skipStaticProbeForTesting = false;
    GlassQualityAdapter.skipInitialFrames = 30;
    GlassQualityAdapter.warmupFrames = 60;
    GlassQualityAdapter.windowSize = 120;
    GlassQualityAdapter.degradeWindowCount = 2;
    GlassQualityAdapter.upgradeWindowCount = 10;
    GlassQualityAdapter.cooldownDuration = const Duration(seconds: 8);
    GlassQualityAdapter.clearSessionCache();
  });

  void overBudget(GlassQualityAdapter adapter) {
    adapter.simulateFrameTimings(_frames(6, 30000));
  }

  void underBudget(GlassQualityAdapter adapter) {
    adapter.simulateFrameTimings(_frames(6, 2000));
  }

  group('GlassQualityAdapter scroll-edge blur ladder (#702)', () {
    test('sheds scroll-edge blur before frost and quality tiers, recovers last',
        () {
      final events = <Object>[];
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        frostStep: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, to) => events.add(to),
        onFrostChanged: (enabled) => events.add(enabled ? 'frost' : 'no frost'),
        onScrollEdgeBlurChanged: (enabled) =>
            events.add(enabled ? 'edge blur' : 'no edge blur'),
      );

      // Fast warm-up settles at premium with frost and edge blur on.
      adapter.simulateFrameTimings(_frames(3, 5000));
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isTrue);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);

      // Step down 1: scroll-edge blur off; premium + frost remain intact.
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isTrue);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Step down 2: frost off; premium remains intact.
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isFalse);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Step down 3: standard.
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Step down 4: minimal.
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.minimal);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      expect(events, [
        'no edge blur',
        'no frost',
        GlassQuality.standard,
        GlassQuality.minimal,
      ]);

      // Recovery walks the exact reverse order: glass before peripheral blur.
      events.clear();

      underBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      underBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isFalse);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      underBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isTrue);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      underBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isTrue);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);

      expect(events, [
        GlassQuality.standard,
        GlassQuality.premium,
        'frost',
        'edge blur',
      ]);
    });

    test('skips scroll-edge blur step when no blur overlay is active', () {
      final events = <Object>[];
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => false,
        onQualityChanged: (_, to) => events.add(to),
        onScrollEdgeBlurChanged: (enabled) =>
            events.add(enabled ? 'edge blur' : 'no edge blur'),
      );

      adapter.simulateFrameTimings(_frames(3, 5000));

      // Drops directly from premium -> standard without burning a no-op step.
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);

      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.minimal);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      expect(events, [GlassQuality.standard, GlassQuality.minimal]);
    });

    test('sheds blur while keeping standard when blur mounts mid-session', () {
      var blurActive = false;
      final events = <Object>[];
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => blurActive,
        onQualityChanged: (_, to) => events.add(to),
        onScrollEdgeBlurChanged: (enabled) =>
            events.add(enabled ? 'edge blur' : 'no edge blur'),
      );

      adapter.simulateFrameTimings(_frames(3, 5000));
      overBudget(adapter); // No blur mounted -> steps directly to standard.
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);

      // User navigates to a screen with GlassScrollEdgeStyle.blur.
      blurActive = true;
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Only drops to minimal if frames stay over budget without blur.
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.minimal);
      expect(events, [
        GlassQuality.standard,
        'no edge blur',
        GlassQuality.minimal,
      ]);
    });

    test(
        'works when maxQuality is standard (degrades and recovers at standard)',
        () {
      final events = <Object>[];
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.standard,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, to) => events.add(to),
        onScrollEdgeBlurChanged: (enabled) =>
            events.add(enabled ? 'edge blur' : 'no edge blur'),
      );

      adapter.simulateFrameTimings(_frames(3, 5000));
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);

      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      underBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);

      expect(events, ['no edge blur', 'edge blur']);
    });

    test('sheds blur even when minQuality is standard or premium', () {
      final stdFloor = GlassQualityAdapter(
        minQuality: GlassQuality.standard,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, __) {},
      );
      stdFloor.simulateFrameTimings(_frames(3, 5000));
      overBudget(stdFloor);
      expect(stdFloor.currentQuality, GlassQuality.premium);
      expect(stdFloor.scrollEdgeBlurEnabled, isFalse);

      overBudget(stdFloor);
      expect(stdFloor.currentQuality, GlassQuality.standard);
      expect(stdFloor.scrollEdgeBlurEnabled, isFalse);

      // Recovery: standard -> premium -> edge blur on.
      underBudget(stdFloor);
      expect(stdFloor.currentQuality, GlassQuality.premium);
      expect(stdFloor.scrollEdgeBlurEnabled, isFalse);

      underBudget(stdFloor);
      expect(stdFloor.currentQuality, GlassQuality.premium);
      expect(stdFloor.scrollEdgeBlurEnabled, isTrue);

      // Locked at premium floor still sheds blur.
      final premFloor = GlassQualityAdapter(
        minQuality: GlassQuality.premium,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, __) {},
      );
      premFloor.simulateFrameTimings(_frames(3, 5000));
      overBudget(premFloor);
      expect(premFloor.currentQuality, GlassQuality.premium);
      expect(premFloor.scrollEdgeBlurEnabled, isFalse);
    });

    test('never re-enables blur when locked at maxQuality: minimal', () {
      var blurEvents = 0;
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.minimal,
        initialQuality: GlassQuality.minimal,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, __) {},
        onScrollEdgeBlurChanged: (_) => blurEvents++,
      );
      adapter.start();
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      underBudget(adapter);
      underBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.minimal);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);
      expect(blurEvents, 0);
      adapter.stop();
    });

    test('Phase 2 warm-up sheds active blur in middle band before frost/tier',
        () {
      final events = <Object>[];
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        frostStep: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, to) => events.add(to),
        onFrostChanged: (e) => events.add(e ? 'frost' : 'no frost'),
        onScrollEdgeBlurChanged: (e) =>
            events.add(e ? 'edge blur' : 'no edge blur'),
      );

      // Borderline P75 (24 ms, between 20 and 28 ms): drop blur first, keep
      // premium + frost.
      adapter.simulateFrameTimings(_frames(3, 24000));
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isTrue);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);
      expect(events, ['no edge blur']);
      expect(GlassQualityAdapter.sessionSettledScrollEdgeBlurEnabled, isFalse);
    });

    test('Phase 2 severe jank (> 28 ms) under minQuality: standard drops both',
        () {
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.standard,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, __) {},
      );

      adapter.simulateFrameTimings(_frames(3, 35000));
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);
    });

    test('reset() re-warmup restores blur on cool recovery only if allowStepUp',
        () {
      for (final allowStepUp in [true, false]) {
        GlassQualityAdapter.clearSessionCache();
        final adapter = GlassQualityAdapter(
          minQuality: GlassQuality.minimal,
          maxQuality: GlassQuality.premium,
          targetFrameMs: 16,
          allowStepUp: allowStepUp,
          hasActiveScrollEdgeBlur: () => true,
          onQualityChanged: (_, __) {},
        );
        adapter.simulateFrameTimings(_frames(3, 24000)); // drops blur
        expect(adapter.scrollEdgeBlurEnabled, isFalse);

        adapter.reset();
        adapter.simulateFrameTimings(_frames(3, 6000)); // cooled down
        expect(adapter.scrollEdgeBlurEnabled, allowStepUp);
      }
    });

    test('reset() re-warmup does not restore blur while frostStep frost is off',
        () {
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        allowStepUp: true,
        frostStep: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, __) {},
      );
      adapter.simulateFrameTimings(_frames(3, 5000)); // warmup: premium
      overBudget(adapter); // blur off
      overBudget(adapter); // frost off
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.frostEnabled, isFalse);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Re-warmup on resume while frost is still off must keep blur off so
      // frost recovers before peripheral blur.
      adapter.reset();
      adapter.simulateFrameTimings(_frames(3, 5000));
      expect(adapter.frostEnabled, isFalse);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Phase 3 recovers frost first, then scroll-edge blur.
      underBudget(adapter);
      expect(adapter.frostEnabled, isTrue);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      underBudget(adapter);
      expect(adapter.scrollEdgeBlurEnabled, isTrue);
    });

    test('updateDisplayRefreshRate preserves degraded scroll-edge blur state',
        () {
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        displayRefreshRate: 60.0,
        allowStepUp: true,
        hasActiveScrollEdgeBlur: () => true,
        onQualityChanged: (_, __) {},
      );
      adapter.simulateFrameTimings(_frames(3, 5000));
      overBudget(adapter);
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Switch 60 -> 120 Hz: degraded blur state stays intact.
      adapter.updateDisplayRefreshRate(
        displayRefreshRate: 120.0,
        targetFrameMs: 16,
        warmupPremiumThresholdMs: 20.0,
        warmupStandardThresholdMs: 28.0,
      );
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(adapter.scrollEdgeBlurEnabled, isFalse);

      // Two 120 Hz fast windows (effectiveWindowSize = 6 -> 12 frames) recover.
      adapter.simulateFrameTimings(_frames(12, 2000));
      expect(adapter.scrollEdgeBlurEnabled, isTrue);
    });
  });

  group('GlassAdaptiveScope + GlassScrollEdgeEffect widget integration (#702)',
      () {
    testWidgets(
      'degrading scroll-edge blur keeps premium glass, skips onQualityChanged, '
      'and triggers zero rebuilds on sibling glass consumers',
      (tester) async {
        final scopeKey = GlobalKey();
        final qualityChanges = <(GlassQuality, GlassQuality)>[];
        var glassConsumerBuilds = 0;
        var frostConsumerBuilds = 0;
        final logs = <String>[];
        final prevDebugPrint = debugPrint;
        debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
        try {
          await tester.pumpWidget(
            CupertinoApp(
              home: GlassAdaptiveScope(
                key: scopeKey,
                allowStepUp: true,
                debugLogDiagnostics: true,
                onQualityChanged: (from, to) => qualityChanges.add((from, to)),
                child: Column(
                  children: [
                    Builder(
                      builder: (context) {
                        glassConsumerBuilds++;
                        GlassAdaptiveScopeData.of(context);
                        return const SizedBox(height: 10);
                      },
                    ),
                    Builder(
                      builder: (context) {
                        frostConsumerBuilds++;
                        GlassFrostBudget.frostEnabledOf(context);
                        return const SizedBox(height: 10);
                      },
                    ),
                    const Expanded(
                      child: GlassScrollEdgeEffect(
                        style: GlassScrollEdgeStyle.blur,
                        fadeColor: Color(0xFF112233),
                        child: SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();

          // ignore: avoid_dynamic_calls
          final adapter = (scopeKey.currentState! as dynamic).adapter
              as GlassQualityAdapter;

          // Warm-up completes cleanly at premium (phase: warmup -> runtime).
          adapter.simulateFrameTimings(_frames(3, 5000));
          await tester.pumpAndSettle();
          expect(find.byType(ProgressiveBlur), findsNWidgets(2));

          // Reset build counters once settled in Phase 3 runtime.
          final glassBuildsBefore = glassConsumerBuilds;
          final frostBuildsBefore = frostConsumerBuilds;

          // Sustained over-budget frames shed scroll-edge blur ONLY.
          overBudget(adapter);
          await tester.pumpAndSettle();

          expect(adapter.currentQuality, GlassQuality.premium);
          expect(qualityChanges, isEmpty);
          expect(find.byType(ProgressiveBlur), findsNothing);
          expect(glassConsumerBuilds, glassBuildsBefore);
          expect(frostConsumerBuilds, frostBuildsBefore);
          expect(logs.any((l) => l.contains('scroll-edge blur off')), isTrue);

          // Sustained under-budget frames restore scroll-edge blur with zero
          // rebuilds of sibling glass consumers.
          underBudget(adapter);
          await tester.pumpAndSettle();

          expect(find.byType(ProgressiveBlur), findsNWidgets(2));
          expect(qualityChanges, isEmpty);
          expect(glassConsumerBuilds, glassBuildsBefore);
          expect(frostConsumerBuilds, frostBuildsBefore);
          expect(logs.any((l) => l.contains('scroll-edge blur on')), isTrue);
        } finally {
          // Restored inside the test body because Flutter 3.41's binding
          // verifies debugPrint invariants before addTearDown runs.
          debugPrint = prevDebugPrint;
        }
      },
    );

    testWidgets(
      'GlassScaffold(edgeStyle: .blur) degrades edge to .soft while preserving '
      'premium glass quality',
      (tester) async {
        final scopeKey = GlobalKey();
        final qualityChanges = <(GlassQuality, GlassQuality)>[];
        late GlassQuality resolvedBarQuality;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassAdaptiveScope(
              key: scopeKey,
              onQualityChanged: (from, to) => qualityChanges.add((from, to)),
              child: GlassScaffold(
                edgeStyle: GlassScrollEdgeStyle.blur,
                appBar: GlassAppBar(
                  title: Builder(
                    builder: (context) {
                      resolvedBarQuality = GlassThemeHelpers.resolveQuality(
                        context,
                        fallback: GlassQuality.premium,
                      );
                      return const Text('Feed');
                    },
                  ),
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(ProgressiveBlur), findsOneWidget);
        expect(resolvedBarQuality, GlassQuality.premium);

        // ignore: avoid_dynamic_calls
        final adapter =
            (scopeKey.currentState! as dynamic).adapter as GlassQualityAdapter;
        adapter.simulateFrameTimings(_frames(3, 5000));
        overBudget(adapter);
        await tester.pumpAndSettle();

        expect(find.byType(ProgressiveBlur), findsNothing);
        expect(resolvedBarQuality, GlassQuality.premium);
        expect(qualityChanges, isEmpty);
      },
    );

    testWidgets(
      'active blur tracker unregisters on style change, inactive IndexedStack '
      'branch, offstage Navigator route, and dispose',
      (tester) async {
        late GlassScrollEdgeBlurTracker tracker;
        final navKey = GlobalKey<NavigatorState>();

        Widget buildTree({
          required GlassScrollEdgeStyle style,
          required int stackIndex,
          required bool fadeTop,
          required bool fadeBottom,
        }) {
          return CupertinoApp(
            navigatorKey: navKey,
            home: GlassAdaptiveScope(
              child: Builder(
                builder: (context) {
                  tracker = GlassScrollEdgeBudget.trackerOf(context)!;
                  return IndexedStack(
                    index: stackIndex,
                    children: [
                      GlassScrollEdgeEffect(
                        style: style,
                        fadeTop: fadeTop,
                        fadeBottom: fadeBottom,
                        child: const SizedBox.expand(),
                      ),
                      const SizedBox.expand(),
                    ],
                  );
                },
              ),
            ),
          );
        }

        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.blur,
            stackIndex: 0,
            fadeTop: true,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 1);

        // Switching IndexedStack tab hides the blur strip -> unregisters.
        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.blur,
            stackIndex: 1,
            fadeTop: true,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 0);

        // Switching back re-registers.
        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.blur,
            stackIndex: 0,
            fadeTop: true,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 1);

        // Turning off both fade edges unregisters.
        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.blur,
            stackIndex: 0,
            fadeTop: false,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 0);

        // Turning blur back on re-registers.
        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.blur,
            stackIndex: 0,
            fadeTop: true,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 1);

        // Switching to soft style unregisters.
        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.soft,
            stackIndex: 0,
            fadeTop: true,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 0);

        // Back to blur, then push an opaque route on top -> offstage unregisters.
        await tester.pumpWidget(
          buildTree(
            style: GlassScrollEdgeStyle.blur,
            stackIndex: 0,
            fadeTop: true,
            fadeBottom: false,
          ),
        );
        expect(tracker.activeCount, 1);

        navKey.currentState!.push(
          CupertinoPageRoute<void>(
            builder: (_) => const SizedBox.expand(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tracker.activeCount, 0);

        // Popping returns to the blur route -> re-registers.
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(tracker.activeCount, 1);

        // Unmounting disposes cleanly -> count returns to 0.
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tracker.activeCount, 0);
      },
    );

    testWidgets(
      'nested GlassAdaptiveScopes isolate trackers and reparenting transfers '
      'registration cleanly',
      (tester) async {
        late GlassScrollEdgeBlurTracker outerTracker;
        late GlassScrollEdgeBlurTracker innerTracker;
        final effectKey = GlobalKey();

        Widget buildTree({required bool inInner}) {
          final effect = GlassScrollEdgeEffect(
            key: effectKey,
            style: GlassScrollEdgeStyle.blur,
            child: const SizedBox.expand(),
          );
          return CupertinoApp(
            home: GlassAdaptiveScope(
              child: Builder(
                builder: (outerCtx) {
                  outerTracker = GlassScrollEdgeBudget.trackerOf(outerCtx)!;
                  return Column(
                    children: [
                      if (!inInner) Expanded(child: effect),
                      Expanded(
                        child: GlassAdaptiveScope(
                          child: Builder(
                            builder: (innerCtx) {
                              innerTracker =
                                  GlassScrollEdgeBudget.trackerOf(innerCtx)!;
                              return inInner ? effect : const SizedBox.shrink();
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        }

        await tester.pumpWidget(buildTree(inInner: true));
        expect(outerTracker.activeCount, 0);
        expect(innerTracker.activeCount, 1);

        // Reparent the same widget from inner scope to outer scope.
        await tester.pumpWidget(buildTree(inInner: false));
        expect(outerTracker.activeCount, 1);
        expect(innerTracker.activeCount, 0);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(outerTracker.activeCount, 0);
        expect(innerTracker.activeCount, 0);
      },
    );

    testWidgets(
      'session cache restores degraded scroll-edge blur without 1-frame flash '
      'and display refresh rate changes preserve it',
      (tester) async {
        tester.view.display.refreshRate = 60.0;
        addTearDown(tester.view.display.resetRefreshRate);

        final scopeKey1 = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassAdaptiveScope(
              key: scopeKey1,
              child: const GlassScrollEdgeEffect(
                style: GlassScrollEdgeStyle.blur,
                fadeColor: Color(0xFF112233),
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        // ignore: avoid_dynamic_calls
        final adapter1 =
            (scopeKey1.currentState! as dynamic).adapter as GlassQualityAdapter;

        // Borderline warm-up sheds blur while staying at premium.
        adapter1.simulateFrameTimings(_frames(3, 24000));
        await tester.pumpAndSettle();
        expect(adapter1.currentQuality, GlassQuality.premium);
        expect(find.byType(ProgressiveBlur), findsNothing);

        // Refresh-rate switch 60 -> 120 Hz preserves degraded blur state.
        tester.view.display.refreshRate = 120.0;
        tester.binding.handleMetricsChanged();
        await tester.pump();
        expect(adapter1.scrollEdgeBlurEnabled, isFalse);
        expect(find.byType(ProgressiveBlur), findsNothing);

        // Fresh scope mounted in the same session seeds directly with blur off.
        final scopeKey2 = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassAdaptiveScope(
              key: scopeKey2,
              child: const GlassScrollEdgeEffect(
                style: GlassScrollEdgeStyle.blur,
                fadeColor: Color(0xFF112233),
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        expect(find.byType(ProgressiveBlur), findsNothing);
      },
    );

    testWidgets(
      'fresh scope does not desync with adapter when only an initialQuality '
      'scope degraded scroll-edge blur (no sessionSettledQuality)',
      (tester) async {
        final scopeKey1 = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassAdaptiveScope(
              key: scopeKey1,
              initialQuality: GlassQuality.premium,
              child: const GlassScrollEdgeEffect(
                style: GlassScrollEdgeStyle.blur,
                fadeColor: Color(0xFF112233),
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        // ignore: avoid_dynamic_calls
        final adapter1 =
            (scopeKey1.currentState! as dynamic).adapter as GlassQualityAdapter;
        overBudget(adapter1);
        await tester.pumpAndSettle();
        expect(adapter1.scrollEdgeBlurEnabled, isFalse);
        expect(GlassQualityAdapter.sessionSettledQuality, isNull);
        expect(
            GlassQualityAdapter.sessionSettledScrollEdgeBlurEnabled, isFalse);

        // New scope with initialQuality: null enters fresh Phase 2 warmup:
        // widget budget and adapter must both start with blur enabled.
        final scopeKey2 = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassAdaptiveScope(
              key: scopeKey2,
              child: const GlassScrollEdgeEffect(
                style: GlassScrollEdgeStyle.blur,
                fadeColor: Color(0xFF112233),
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        // ignore: avoid_dynamic_calls
        final adapter2 =
            (scopeKey2.currentState! as dynamic).adapter as GlassQualityAdapter;
        expect(adapter2.scrollEdgeBlurEnabled, isTrue);
        expect(find.byType(ProgressiveBlur), findsNWidgets(2));
      },
    );
  });
}

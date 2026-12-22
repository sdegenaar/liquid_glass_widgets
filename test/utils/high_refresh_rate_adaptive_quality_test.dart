// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:ui' show FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';

FrameTiming _timing(int rasterUs) => FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: 0,
      rasterStart: 0,
      rasterFinish: rasterUs,
      rasterFinishWallTime: rasterUs,
    );

List<FrameTiming> _frames(int count, int rasterUs) =>
    List.generate(count, (_) => _timing(rasterUs));

void main() {
  setUp(() {
    GlassQualityAdapter.skipInitialFrames = 0;
    GlassQualityAdapter.warmupFrames = 10;
    GlassQualityAdapter.windowSize = 10;
    GlassQualityAdapter.degradeWindowCount = 2;
    GlassQualityAdapter.upgradeWindowCount = 10;
    GlassQualityAdapter.cooldownDuration = Duration.zero;
    GlassQualityAdapter.skipStaticProbeForTesting = true;
    GlassQualityAdapter.clearSessionCache();
    GlassPerformanceMonitor.stop();
    GlassPerformanceMonitor.reset();
    GlassPerformanceMonitor.rasterBudget = const Duration(milliseconds: 16);
    GlassPerformanceMonitor.sustainedFrameThreshold = 60;
  });

  tearDown(() {
    GlassQualityAdapter.skipStaticProbeForTesting = false;
    GlassQualityAdapter.skipInitialFrames = 30;
    GlassQualityAdapter.warmupFrames = 60;
    GlassQualityAdapter.windowSize = 120;
    GlassQualityAdapter.degradeWindowCount = 2;
    GlassQualityAdapter.cooldownDuration = const Duration(seconds: 8);
    GlassQualityAdapter.clearSessionCache();
    GlassPerformanceMonitor.stop();
    GlassPerformanceMonitor.reset();
    GlassPerformanceMonitor.rasterBudget = const Duration(milliseconds: 16);
    GlassPerformanceMonitor.sustainedFrameThreshold = 60;
  });

  group('GlassQualityAdapter displayRefreshRate window scaling (#650)', () {
    test(
        'scales skip, warmup, and runtime window counts to preserve wall-clock duration',
        () {
      GlassQualityAdapter.skipInitialFrames = 30;
      GlassQualityAdapter.warmupFrames = 60;
      GlassQualityAdapter.windowSize = 120;

      final a60 = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        displayRefreshRate: 60.0,
        allowStepUp: true,
        onQualityChanged: (_, __) {},
      );
      expect(a60.effectiveSkipInitialFrames, equals(30));
      expect(a60.effectiveWarmupFrames, equals(60));
      expect(a60.effectiveWindowSize, equals(120));

      final a120 = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 8,
        displayRefreshRate: 120.0,
        allowStepUp: true,
        onQualityChanged: (_, __) {},
      );
      expect(a120.effectiveSkipInitialFrames, equals(60));
      expect(a120.effectiveWarmupFrames, equals(120));
      expect(a120.effectiveWindowSize, equals(240));

      final a144 = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 7,
        displayRefreshRate: 144.0,
        allowStepUp: true,
        onQualityChanged: (_, __) {},
      );
      expect(a144.effectiveSkipInitialFrames, equals(72));
      expect(a144.effectiveWarmupFrames, equals(144));
      expect(a144.effectiveWindowSize, equals(288));

      // Non-positive / non-finite refresh rates safely default to 60 Hz.
      final bad = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        displayRefreshRate: double.nan,
        allowStepUp: true,
        onQualityChanged: (_, __) {},
      );
      expect(bad.displayRefreshRate, equals(60.0));
      expect(bad.effectiveWindowSize, equals(120));
    });

    test(
        '120 Hz adapter requires 2x frames before degrading, preventing premature demotion on short bursts',
        () {
      final changes = <(GlassQuality, GlassQuality)>[];
      final adapter = GlassQualityAdapter(
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 8,
        displayRefreshRate: 120.0,
        warmupPremiumThresholdMs: 10.0,
        warmupStandardThresholdMs: 14.0,
        allowStepUp: true,
        onQualityChanged: (from, to) => changes.add((from, to)),
      );

      // Warmup at 120 Hz needs 10 * 2 = 20 frames (not 10).
      adapter.simulateFrameTimings(_frames(10, 5000));
      expect(adapter.phase, AdaptivePhase.warmup);
      adapter.simulateFrameTimings(_frames(10, 5000));
      expect(adapter.phase, AdaptivePhase.runtime);
      expect(adapter.currentQuality, GlassQuality.premium);

      // 20 over-budget frames (15 ms > 8 * 1.5 = 12 ms) fills only ONE 120 Hz
      // window (effectiveWindowSize = 20), whereas 60 Hz would have degraded.
      adapter.simulateFrameTimings(_frames(20, 15000));
      expect(adapter.currentQuality, GlassQuality.premium);
      expect(changes, isEmpty);

      // A second sustained over-budget window triggers degradation cleanly.
      adapter.simulateFrameTimings(_frames(20, 15000));
      expect(adapter.currentQuality, GlassQuality.standard);
      expect(changes, equals([(GlassQuality.premium, GlassQuality.standard)]));
    });
  });

  group('GlassAdaptiveScope display refresh rate adaptation (#650)', () {
    testWidgets(
        'default scope keeps 60 Hz frame budget on 120 Hz while still scaling wall-clock windows',
        (tester) async {
      tester.view.display.refreshRate = 120.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.pumpWidget(
        const MaterialApp(
          home: GlassAdaptiveScope(
            child: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
      final adapter = state.adapter as GlassQualityAdapter;

      // Wall-clock sampling window automatically scales to 120 Hz (2x frames)
      // while targetFrameMs and warmup thresholds stay non-breaking at 16/20/28.
      expect(adapter.displayRefreshRate, equals(120.0));
      expect(adapter.effectiveWindowSize, equals(20));
      expect(adapter.targetFrameMs, equals(16));
      expect(adapter.warmupPremiumThresholdMs, equals(20.0));
      expect(adapter.warmupStandardThresholdMs, equals(28.0));
    });

    testWidgets(
        'adaptToDisplayRefreshRate: true targets 120 Hz with additive warmup headroom',
        (tester) async {
      tester.view.display.refreshRate = 120.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.pumpWidget(
        const MaterialApp(
          home: GlassAdaptiveScope(
            adaptToDisplayRefreshRate: true,
            child: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
      final adapter = state.adapter as GlassQualityAdapter;

      expect(adapter.displayRefreshRate, equals(120.0));
      expect(adapter.targetFrameMs, equals(8));
      expect(adapter.warmupPremiumThresholdMs, closeTo(12.0, 1e-6));
      expect(adapter.warmupStandardThresholdMs, closeTo(20.0, 1e-6));
    });

    testWidgets(
        'adaptToDisplayRefreshRate: true targets 144 Hz with additive warmup headroom',
        (tester) async {
      tester.view.display.refreshRate = 144.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.pumpWidget(
        MaterialApp(
          home: LiquidGlassWidgets.wrap(
            adaptiveQuality: true,
            adaptiveConfig: const GlassAdaptiveScopeConfig(
              adaptToDisplayRefreshRate: true,
            ),
            child: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
      final adapter = state.adapter as GlassQualityAdapter;

      expect(adapter.displayRefreshRate, equals(144.0));
      expect(adapter.targetFrameMs, equals(7));
      expect(adapter.warmupPremiumThresholdMs, closeTo(11.0, 1e-6));
      expect(adapter.warmupStandardThresholdMs, closeTo(19.0, 1e-6));
    });

    testWidgets('preserves explicit caller overrides on 120 Hz display',
        (tester) async {
      tester.view.display.refreshRate = 120.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.pumpWidget(
        const MaterialApp(
          home: GlassAdaptiveScope(
            adaptToDisplayRefreshRate: true,
            targetFrameMs: 12,
            warmupPremiumThresholdMs: 15.0,
            warmupStandardThresholdMs: 22.0,
            child: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
      final adapter = state.adapter as GlassQualityAdapter;

      expect(adapter.targetFrameMs, equals(12));
      expect(adapter.warmupPremiumThresholdMs, equals(15.0));
      expect(adapter.warmupStandardThresholdMs, equals(22.0));
      expect(adapter.displayRefreshRate, equals(120.0));
    });

    testWidgets(
        'responds cleanly when display refresh rate changes dynamically (60 -> 120 Hz)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.pumpWidget(
        const MaterialApp(
          home: GlassAdaptiveScope(
            adaptToDisplayRefreshRate: true,
            child: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
      expect((state.adapter as GlassQualityAdapter).targetFrameMs, equals(16));

      // Simulate dragging the app window from a 60 Hz monitor to a 120 Hz panel.
      tester.view.display.refreshRate = 120.0;
      tester.binding.handleMetricsChanged();
      await tester.pump();

      final updated = state.adapter as GlassQualityAdapter;
      expect(updated.displayRefreshRate, equals(120.0));
      expect(updated.targetFrameMs, equals(8));
      expect(updated.warmupPremiumThresholdMs, closeTo(12.0, 1e-6));
      expect(tester.takeException(), isNull);
    });

    for (final changeRefreshRate in [false, true]) {
      testWidgets(
          'recovers from degraded minimal back to standard after refresh rate change: $changeRefreshRate (#700)',
          (tester) async {
        tester.view.display.refreshRate = 60.0;
        addTearDown(tester.view.display.resetRefreshRate);

        late GlassQuality quality;
        final changes = <(GlassQuality, GlassQuality)>[];
        final diagnostics = <GlassAdaptiveDiagnostic>[];

        await tester.pumpWidget(
          GlassAdaptiveScope(
            initialQuality: GlassQuality.standard,
            maxQuality: GlassQuality.standard,
            allowStepUp: true,
            onQualityChanged: (from, to) => changes.add((from, to)),
            onDiagnostic: diagnostics.add,
            child: Builder(
              builder: (context) {
                quality = GlassAdaptiveScopeData.of(context).effectiveQuality;
                return const SizedBox();
              },
            ),
          ),
        );
        expect(quality, GlassQuality.standard);

        Future<void> emitFrames(int count, {required int rasterMs}) async {
          tester.binding.platformDispatcher.onReportTimings
              ?.call(_frames(count, rasterMs * 1000));
          await tester.pump();
          await tester.pump();
        }

        // 2 over-budget windows at 60 Hz (windowSize = 10) degrade to minimal.
        await emitFrames(20, rasterMs: 40);
        expect(quality, GlassQuality.minimal);
        expect(
            changes, equals([(GlassQuality.standard, GlassQuality.minimal)]));

        if (changeRefreshRate) {
          tester.view.display.refreshRate = 120.0;
          await tester.pump();
          await tester.pump();

          final state =
              tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
          final adapter = state.adapter as GlassQualityAdapter;
          expect(adapter.displayRefreshRate, equals(120.0));

          // Refresh-rate change must preserve degraded state with zero
          // spurious callbacks or diagnostics.
          expect(quality, GlassQuality.minimal);
          expect(changes.length, equals(1));
          expect(diagnostics.length, equals(1));
        }

        // 10 under-budget windows at the active refresh rate (100 frames at
        // 60 Hz, 200 frames at 120 Hz) recover cleanly back to standard.
        await emitFrames(changeRefreshRate ? 200 : 100, rasterMs: 1);
        expect(quality, GlassQuality.standard);
        expect(
          changes,
          equals([
            (GlassQuality.standard, GlassQuality.minimal),
            (GlassQuality.minimal, GlassQuality.standard),
          ]),
        );
      });
    }

    testWidgets(
        'default config recovers premium after warm-up, degradation, and 60 -> 120 Hz switch (#700)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      late GlassQuality quality;
      await tester.pumpWidget(
        GlassAdaptiveScope(
          allowStepUp: true,
          child: Builder(
            builder: (context) {
              quality = GlassAdaptiveScopeData.of(context).effectiveQuality;
              return const SizedBox();
            },
          ),
        ),
      );

      Future<void> emitFrames(int count, {required int rasterMs}) async {
        tester.binding.platformDispatcher.onReportTimings
            ?.call(_frames(count, rasterMs * 1000));
        await tester.pump();
        await tester.pump();
      }

      // Warm-up settles at premium (10 frames at 60 Hz).
      await emitFrames(10, rasterMs: 4);
      expect(quality, GlassQuality.premium);

      // Degrade to standard (2 windows of 10 frames at 60 Hz).
      await emitFrames(20, rasterMs: 40);
      expect(quality, GlassQuality.standard);

      // Refresh rate switches 60 -> 120 Hz while degraded.
      tester.view.display.refreshRate = 120.0;
      tester.binding.handleMetricsChanged();
      await tester.pump();

      // Sustained fast frames at 120 Hz (10 windows × 20 frames) recover premium.
      await emitFrames(200, rasterMs: 2);
      expect(quality, GlassQuality.premium);
    });

    testWidgets(
        'frostStep recovers frostEnabled after 60 -> 120 Hz switch while frost is off (#700)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      late GlassAdaptiveScopeData data;
      await tester.pumpWidget(
        GlassAdaptiveScope(
          frostStep: true,
          allowStepUp: true,
          child: Builder(
            builder: (context) {
              data = GlassAdaptiveScopeData.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      Future<void> emitFrames(int count, {required int rasterMs}) async {
        tester.binding.platformDispatcher.onReportTimings
            ?.call(_frames(count, rasterMs * 1000));
        await tester.pump();
        await tester.pump();
      }

      // Warm-up settles at premium with frost on.
      await emitFrames(10, rasterMs: 4);
      expect(data.effectiveQuality, GlassQuality.premium);
      expect(data.frostEnabled, isTrue);

      // First step down with frostStep turns frost off while keeping premium.
      await emitFrames(20, rasterMs: 40);
      expect(data.effectiveQuality, GlassQuality.premium);
      expect(data.frostEnabled, isFalse);

      // Display refresh rate switches 60 -> 120 Hz while frost is off.
      tester.view.display.refreshRate = 120.0;
      tester.binding.handleMetricsChanged();
      await tester.pump();
      expect(data.effectiveQuality, GlassQuality.premium);
      expect(data.frostEnabled, isFalse);

      // Sustained fast frames at 120 Hz recover frost cleanly.
      await emitFrames(200, rasterMs: 2);
      expect(data.effectiveQuality, GlassQuality.premium);
      expect(data.frostEnabled, isTrue);
    });

    testWidgets(
        'refresh rate change during Phase 2 warm-up stays in warm-up instead of skipping it (#700)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.pumpWidget(
        const GlassAdaptiveScope(
          adaptToDisplayRefreshRate: true,
          child: SizedBox.shrink(),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(GlassAdaptiveScope)) as dynamic;
      final adapter = state.adapter as GlassQualityAdapter;

      // Feed 5 of 10 warmup frames at 60 Hz.
      tester.binding.platformDispatcher.onReportTimings?.call(_frames(5, 4000));
      await tester.pump();
      expect(adapter.phase, AdaptivePhase.warmup);

      // Switch 60 -> 120 Hz mid-warmup: must remain in warmup and scale the
      // remaining warmup count to 20 frames (not skip to runtime).
      tester.view.display.refreshRate = 120.0;
      tester.binding.handleMetricsChanged();
      await tester.pump();
      expect(adapter.phase, AdaptivePhase.warmup);
      expect(adapter.effectiveWarmupFrames, equals(20));

      // 5 more frames (10 total) is not enough at 120 Hz; 15 more completes it.
      tester.binding.platformDispatcher.onReportTimings?.call(_frames(5, 4000));
      await tester.pump();
      expect(adapter.phase, AdaptivePhase.warmup);

      tester.binding.platformDispatcher.onReportTimings
          ?.call(_frames(10, 4000));
      await tester.pump();
      expect(adapter.phase, AdaptivePhase.runtime);
      expect(adapter.currentQuality, GlassQuality.premium);
    });

    testWidgets(
        'adaptToDisplayRefreshRate: true resets stale-budget window counters on 60 -> 120 Hz while keeping current quality (#700)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      late GlassQuality quality;
      await tester.pumpWidget(
        GlassAdaptiveScope(
          adaptToDisplayRefreshRate: true,
          initialQuality: GlassQuality.standard,
          maxQuality: GlassQuality.standard,
          allowStepUp: true,
          child: Builder(
            builder: (context) {
              quality = GlassAdaptiveScopeData.of(context).effectiveQuality;
              return const SizedBox();
            },
          ),
        ),
      );

      Future<void> emitFrames(int count, {required int rasterMs}) async {
        tester.binding.platformDispatcher.onReportTimings
            ?.call(_frames(count, rasterMs * 1000));
        await tester.pump();
        await tester.pump();
      }

      // Degrade to minimal at 60 Hz (targetFrameMs = 16).
      await emitFrames(20, rasterMs: 40);
      expect(quality, GlassQuality.minimal);

      // Accumulate 9 of 10 under-budget windows at 60 Hz (8 ms < 16 * 0.6 = 9.6 ms).
      await emitFrames(90, rasterMs: 8);
      expect(quality, GlassQuality.minimal);

      // Switch 60 -> 120 Hz (targetFrameMs becomes 8 ms; 8 ms is NOT under
      // budget at 120 Hz). Old 60 Hz under-budget counts must be cleared.
      tester.view.display.refreshRate = 120.0;
      tester.binding.handleMetricsChanged();
      await tester.pump();

      // One fast 120 Hz window (3 ms < 8 * 0.6 = 4.8 ms) must NOT immediately
      // step up using the stale 60 Hz count of 9; it takes all 10 windows.
      await emitFrames(20, rasterMs: 3);
      expect(quality, GlassQuality.minimal);

      await emitFrames(180, rasterMs: 3);
      expect(quality, GlassQuality.standard);
    });

    testWidgets(
        'app resume recovers quality after 60 -> 120 Hz switch while degraded (#700)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      late GlassQuality quality;
      await tester.pumpWidget(
        GlassAdaptiveScope(
          initialQuality: GlassQuality.standard,
          maxQuality: GlassQuality.standard,
          allowStepUp: true,
          child: Builder(
            builder: (context) {
              quality = GlassAdaptiveScopeData.of(context).effectiveQuality;
              return const SizedBox();
            },
          ),
        ),
      );

      Future<void> emitFrames(int count, {required int rasterMs}) async {
        tester.binding.platformDispatcher.onReportTimings
            ?.call(_frames(count, rasterMs * 1000));
        await tester.pump();
        await tester.pump();
      }

      // Degrade to minimal at 60 Hz, then switch display to 120 Hz.
      await emitFrames(20, rasterMs: 40);
      expect(quality, GlassQuality.minimal);
      tester.view.display.refreshRate = 120.0;
      await tester.pump();
      expect(quality, GlassQuality.minimal);

      // Resuming the app triggers a fresh Phase 2 warmup at 120 Hz (20 frames)
      // and restores standard quality.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await emitFrames(20, rasterMs: 4);
      expect(quality, GlassQuality.standard);
    });

    testWidgets(
        'allowStepUp: false stays degraded after 60 -> 120 Hz switch (#700)',
        (tester) async {
      tester.view.display.refreshRate = 60.0;
      addTearDown(tester.view.display.resetRefreshRate);

      late GlassQuality quality;
      await tester.pumpWidget(
        GlassAdaptiveScope(
          initialQuality: GlassQuality.standard,
          maxQuality: GlassQuality.premium,
          allowStepUp: false,
          child: Builder(
            builder: (context) {
              quality = GlassAdaptiveScopeData.of(context).effectiveQuality;
              return const SizedBox();
            },
          ),
        ),
      );

      Future<void> emitFrames(int count, {required int rasterMs}) async {
        tester.binding.platformDispatcher.onReportTimings
            ?.call(_frames(count, rasterMs * 1000));
        await tester.pump();
        await tester.pump();
      }

      await emitFrames(20, rasterMs: 40);
      expect(quality, GlassQuality.minimal);

      // Refresh-rate switch must NOT jump quality back up to initialQuality
      // when allowStepUp is false.
      tester.view.display.refreshRate = 120.0;
      await tester.pump();
      await tester.pump();
      expect(quality, GlassQuality.minimal);

      await emitFrames(200, rasterMs: 1);
      expect(quality, GlassQuality.minimal);
    });

    test('GlassAdaptiveScopeConfig equality includes adaptToDisplayRefreshRate',
        () {
      const a = GlassAdaptiveScopeConfig(adaptToDisplayRefreshRate: true);
      const b = GlassAdaptiveScopeConfig(adaptToDisplayRefreshRate: false);
      expect(a, isNot(equals(b)));
      expect(a.hashCode, isNot(equals(b.hashCode)));
    });
  });

  group('GlassPerformanceMonitor.configureForRefreshRate (#650)', () {
    test(
        'sets budget and ~1s frame threshold for 60 / 120 / 144 Hz and guards invalid values',
        () {
      GlassPerformanceMonitor.configureForRefreshRate(120);
      expect(
        GlassPerformanceMonitor.rasterBudget,
        equals(const Duration(microseconds: 8333)),
      );
      expect(GlassPerformanceMonitor.sustainedFrameThreshold, equals(120));

      GlassPerformanceMonitor.configureForRefreshRate(144);
      expect(
        GlassPerformanceMonitor.rasterBudget,
        equals(const Duration(microseconds: 6944)),
      );
      expect(GlassPerformanceMonitor.sustainedFrameThreshold, equals(144));

      GlassPerformanceMonitor.configureForRefreshRate(double.nan);
      expect(
        GlassPerformanceMonitor.rasterBudget,
        equals(const Duration(microseconds: 16667)),
      );
      expect(GlassPerformanceMonitor.sustainedFrameThreshold, equals(60));
    });

    test('formats sub-millisecond 120 Hz budget accurately in warning output',
        () {
      FlutterErrorDetails? captured;
      final prevHandler = FlutterError.onError;
      FlutterError.onError = (details) => captured = details;
      addTearDown(() => FlutterError.onError = prevHandler);

      GlassPerformanceMonitor.configureForRefreshRate(120);
      GlassPerformanceMonitor.sustainedFrameThreshold = 1;
      GlassPerformanceMonitor.trackPremiumMount();
      GlassPerformanceMonitor.simulateFrameTimings([_timing(12000)]);

      expect(captured, isNotNull);
      final report = captured!.toString();
      expect(report, contains('8.3 ms'));
      expect(report, contains('120 fps'));
    });
  });
}

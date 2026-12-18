import 'dart:ui' show FrameTiming;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';

void main() {
  group('GlassScrollEdgeEffect', () {
    testWidgets('passes taps through the bottom fade by default',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScrollEdgeEffect(
            fadeTop: false,
            bottomFadeHeight: 100,
            child: ListView.builder(
              itemCount: 20,
              itemExtent: 50,
              itemBuilder: (_, index) => GestureDetector(
                onTap: () => tapped = true,
                behavior: HitTestBehavior.opaque,
                child: Text('$index'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('11'));

      expect(tapped, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('absorbs bottom fade drag events when enabled', (tester) async {
      final controller = ScrollController();
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScrollEdgeEffect(
            fadeTop: false,
            bottomFadeHeight: 100,
            absorbPointer: true,
            child: ListView.builder(
              controller: controller,
              itemCount: 20,
              itemExtent: 50,
              itemBuilder: (_, index) => Text('$index'),
            ),
          ),
        ),
      );

      await tester.dragFrom(const Offset(400, 550), const Offset(0, -150));
      await tester.pumpAndSettle();

      expect(controller.offset, 0);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets('absorbs top fade drag events when enabled', (tester) async {
      final controller = ScrollController();
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScrollEdgeEffect(
            topFadeHeight: 100,
            fadeBottom: false,
            absorbPointer: true,
            style: GlassScrollEdgeStyle.blur,
            child: ListView.builder(
              controller: controller,
              itemCount: 20,
              itemExtent: 50,
              itemBuilder: (_, index) => Text('$index'),
            ),
          ),
        ),
      );
      controller.jumpTo(300);
      await tester.pump();

      await tester.dragFrom(const Offset(400, 50), const Offset(0, 150));
      await tester.pumpAndSettle();

      expect(controller.offset, 300);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets(
        'renders children and DecoratedBox overlays by default (soft style)',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              height: 500,
              width: 300,
              child: GlassScrollEdgeEffect(
                topFadeHeight: 100,
                bottomFadeHeight: 60,
                child: const SizedBox(key: Key('child')),
              ),
            ),
          ),
        ),
      );

      // Verify child is rendered
      expect(find.byKey(const Key('child')), findsOneWidget);

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final decoratedBoxes = tester.widgetList<DecoratedBox>(
        find.descendant(of: effectFinder, matching: find.byType(DecoratedBox)),
      );
      expect(decoratedBoxes.length, 2);

      // Verify positioning
      final positionedWidgets = tester.widgetList<Positioned>(
        find.descendant(of: effectFinder, matching: find.byType(Positioned)),
      );
      expect(positionedWidgets.length, 2);

      final topOverlay = positionedWidgets.firstWhere((p) => p.top == 0);
      final bottomOverlay = positionedWidgets.firstWhere((p) => p.bottom == 0);

      expect(topOverlay.height, 100);
      expect(bottomOverlay.height, 60);
    });

    testWidgets('renders ProgressiveBlur overlays when using blur style',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              height: 500,
              width: 300,
              child: GlassScrollEdgeEffect(
                topFadeHeight: 100,
                bottomFadeHeight: 60,
                style: GlassScrollEdgeStyle.blur,
                maxSigma: 24,
                child: const SizedBox(key: Key('child')),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('child')), findsOneWidget);

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final blurs = tester.widgetList<ProgressiveBlur>(
        find.descendant(
            of: effectFinder, matching: find.byType(ProgressiveBlur)),
      );
      expect(blurs.length, 2);

      final topBlur = blurs.firstWhere(
        (b) => b.direction == ProgressiveBlurDirection.topToBottom,
      );
      final bottomBlur = blurs.firstWhere(
        (b) => b.direction == ProgressiveBlurDirection.bottomToTop,
      );

      expect(topBlur.maxSigma, 24);
      expect(bottomBlur.maxSigma, 24);
      expect(topBlur.falloff, 2.0);
      expect(bottomBlur.falloff, 2.0);
    });

    testWidgets('respects fadeTop and fadeBottom flags', (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              height: 500,
              width: 300,
              child: GlassScrollEdgeEffect(
                topFadeHeight: 100,
                bottomFadeHeight: 60,
                fadeTop: false,
                fadeBottom: false,
                child: const SizedBox(),
              ),
            ),
          ),
        ),
      );

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      expect(
        find.descendant(of: effectFinder, matching: find.byType(Positioned)),
        findsNothing,
      );
    });

    testWidgets('clamps overlay height to 40% of screen height',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScrollEdgeEffect(
            topFadeHeight: 500, // greater than 600 * 0.4 (240)
            bottomFadeHeight: 500,
            child: const SizedBox(),
          ),
        ),
      );

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final positionedWidgets = tester.widgetList<Positioned>(
        find.descendant(of: effectFinder, matching: find.byType(Positioned)),
      );
      final topOverlay = positionedWidgets.firstWhere((p) => p.top == 0);

      expect(topOverlay.height, 240); // 600 * 0.4
    });

    testWidgets('applies hard style height adjustment (0.5x)', (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScrollEdgeEffect(
            topFadeHeight: 100,
            style: GlassScrollEdgeStyle.hard,
            fadeBottom: false,
            child: const SizedBox(),
          ),
        ),
      );

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final positionedWidgets = tester.widgetList<Positioned>(
        find.descendant(of: effectFinder, matching: find.byType(Positioned)),
      );
      final topOverlay = positionedWidgets.firstWhere((p) => p.top == 0);

      // 100 * 0.5 = 50
      expect(topOverlay.height, 50);
    });

    testWidgets('uses provided fadeColor for soft style', (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScrollEdgeEffect(
            style: GlassScrollEdgeStyle.soft,
            fadeColor: const Color(0xFFFF0000),
            child: const SizedBox(),
          ),
        ),
      );

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final decoratedBox = tester.firstWidget<DecoratedBox>(
        find.descendant(of: effectFinder, matching: find.byType(DecoratedBox)),
      );
      final gradient = decoratedBox.decoration as BoxDecoration;
      final linearGradient = gradient.gradient as LinearGradient;

      expect(linearGradient.colors.first.r, 1.0);
      expect(linearGradient.colors.first.g, 0.0);
      expect(linearGradient.colors.first.b, 0.0);
    });

    testWidgets(
        'attempts background capture within LiquidGlassScope when using soft style',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Scaffold(
            body: LiquidGlassScope(
              child: Stack(
                children: [
                  GlassBackgroundSource(
                    child: SizedBox(
                        width: 800,
                        height: 600,
                        child: ColoredBox(color: Colors.red)),
                  ),
                  GlassScrollEdgeEffect(
                    style: GlassScrollEdgeStyle.soft,
                    child: const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Wait for post-frame callbacks to execute
      await tester.pumpAndSettle();

      expect(find.byType(GlassScrollEdgeEffect), findsOneWidget);

      // Verify that texture capture succeeded and CustomPaint was installed
      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final customPaints = tester.widgetList<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      expect(customPaints.length, 2);
    });

    testWidgets('recaptures background texture when fadeColor changes',
        (tester) async {
      Widget buildTree(Color color) {
        return CupertinoApp(
          home: Scaffold(
            body: LiquidGlassScope(
              child: Stack(
                children: [
                  GlassBackgroundSource(
                    child: SizedBox(
                      width: 800,
                      height: 600,
                      child: ColoredBox(color: color),
                    ),
                  ),
                  GlassScrollEdgeEffect(
                    fadeColor: color,
                    style: GlassScrollEdgeStyle.soft,
                    child: const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildTree(const Color(0xFF08111F)));
      await tester.pumpAndSettle();

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final initialPaints = tester.widgetList<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      expect(initialPaints.length, 2);
      final dynamic initialPainter = initialPaints.first.painter;
      final initialImage = initialPainter.image;
      expect(initialImage, isNotNull);

      // Update with new fadeColor
      await tester.pumpWidget(buildTree(const Color(0xFFFCFCFA)));

      // On the update frame, stale image is cleared and DecoratedBox fallback is shown
      final interimDecoratedBoxes = tester.widgetList<DecoratedBox>(
        find.descendant(of: effectFinder, matching: find.byType(DecoratedBox)),
      );
      expect(interimDecoratedBoxes.length, 2);

      // Settle to complete the new async capture
      await tester.pumpAndSettle();

      final updatedPaints = tester.widgetList<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      expect(updatedPaints.length, 2);
      final dynamic updatedPainter = updatedPaints.first.painter;
      final updatedImage = updatedPainter.image;
      expect(updatedImage, isNotNull);
      expect(updatedImage != initialImage, isTrue);
    });

    testWidgets(
        'recaptures background and clears stale texture on theme mode change',
        (tester) async {
      final themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.dark);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: themeNotifier,
          builder: (context, mode, _) {
            return MaterialApp(
              themeMode: mode,
              theme: ThemeData(
                brightness: Brightness.light,
                scaffoldBackgroundColor: const Color(0xFFFCFCFA),
              ),
              darkTheme: ThemeData(
                brightness: Brightness.dark,
                scaffoldBackgroundColor: const Color(0xFF08111F),
              ),
              home: Builder(
                builder: (context) {
                  final background = Theme.of(context).scaffoldBackgroundColor;
                  return GlassScaffold(
                    backgroundColor: background,
                    background: ColoredBox(color: background),
                    bottomEdgeFade: true,
                    bottomBar: GlassTabBar.bottom(
                      tabs: const [
                        GlassTab(icon: Icon(Icons.home), label: 'Home'),
                      ],
                      selectedIndex: 0,
                      onTabSelected: (_) {},
                    ),
                    body: const Center(child: Text('Content')),
                  );
                },
              ),
            );
          },
        ),
      );

      await tester.pumpAndSettle();

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final initialPaints = tester.widgetList<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      expect(initialPaints.length,
          1); // bottomEdgeFade only by default without appBar
      final dynamic initialPainter = initialPaints.first.painter;
      final initialImage = initialPainter.image;
      expect(initialImage, isNotNull);

      // Switch theme to light
      themeNotifier.value = ThemeMode.light;
      await tester.pumpAndSettle();

      final updatedPaints = tester.widgetList<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      expect(updatedPaints.length, 1);
      final dynamic updatedPainter = updatedPaints.first.painter;
      final updatedImage = updatedPainter.image;
      expect(updatedImage, isNotNull);
      expect(updatedImage != initialImage, isTrue);
    });

    testWidgets(
        'recaptures background on theme change even when fadeColor is null',
        (tester) async {
      final themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.dark);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: themeNotifier,
          builder: (context, mode, _) {
            return MaterialApp(
              themeMode: mode,
              theme: ThemeData(
                brightness: Brightness.light,
                scaffoldBackgroundColor: const Color(0xFFFCFCFA),
              ),
              darkTheme: ThemeData(
                brightness: Brightness.dark,
                scaffoldBackgroundColor: const Color(0xFF08111F),
              ),
              home: Builder(
                builder: (context) {
                  final background = Theme.of(context).scaffoldBackgroundColor;
                  // Explicitly omit backgroundColor so fadeColor remains null
                  return GlassScaffold(
                    background: ColoredBox(color: background),
                    bottomEdgeFade: true,
                    bottomBar: GlassTabBar.bottom(
                      tabs: const [
                        GlassTab(icon: Icon(Icons.home), label: 'Home'),
                      ],
                      selectedIndex: 0,
                      onTabSelected: (_) {},
                    ),
                    body: const Center(child: Text('Content')),
                  );
                },
              ),
            );
          },
        ),
      );

      await tester.pumpAndSettle();

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final initialPaint = tester.widget<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      final dynamic initialPainter = initialPaint.painter;
      final initialImage = initialPainter.image;
      expect(initialImage, isNotNull);

      // Switch theme to light
      themeNotifier.value = ThemeMode.light;
      await tester.pumpAndSettle();

      final updatedPaint = tester.widget<CustomPaint>(
        find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
      );
      final dynamic updatedPainter = updatedPaint.painter;
      final updatedImage = updatedPainter.image;
      expect(updatedImage, isNotNull);
      expect(updatedImage != initialImage, isTrue);
    });
  });

  group('GlassScrollEdgeEffect — GlassAdaptiveScope degradation (#674)', () {
    List<FrameTiming> makeFrames(int count, int rasterUs) => List.generate(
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
      GlassQualityAdapter.windowSize = 30;
      GlassQualityAdapter.degradeWindowCount = 2;
      GlassQualityAdapter.upgradeWindowCount = 10;
      GlassQualityAdapter.cooldownDuration = const Duration(seconds: 8);
      GlassQualityAdapter.clearSessionCache();
    });

    testWidgets(
      'keeps ProgressiveBlur at premium/standard and degrades blur to soft at minimal',
      (tester) async {
        for (final tier in [GlassQuality.premium, GlassQuality.standard]) {
          await tester.pumpWidget(
            CupertinoApp(
              home: GlassAdaptiveScope(
                key: ValueKey(tier),
                initialQuality: tier,
                child: const GlassScrollEdgeEffect(
                  style: GlassScrollEdgeStyle.blur,
                  child: SizedBox(key: Key('body')),
                ),
              ),
            ),
          );
          expect(find.byType(ProgressiveBlur), findsNWidgets(2));
        }

        // At minimal, blur degrades automatically to soft (zero ProgressiveBlur).
        await tester.pumpWidget(
          const CupertinoApp(
            home: GlassAdaptiveScope(
              key: ValueKey(GlassQuality.minimal),
              initialQuality: GlassQuality.minimal,
              child: GlassScrollEdgeEffect(
                style: GlassScrollEdgeStyle.blur,
                fadeColor: Color(0xFF112233),
                child: SizedBox(key: Key('body')),
              ),
            ),
          ),
        );
        expect(find.byType(ProgressiveBlur), findsNothing);
        final effectFinder = find.byType(GlassScrollEdgeEffect);
        expect(
          find.descendant(
              of: effectFinder, matching: find.byType(DecoratedBox)),
          findsNWidgets(2),
        );
      },
    );

    testWidgets(
      'live GlassAdaptiveScope degradation and recovery switches blur <-> soft '
      'with texture capture and without remounting child',
      (tester) async {
        final scopeKey = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: Scaffold(
              body: GlassAdaptiveScope(
                key: scopeKey,
                allowStepUp: true,
                child: const LiquidGlassScope(
                  child: Stack(
                    children: [
                      GlassBackgroundSource(
                        child: SizedBox(
                          width: 800,
                          height: 600,
                          child: ColoredBox(color: Color(0xFF224466)),
                        ),
                      ),
                      GlassScrollEdgeEffect(
                        style: GlassScrollEdgeStyle.blur,
                        child: _ScrollEdgeStatefulChild(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final childStateBefore = tester.state<_ScrollEdgeStatefulChildState>(
          find.byType(_ScrollEdgeStatefulChild),
        );
        expect(find.byType(ProgressiveBlur), findsNWidgets(2));

        // Drive adapter through warm-up directly to minimal (> 28 ms P75).
        // ignore: avoid_dynamic_calls
        final adapter =
            (scopeKey.currentState! as dynamic).adapter as GlassQualityAdapter;
        adapter.simulateFrameTimings(makeFrames(3, 35000));
        await tester.pumpAndSettle();

        expect(find.byType(ProgressiveBlur), findsNothing);
        final effectFinder = find.byType(GlassScrollEdgeEffect);
        final minimalPaints = tester.widgetList<CustomPaint>(
          find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
        );
        expect(minimalPaints.length, 2);
        // ignore: avoid_dynamic_calls
        final dynamic firstCapturedImage =
            (minimalPaints.first.painter as dynamic).image;
        expect(firstCapturedImage, isNotNull);
        expect(
          identical(
            childStateBefore,
            tester.state<_ScrollEdgeStatefulChildState>(
              find.byType(_ScrollEdgeStatefulChild),
            ),
          ),
          isTrue,
        );

        // Drive two fast windows to recover from minimal -> standard -> blur returns
        // and the cached raster texture is disposed instead of pinned in GPU memory.
        adapter.simulateFrameTimings(makeFrames(6, 2000));
        await tester.pumpAndSettle();

        expect(find.byType(ProgressiveBlur), findsNWidgets(2));
        expect(firstCapturedImage.debugDisposed, isTrue);
        expect(
          identical(
            childStateBefore,
            tester.state<_ScrollEdgeStatefulChildState>(
              find.byType(_ScrollEdgeStatefulChild),
            ),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'soft style does not trigger redundant background recaptures when '
      'GlassAdaptiveScope updates phase or frostEnabled',
      (tester) async {
        final scopeKey = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: Scaffold(
              body: GlassAdaptiveScope(
                key: scopeKey,
                frostStep: true,
                child: const LiquidGlassScope(
                  child: Stack(
                    children: [
                      GlassBackgroundSource(
                        child: SizedBox(
                          width: 800,
                          height: 600,
                          child: ColoredBox(color: Color(0xFF224466)),
                        ),
                      ),
                      GlassScrollEdgeEffect(
                        style: GlassScrollEdgeStyle.soft,
                        child: SizedBox.expand(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final effectFinder = find.byType(GlassScrollEdgeEffect);
        final initialPaint = tester.firstWidget<CustomPaint>(
          find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
        );
        // ignore: avoid_dynamic_calls
        final dynamic initialImage = (initialPaint.painter as dynamic).image;
        expect(initialImage, isNotNull);

        // Complete Phase 2 warm-up (phase: warmup -> runtime) and toggle frost off.
        // ignore: avoid_dynamic_calls
        final adapter =
            (scopeKey.currentState! as dynamic).adapter as GlassQualityAdapter;
        adapter.simulateFrameTimings(makeFrames(3, 5000)); // warmup -> premium
        adapter.simulateFrameTimings(makeFrames(6, 30000)); // frost off
        await tester.pumpAndSettle();

        final updatedPaint = tester.firstWidget<CustomPaint>(
          find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
        );
        // ignore: avoid_dynamic_calls
        final dynamic updatedImage = (updatedPaint.painter as dynamic).image;
        expect(identical(updatedImage, initialImage), isTrue);
        expect(initialImage.debugDisposed, isFalse);
      },
    );

    testWidgets(
      'soft style does not trigger redundant background recaptures when '
      'GlassAdaptiveScope updates phase or frostEnabled',
      (tester) async {
        final scopeKey = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            home: Scaffold(
              body: GlassAdaptiveScope(
                key: scopeKey,
                frostStep: true,
                child: const LiquidGlassScope(
                  child: Stack(
                    children: [
                      GlassBackgroundSource(
                        child: SizedBox(
                          width: 800,
                          height: 600,
                          child: ColoredBox(color: Color(0xFF224466)),
                        ),
                      ),
                      GlassScrollEdgeEffect(
                        style: GlassScrollEdgeStyle.soft,
                        child: SizedBox.expand(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final effectFinder = find.byType(GlassScrollEdgeEffect);
        final initialPaint = tester.firstWidget<CustomPaint>(
          find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
        );
        // ignore: avoid_dynamic_calls
        final dynamic initialImage = (initialPaint.painter as dynamic).image;
        expect(initialImage, isNotNull);

        // Complete Phase 2 warm-up (phase: warmup -> runtime) and toggle frost off.
        // ignore: avoid_dynamic_calls
        final adapter =
            (scopeKey.currentState! as dynamic).adapter as GlassQualityAdapter;
        adapter.simulateFrameTimings(makeFrames(3, 5000)); // warmup -> premium
        adapter.simulateFrameTimings(makeFrames(6, 30000)); // frost off
        await tester.pumpAndSettle();

        final updatedPaint = tester.firstWidget<CustomPaint>(
          find.descendant(of: effectFinder, matching: find.byType(CustomPaint)),
        );
        // ignore: avoid_dynamic_calls
        final dynamic updatedImage = (updatedPaint.painter as dynamic).image;
        expect(identical(updatedImage, initialImage), isTrue);
        expect(initialImage.debugDisposed, isFalse);
      },
    );

    testWidgets('preserves hard style height adjustment at minimal quality',
        (tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: GlassAdaptiveScope(
            initialQuality: GlassQuality.minimal,
            child: GlassScrollEdgeEffect(
              topFadeHeight: 100,
              style: GlassScrollEdgeStyle.hard,
              fadeBottom: false,
              child: SizedBox(),
            ),
          ),
        ),
      );

      final effectFinder = find.byType(GlassScrollEdgeEffect);
      final topOverlay = tester
          .widgetList<Positioned>(
            find.descendant(
                of: effectFinder, matching: find.byType(Positioned)),
          )
          .firstWhere((p) => p.top == 0);
      expect(topOverlay.height, 50);
    });
  });
}

class _ScrollEdgeStatefulChild extends StatefulWidget {
  const _ScrollEdgeStatefulChild();

  @override
  State<_ScrollEdgeStatefulChild> createState() =>
      _ScrollEdgeStatefulChildState();
}

class _ScrollEdgeStatefulChildState extends State<_ScrollEdgeStatefulChild> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

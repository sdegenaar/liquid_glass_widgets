import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/large_title_handover.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // GlassLargeTitleController
  // ─────────────────────────────────────────────────────────────────────────

  group('GlassLargeTitleController', () {
    test('initial collapseProgress is 0.0', () {
      final controller = GlassLargeTitleController();
      expect(controller.collapseProgress, 0.0);
      controller.dispose();
    });

    test('exposes a ScrollController', () {
      final controller = GlassLargeTitleController();
      expect(controller.scrollController, isA<ScrollController>());
      controller.dispose();
    });

    test('collapseProgress stays at 0.0 with no scroll', () {
      final controller = GlassLargeTitleController();
      expect(controller.collapseProgress, 0.0);
      controller.dispose();
    });

    test('custom collapseTitleHeight is accepted', () {
      final controller = GlassLargeTitleController(collapseTitleHeight: 80.0);
      expect(controller.collapseProgress, 0.0);
      controller.dispose();
    });

    test('dispose cleans up without error', () {
      final controller = GlassLargeTitleController();
      expect(() => controller.dispose(), returnsNormally);
    });

    test('listeners are notified — integration via addListener', () async {
      final controller = GlassLargeTitleController();
      var notifyCount = 0;
      controller.addListener(() => notifyCount++);

      // No notification until scroll position actually changes.
      expect(notifyCount, 0);
      controller.dispose();
    });

    test('removeListener does not throw', () {
      final controller = GlassLargeTitleController();
      void listener() {}
      controller.addListener(listener);
      expect(() => controller.removeListener(listener), returnsNormally);
      controller.dispose();
    });

    test('rawScrollOffset starts at 0.0', () {
      final controller = GlassLargeTitleController();
      expect(controller.rawScrollOffset, 0.0);
      controller.dispose();
    });

    test('reportMeasuredHeight updates internal threshold without error', () {
      final controller = GlassLargeTitleController(collapseTitleHeight: 52.0);
      // Reporting a different height is accepted gracefully. _updateState
      // returns early (no scroll client) so no notification fires here.
      expect(() => controller.reportMeasuredHeight(68.0), returnsNormally);
      controller.dispose();
    });

    test('reportMeasuredHeight ignores zero or unchanged height', () {
      final controller = GlassLargeTitleController(collapseTitleHeight: 52.0);
      var notifyCount = 0;
      controller.addListener(() => notifyCount++);
      controller.reportMeasuredHeight(0.0); // ignored — zero
      controller.reportMeasuredHeight(52.0); // ignored — same as current
      expect(notifyCount, 0);
      controller.dispose();
    });

    // ── Phase 2: search bar collapse ───────────────────────────────────────

    test('initial searchBarCollapseProgress is 0.0', () {
      final controller = GlassLargeTitleController();
      expect(controller.searchBarCollapseProgress, 0.0);
      controller.dispose();
    });

    test('custom searchBarHeight constructor param is accepted', () {
      final controller = GlassLargeTitleController(searchBarHeight: 60.0);
      // No scroll attached — progress stays 0.
      expect(controller.searchBarCollapseProgress, 0.0);
      controller.dispose();
    });

    test('reportSearchBarHeight updates threshold without error', () {
      final controller = GlassLargeTitleController(searchBarHeight: 44.0);
      expect(() => controller.reportSearchBarHeight(56.0), returnsNormally);
      controller.dispose();
    });

    test('reportSearchBarHeight ignores zero height', () {
      final controller = GlassLargeTitleController(searchBarHeight: 44.0);
      var notifyCount = 0;
      controller.addListener(() => notifyCount++);
      controller.reportSearchBarHeight(0.0); // ignored
      expect(notifyCount, 0);
      controller.dispose();
    });

    test('reportSearchBarHeight ignores unchanged height', () {
      final controller = GlassLargeTitleController(searchBarHeight: 44.0);
      var notifyCount = 0;
      controller.addListener(() => notifyCount++);
      controller.reportSearchBarHeight(44.0); // same — ignored
      expect(notifyCount, 0);
      controller.dispose();
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // GlassLargeTitle widget
  // ─────────────────────────────────────────────────────────────────────────

  group('GlassLargeTitle widget', () {
    late GlassLargeTitleController controller;

    setUp(() {
      controller = GlassLargeTitleController();
    });

    tearDown(() {
      controller.dispose();
    });

    Widget buildTestApp({Widget? child}) {
      return CupertinoApp(
        home: CupertinoPageScaffold(
          child: child ?? const SizedBox(),
        ),
      );
    }

    testWidgets('renders without error', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Test', controller: controller),
          ],
        ),
      ));
      expect(find.text('Test'), findsOneWidget);
    });

    testWidgets('renders title text', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Chats', controller: controller),
          ],
        ),
      ));
      expect(find.text('Chats'), findsOneWidget);
    });

    testWidgets('is fully opaque at 0 scroll offset', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Messages', controller: controller),
            // Enough content to scroll
            SliverList.builder(
              itemCount: 40,
              itemBuilder: (_, i) =>
                  SizedBox(height: 60, child: Text('Item $i')),
            ),
          ],
        ),
      ));
      await tester.pump();

      // collapseProgress should be 0 — opacity 1.0
      expect(controller.collapseProgress, 0.0);

      // Find the Text and verify it's within an Opacity of 1.0
      final text = tester.widget<Text>(find.text('Messages'));
      // Alpha on text colour should be 1.0 (fully visible)
      expect(text.style?.color?.a, closeTo(1.0, 0.01));
    });

    testWidgets('accepts trailing widget', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Library',
              controller: controller,
              trailing: const Text('trailing_widget'),
            ),
          ],
        ),
      ));
      expect(find.text('trailing_widget'), findsOneWidget);
    });

    testWidgets('respects custom fontSize', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Browse',
              controller: controller,
              fontSize: 28.0,
            ),
          ],
        ),
      ));
      final text = tester.widget<Text>(find.text('Browse'));
      expect(text.style?.fontSize, 28.0);
    });

    testWidgets('respects custom color', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Inbox',
              controller: controller,
              color: const Color(0xFFFF0000),
            ),
          ],
        ),
      ));
      final text = tester.widget<Text>(find.text('Inbox'));
      // Red channel at full, fully opaque
      expect(text.style?.color?.r, closeTo(1.0, 0.01));
    });

    testWidgets('swapping controller re-subscribes correctly', (tester) async {
      final controller2 = GlassLargeTitleController();
      var notifyCount = 0;

      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Title', controller: controller),
          ],
        ),
      ));

      // Swap to controller2
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller2.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Title', controller: controller2),
          ],
        ),
      ));

      // No error — controller1 listener removed, controller2 subscribed
      expect(notifyCount, 0);
      controller2.dispose();
    });

    // ── Phase 2: searchBar widget ──────────────────────────────────────────

    testWidgets('searchBar child is rendered when provided', (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Messages',
              controller: controller,
              searchBar: const Text('search_bar_widget'),
            ),
          ],
        ),
      ));
      // Both title and search bar must be present.
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('search_bar_widget'), findsOneWidget);
    });

    testWidgets('no searchBar — renders without error and no ClipRect',
        (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Library', controller: controller),
          ],
        ),
      ));
      // Title present, no crash.
      expect(find.text('Library'), findsOneWidget);
      // No ClipRect added when searchBar is null.
      expect(find.byType(ClipRect), findsNothing);
    });

    testWidgets('searchBar is wrapped in ClipRect for height collapse',
        (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Inbox',
              controller: controller,
              searchBar: const SizedBox(key: Key('sb'), height: 44),
            ),
          ],
        ),
      ));
      // ClipRect must wrap the search bar for height-collapse animation.
      expect(find.byType(ClipRect), findsOneWidget);
    });

    testWidgets('searchBar is fully visible at zero scroll progress',
        (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Search',
              controller: controller,
              searchBar: const Text('search_visible'),
            ),
            SliverList.builder(
              itemCount: 40,
              itemBuilder: (_, i) =>
                  SizedBox(height: 60, child: Text('Item $i')),
            ),
          ],
        ),
      ));
      await tester.pump();

      // searchBarCollapseProgress == 0 → Opacity should be 1.0
      expect(controller.searchBarCollapseProgress, 0.0);
      // Search bar text is visible (not hidden by zero opacity).
      expect(find.text('search_visible'), findsOneWidget);
    });

    testWidgets('custom searchBarPadding is accepted without error',
        (tester) async {
      await tester.pumpWidget(buildTestApp(
        child: CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Pad',
              controller: controller,
              searchBar: const Text('padded_search'),
              searchBarPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            ),
          ],
        ),
      ));
      expect(find.text('padded_search'), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // GlassAppBar.largeTitleController
  // ─────────────────────────────────────────────────────────────────────────

  group('GlassAppBar with largeTitleController', () {
    late GlassLargeTitleController controller;

    setUp(() {
      controller = GlassLargeTitleController();
    });

    tearDown(() {
      controller.dispose();
    });

    Widget buildApp({GlassLargeTitleController? ctrl}) {
      return MaterialApp(
        home: Scaffold(
          appBar: GlassAppBar(
            title: const Text('bar_title'),
            largeTitleController: ctrl,
          ),
          body: const SizedBox(),
        ),
      );
    }

    RenderProxyBox findLargeTitlePaintGate(
      WidgetTester tester,
      Finder largeTitle,
    ) {
      RenderObject? current = tester.renderObject(largeTitle);
      while (current != null) {
        if (current.runtimeType.toString() == '_RenderLargeTitlePaintGate') {
          return current as RenderProxyBox;
        }
        current = current.parent;
      }
      fail('Expected an ancestor _RenderLargeTitlePaintGate for $largeTitle');
    }

    double largeTitlePaintGateOpacity(WidgetTester tester, Finder largeTitle) {
      final gate = findLargeTitlePaintGate(tester, largeTitle);
      final prop = gate
          .toDiagnosticsNode()
          .getProperties()
          .firstWhere((p) => p.name == 'effectiveOpacity');
      return prop.value! as double;
    }

    RenderObject inlineGateRenderObject(WidgetTester tester, Finder barTitle) {
      RenderObject? current = tester.renderObject(barTitle);
      while (current != null) {
        if (current.runtimeType.toString() == '_RenderLargeTitleInlineGate') {
          return current;
        }
        current = current.parent;
      }
      fail('Expected an ancestor _RenderLargeTitleInlineGate for $barTitle');
    }

    double gateDoubleProperty(
      WidgetTester tester,
      Finder barTitle,
      String name,
    ) {
      final ro = inlineGateRenderObject(tester, barTitle);
      final prop = ro
          .toDiagnosticsNode()
          .getProperties()
          .firstWhere((p) => p.name == name);
      return prop.value! as double;
    }

    List<T> collectLayers<T extends Layer>(Layer root) {
      final result = <T>[];
      void visit(Layer layer) {
        if (layer is T) result.add(layer);
        if (layer is ContainerLayer) {
          var child = layer.firstChild;
          while (child != null) {
            visit(child);
            child = child.nextSibling;
          }
        }
      }

      visit(root);
      return result;
    }

    testWidgets('renders normally without controller — no regression',
        (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('bar_title'), findsOneWidget);
    });

    testWidgets('with controller at progress 0, bar title opacity is 0',
        (tester) async {
      await tester.pumpWidget(buildApp(ctrl: controller));
      await tester.pump();

      expect(
        gateDoubleProperty(tester, find.text('bar_title'), 'effectiveOpacity'),
        closeTo(0.0, 0.01),
      );
    });

    testWidgets('bar title stays invisible below 50% collapse progress',
        (tester) async {
      // The delayed fade means bar title only starts appearing after handover.
      await tester.pumpWidget(buildApp(ctrl: controller));
      await tester.pump();

      expect(
        gateDoubleProperty(tester, find.text('bar_title'), 'effectiveOpacity'),
        closeTo(0.0, 0.01),
      );
    });

    testWidgets('without controller, no inline render gate wraps the title',
        (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pump();

      RenderObject? current = tester.renderObject(find.text('bar_title'));
      var foundGate = false;
      while (current != null) {
        if (current.runtimeType.toString() == '_RenderLargeTitleInlineGate') {
          foundGate = true;
          break;
        }
        current = current.parent;
      }
      expect(foundGate, isFalse);
    });

    testWidgets(
      'crossing collapse threshold reveals inline title with spring fade, '
      'vertical glide, and blur, then clears filter overhead at rest',
      (tester) async {
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassScaffold(
              appBar: GlassAppBar(
                title: const Text('Inbox'),
                largeTitleController: controller,
              ),
              body: CustomScrollView(
                controller: controller.scrollController,
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 44)),
                  GlassLargeTitle(text: 'Inbox', controller: controller),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => SizedBox(height: 44, child: Text('Row $i')),
                      childCount: 40,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        Finder barTitle() => find.descendant(
              of: find.byType(GlassAppBar),
              matching: find.text('Inbox'),
            );

        double barOpacity() =>
            gateDoubleProperty(tester, barTitle(), 'effectiveOpacity');
        double barDy() =>
            gateDoubleProperty(tester, barTitle(), 'effectiveOffsetY');
        double barSigma() =>
            gateDoubleProperty(tester, barTitle(), 'effectiveBlurSigma');

        // Resting expanded: hidden with zero blur filter and zero translation.
        expect(barOpacity(), 0.0);
        expect(barSigma(), 0.0);
        expect(barDy(), 0.0);

        // Jump past collapse threshold — reveal must animate, not snap to 1.0.
        controller.scrollController.jumpTo(120);
        await tester.pump();
        expect(barOpacity(), lessThan(0.1));

        // Mid-reveal (~100 ms): partial opacity, upward glide from +15 pt,
        // and active gaussian blur matching live iOS 27.0 HostedViewWrapper.
        await tester.pump(const Duration(milliseconds: 100));
        final midOpacity = barOpacity();
        final midDy = barDy();
        expect(midOpacity, greaterThan(0.25));
        expect(midOpacity, lessThan(0.75));
        expect(midDy, greaterThan(2.0));
        expect(midDy, lessThan(14.0));
        expect(barSigma(), greaterThan(largeTitleInlineBlurThreshold));

        final rootLayer = tester.binding.renderView.debugLayer!;
        expect(
          collectLayers<OpacityLayer>(rootLayer)
              .where((l) => l.alpha != null && l.alpha! > 0 && l.alpha! < 255),
          isNotEmpty,
        );
        expect(collectLayers<ImageFilterLayer>(rootLayer), isNotEmpty);

        // Progress monotonically toward settled state without overshoot.
        await tester.pump(const Duration(milliseconds: 150));
        expect(barOpacity(), greaterThan(midOpacity));
        expect(barOpacity(), lessThanOrEqualTo(1.0));

        // Once settled: bit-exact opacity 1.0, offset 0.0, blur disabled, and
        // no active animation callbacks.
        await tester.pumpAndSettle();
        expect(barOpacity(), 1.0);
        expect(barDy(), 0.0);
        expect(barSigma(), 0.0);
        expect(tester.binding.transientCallbackCount, 0);

        // Scrolling back to top animates both inline dismissal (670 ms) and
        // large-title handover fade-in (200 ms easeInOut) instead of snapping.
        double largeTitleAlpha() => largeTitlePaintGateOpacity(
              tester,
              find.descendant(
                of: find.byType(GlassLargeTitle),
                matching: find.text('Inbox'),
              ),
            );

        controller.scrollController.jumpTo(0);
        await tester.pump();
        expect(largeTitleAlpha(), closeTo(0.0, 0.05));

        await tester.pump(const Duration(milliseconds: 100));
        expect(largeTitleAlpha(), greaterThan(0.25));
        expect(largeTitleAlpha(), lessThan(0.75));

        await tester.pump(const Duration(milliseconds: 50));
        final dismissMidOpacity = barOpacity();
        expect(dismissMidOpacity, greaterThan(0.2));
        expect(dismissMidOpacity, lessThan(0.85));
        expect(barDy(), greaterThan(1.0));
        expect(barSigma(), greaterThan(largeTitleInlineBlurThreshold));

        await tester.pumpAndSettle();
        expect(largeTitleAlpha(), 1.0);
        expect(barOpacity(), 0.0);
        expect(barDy(), 0.0);
        expect(barSigma(), 0.0);
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets(
      'mid-flight reversal and reduce-motion work smoothly without blur/offset',
      (tester) async {
        // 1. Mid-flight reversal preserves continuity.
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassScaffold(
              appBar: GlassAppBar(
                title: const Text('Mail'),
                largeTitleController: controller,
              ),
              body: CustomScrollView(
                controller: controller.scrollController,
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 44)),
                  GlassLargeTitle(text: 'Mail', controller: controller),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => SizedBox(height: 44, child: Text('Row $i')),
                      childCount: 40,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        Finder barTitle() => find.descendant(
              of: find.byType(GlassAppBar),
              matching: find.text('Mail'),
            );
        double barOpacity() =>
            gateDoubleProperty(tester, barTitle(), 'effectiveOpacity');

        controller.scrollController.jumpTo(120);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        final peakBeforeReverse = barOpacity();
        expect(peakBeforeReverse, greaterThan(0.3));
        expect(peakBeforeReverse, lessThan(0.9));

        // Reverse scroll back to top mid-flight: must not snap immediately.
        controller.scrollController.jumpTo(0);
        await tester.pump();
        expect(barOpacity(), closeTo(peakBeforeReverse, 0.15));
        await tester.pumpAndSettle();
        expect(barOpacity(), 0.0);

        // 2. Reduce motion uses a plain cross-dissolve (no blur, no Y glide).
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CupertinoApp(
              home: GlassScaffold(
                appBar: GlassAppBar(
                  title: const Text('Mail'),
                  largeTitleController: controller,
                ),
                body: CustomScrollView(
                  controller: controller.scrollController,
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 44)),
                    GlassLargeTitle(text: 'Mail', controller: controller),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => SizedBox(height: 44, child: Text('Row $i')),
                        childCount: 40,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        controller.scrollController.jumpTo(120);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final rmOpacity = barOpacity();
        final rmDy = gateDoubleProperty(tester, barTitle(), 'effectiveOffsetY');
        final rmSigma =
            gateDoubleProperty(tester, barTitle(), 'effectiveBlurSigma');
        expect(rmOpacity, greaterThan(0.1));
        expect(rmOpacity, lessThan(1.0));
        expect(rmDy, 0.0);
        expect(rmSigma, 0.0);

        await tester.pumpAndSettle();
        expect(barOpacity(), 1.0);
      },
    );

    testWidgets(
      '_RenderLargeTitleInlineGate composites opacity and blur mid-spring '
      'under showInlineTitleWhenDetached: true and stops dismiss spring on '
      'detach',
      (tester) async {
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrl.dispose);
        var showLarge = true;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('Notes'),
                    largeTitleController: ctrl,
                  ),
                  body: showLarge
                      ? CustomScrollView(
                          controller: ctrl.scrollController,
                          slivers: [
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 44),
                            ),
                            GlassLargeTitle(text: 'Notes', controller: ctrl),
                            SliverList.builder(
                              itemCount: 40,
                              itemBuilder: (_, i) => SizedBox(
                                height: 44,
                                child: Text('Note $i'),
                              ),
                            ),
                          ],
                        )
                      : const Center(child: Text('Empty')),
                );
              },
            ),
          ),
        );
        await tester.pump();

        Finder barTitle() => find.descendant(
              of: find.byType(GlassAppBar),
              matching: find.text('Notes'),
            );

        // Scroll past handover -> mid-reveal composites OpacityLayer & blur.
        ctrl.scrollController.jumpTo(120);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final midOpacity =
            gateDoubleProperty(tester, barTitle(), 'effectiveOpacity');
        final midSigma =
            gateDoubleProperty(tester, barTitle(), 'effectiveBlurSigma');
        expect(midOpacity, greaterThan(0.2));
        expect(midOpacity, lessThan(0.8));
        expect(midSigma, greaterThan(largeTitleInlineBlurThreshold));
        final midLayerRoot = tester.binding.renderView.debugLayer!;
        expect(
          collectLayers<OpacityLayer>(midLayerRoot)
              .where((l) => l.alpha != null && l.alpha! > 0 && l.alpha! < 255),
          isNotEmpty,
        );
        expect(collectLayers<ImageFilterLayer>(midLayerRoot), isNotEmpty);

        // Settle visible -> layers cleared.
        await tester.pumpAndSettle();
        expect(
          gateDoubleProperty(tester, barTitle(), 'effectiveOpacity'),
          1.0,
        );
        expect(
          gateDoubleProperty(tester, barTitle(), 'effectiveBlurSigma'),
          0.0,
        );

        // Start dismiss spring back toward 0, then detach GlassLargeTitle
        // mid-flight: spring ticker must stop cleanly and title stays full 1.0.
        ctrl.scrollController.jumpTo(0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        setState(() => showLarge = false);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isFalse);
        expect(
          gateDoubleProperty(tester, barTitle(), 'effectiveOpacity'),
          1.0,
        );
        expect(
          gateDoubleProperty(tester, barTitle(), 'effectiveBlurSigma'),
          0.0,
        );
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    test('handover hysteresis prevents chatter across the 0.80..0.85 band', () {
      final token = Object();
      expect(updateLargeTitleInlineVisible(token, 0.0), isFalse);
      expect(updateLargeTitleInlineVisible(token, 0.84), isFalse);
      // Scrolling down past reveal threshold flips to inline title.
      expect(updateLargeTitleInlineVisible(token, 0.85), isTrue);
      // Dipping back inside hysteresis band keeps inline title active.
      expect(updateLargeTitleInlineVisible(token, 0.82), isTrue);
      expect(updateLargeTitleInlineVisible(token, 0.80), isTrue);
      // Crossing below dismiss threshold hands back to large title.
      expect(updateLargeTitleInlineVisible(token, 0.79), isFalse);
      // Rising back inside band stays on large title until 0.85.
      expect(updateLargeTitleInlineVisible(token, 0.82), isFalse);
      expect(updateLargeTitleInlineVisible(token, 0.85), isTrue);
    });
  });
  // ─────────────────────────────────────────────────────────────────────────
  // RTL layout — padding / alignment
  // ─────────────────────────────────────────────────────────────────────────

  group('GlassLargeTitle — RTL layout', () {
    late GlassLargeTitleController controller;

    setUp(() => controller = GlassLargeTitleController());
    tearDown(() => controller.dispose());

    // Helper: bare Directionality wrapper so no scaffold adds extra Padding.
    Widget rtlApp(Widget child) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: child,
          ),
        );

    Widget ltrApp(Widget child) => Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: child,
          ),
        );

    // ── 1. Default padding type ────────────────────────────────────────────

    testWidgets('default padding is EdgeInsetsDirectional (not EdgeInsets)',
        (tester) async {
      // Verify at the widget property level — no pump needed.
      final widget = GlassLargeTitle(text: 'T', controller: controller);
      expect(
        widget.padding,
        isA<EdgeInsetsDirectional>(),
        reason: 'Default padding must be EdgeInsetsDirectional so it mirrors '
            'correctly under RTL without callers having to opt in.',
      );
    });

    testWidgets('default searchBarPadding is EdgeInsetsDirectional',
        (tester) async {
      final widget = GlassLargeTitle(
        text: 'T',
        controller: controller,
        searchBar: const SizedBox(),
      );
      expect(
        widget.searchBarPadding,
        isA<EdgeInsetsDirectional>(),
        reason: 'Default searchBarPadding must be EdgeInsetsDirectional.',
      );
    });

    // ── 2. Default padding resolves symmetrically ──────────────────────────

    testWidgets('default padding resolves to 24 on both sides in LTR',
        (tester) async {
      final widget = GlassLargeTitle(text: 'T', controller: controller);
      final resolved = widget.padding.resolve(TextDirection.ltr);
      expect(resolved.left, 24.0);
      expect(resolved.right, 24.0);
      expect(resolved.top, 0.0);
      expect(resolved.bottom, 8.0);
    });

    testWidgets('default padding resolves to 24 on both sides in RTL',
        (tester) async {
      // start=24 → physical right; end=24 → physical left under RTL.
      // Both sides are 24 so visual result is symmetric — but the directional
      // contract is correct (start is the logical leading edge).
      final widget = GlassLargeTitle(text: 'T', controller: controller);
      final resolved = widget.padding.resolve(TextDirection.rtl);
      expect(resolved.right, 24.0, reason: 'start(24) → physical right in RTL');
      expect(resolved.left, 24.0, reason: 'end(24) → physical left in RTL');
    });

    // ── 3. Custom asymmetric EdgeInsetsDirectional padding ─────────────────

    testWidgets(
        'EdgeInsetsDirectional.only(start:32) → left=32 in LTR, right=32 in RTL',
        (tester) async {
      // This is the key case: a caller who passes an asymmetric directional
      // padding should get correct physical mirroring.
      const customPadding = EdgeInsetsDirectional.only(start: 32, end: 8);

      // LTR: start → left, end → right.
      final ltr = customPadding.resolve(TextDirection.ltr);
      expect(ltr.left, 32.0, reason: 'start=32 → left in LTR');
      expect(ltr.right, 8.0, reason: 'end=8 → right in LTR');

      // RTL: start → right (leading), end → left (trailing).
      final rtl = customPadding.resolve(TextDirection.rtl);
      expect(rtl.right, 32.0, reason: 'start=32 → right in RTL');
      expect(rtl.left, 8.0, reason: 'end=8 → left in RTL');
    });

    testWidgets('custom padding renders correctly in LTR', (tester) async {
      await tester.pumpWidget(ltrApp(
        CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'نامه‌ها',
              controller: controller,
              padding: const EdgeInsetsDirectional.only(
                  start: 32, end: 8, bottom: 8),
            ),
          ],
        ),
      ));
      // Locate the Padding that directly wraps the title Row.
      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(GlassLargeTitle),
              matching: find.byType(Padding),
            )
            .first,
      );
      final resolved = padding.padding.resolve(TextDirection.ltr);
      expect(resolved.left, 32.0);
      expect(resolved.right, 8.0);
    });

    testWidgets('custom padding renders correctly in RTL', (tester) async {
      await tester.pumpWidget(rtlApp(
        CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'نامه‌ها',
              controller: controller,
              padding: const EdgeInsetsDirectional.only(
                  start: 32, end: 8, bottom: 8),
            ),
          ],
        ),
      ));
      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(GlassLargeTitle),
              matching: find.byType(Padding),
            )
            .first,
      );
      final resolved = padding.padding.resolve(TextDirection.rtl);
      // start=32 is on the leading edge; in RTL that is the physical right.
      expect(resolved.right, 32.0,
          reason: 'start=32 should be on physical right in RTL');
      expect(resolved.left, 8.0,
          reason: 'end=8 should be on physical left in RTL');
    });

    // ── 4. searchBarPadding mirrors in RTL ─────────────────────────────────

    testWidgets('custom searchBarPadding mirrors correctly under RTL',
        (tester) async {
      await tester.pumpWidget(rtlApp(
        CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'بحث',
              controller: controller,
              searchBar: const SizedBox(key: Key('sb')),
              searchBarPadding: const EdgeInsetsDirectional.only(
                start: 20,
                end: 4,
                top: 4,
                bottom: 4,
              ),
            ),
          ],
        ),
      ));
      // The searchBar Padding is the one that wraps the key('sb') SizedBox.
      final searchPadding = tester.widget<Padding>(
        find.ancestor(
          of: find.byKey(const Key('sb')),
          matching: find.byType(Padding),
        ),
      );
      final resolved = searchPadding.padding.resolve(TextDirection.rtl);
      expect(resolved.right, 20.0, reason: 'start=20 → physical right in RTL');
      expect(resolved.left, 4.0, reason: 'end=4 → physical left in RTL');
    });

    // ── 5. Transform.scale alignment ──────────────────────────────────────

    testWidgets('rubber-band scale uses AlignmentDirectional.bottomStart',
        (tester) async {
      await tester.pumpWidget(rtlApp(
        CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(text: 'Title', controller: controller),
          ],
        ),
      ));
      final transforms = tester.widgetList<Transform>(find.byType(Transform));
      final hasBottomStart = transforms
          .any((t) => t.alignment == AlignmentDirectional.bottomStart);
      expect(
        hasBottomStart,
        isTrue,
        reason:
            'GlassLargeTitle must scale from AlignmentDirectional.bottomStart '
            'so the anchor is on the logical leading edge in both LTR and RTL.',
      );
    });

    // ── 6. Backwards compatibility ─────────────────────────────────────────

    testWidgets('physical EdgeInsets passed as padding is still accepted',
        (tester) async {
      // EdgeInsets IS an EdgeInsetsGeometry — the API accepts both.
      // Callers who already pass EdgeInsets.symmetric or EdgeInsets.all will
      // not get a compile error or runtime crash; they just won't get automatic
      // RTL mirroring (their choice).
      await tester.pumpWidget(ltrApp(
        CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            GlassLargeTitle(
              text: 'Legacy',
              controller: controller,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            ),
          ],
        ),
      ));
      expect(find.text('Legacy'), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // Accessibility — heading and one title through the collapse
  // ─────────────────────────────────────────────────────────────────────────

  group('GlassLargeTitle accessibility', () {
    const apple = TargetPlatformVariant(
      {TargetPlatform.iOS, TargetPlatform.macOS},
    );

    late GlassLargeTitleController controller;

    setUp(() => controller = GlassLargeTitleController());
    tearDown(() => controller.dispose());

    /// A root page as an app builds it: the bar and the large title share
    /// [controller], and the large title starts below the bar.
    Widget page() {
      return CupertinoApp(
        home: GlassScaffold(
          appBar: GlassAppBar(
            title: const Text('Chats'),
            largeTitleController: controller,
          ),
          body: CustomScrollView(
            controller: controller.scrollController,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 44)),
              GlassLargeTitle(text: 'Chats', controller: controller),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => SizedBox(height: 44, child: Text('Row $i')),
                  childCount: 30,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Finder largeTitle() => find.descendant(
          of: find.byType(GlassLargeTitle),
          matching: find.text('Chats'),
        );

    Finder barTitle() => find.descendant(
          of: find.byType(GlassAppBar),
          matching: find.text('Chats'),
        );

    void expectLevel1Heading(SemanticsData data) {
      // macOS reads AXHeading from the header flag; iOS gives the header
      // trait (the headings rotor) only to a node with a heading level.
      expect(data.flagsCollection.isHeader, isTrue, reason: 'header flag');
      expect(data.headingLevel, 1, reason: 'heading level');
    }

    testWidgets('the large title is a level-1 heading', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(page());
      await tester.pump();

      final data = tester.getSemantics(largeTitle()).getSemanticsData();
      expect(data.label, 'Chats');
      expectLevel1Heading(data);
      handle.dispose();
    }, variant: apple);

    testWidgets(
      'one title is read at every scroll offset, never an invisible one',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(page());
        await tester.pump();

        var sawLarge = false;
        var sawBar = false;
        // Walk both down (collapse) and back up (expand through hysteresis).
        final offsets = [
          for (var offset = 0.0; offset <= 120; offset += 4) offset,
          for (var offset = 116.0; offset >= 0; offset -= 4) offset,
        ];
        for (final offset in offsets) {
          controller.scrollController.jumpTo(offset);
          await tester.pump();
          final progress = controller.collapseProgress;
          final at = 'at offset $offset (collapseProgress '
              '${progress.toStringAsFixed(2)})';

          final read = find.semantics.byLabel('Chats').evaluate().toList();
          expect(read, hasLength(1), reason: 'titles read $at');

          final barShows = isLargeTitleInlineVisible(controller, progress);
          final shown = barShows ? barTitle() : largeTitle();
          expect(
            tester.getSemantics(shown).id,
            read.single.id,
            reason: '${barShows ? 'bar' : 'large'} title read $at',
          );
          if (barShows) {
            sawBar = true;
          } else {
            sawLarge = true;
          }
        }
        controller.scrollController.jumpTo(120);
        await tester.pumpAndSettle();
        expect(controller.collapseProgress, 1.0);
        expect(sawLarge && sawBar, isTrue);
        // Collapsed, the bar title is the page's heading.
        expectLevel1Heading(tester.getSemantics(barTitle()).getSemanticsData());
        handle.dispose();
      },
      variant: apple,
    );

    testWidgets(
      'respects horizontal MediaQuery.padding in landscape for both title and '
      'searchBar without double-padding inside SafeArea',
      (tester) async {
        tester.view
          ..physicalSize = const Size(844, 390)
          ..devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(844, 390),
              padding: EdgeInsets.fromLTRB(59, 0, 59, 21),
            ),
            child: CupertinoApp(
              home: Scaffold(
                body: CustomScrollView(
                  controller: ctrl.scrollController,
                  slivers: [
                    GlassLargeTitle(
                      text: 'Landscape',
                      controller: ctrl,
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        16,
                        16,
                        8,
                      ),
                      searchBarPadding:
                          const EdgeInsetsDirectional.symmetric(horizontal: 16),
                      searchBar: const SizedBox(
                        key: Key('landscape_search'),
                        width: double.infinity,
                        height: 44,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.getTopLeft(find.text('Landscape')).dx, 75.0);
        final searchRect =
            tester.getRect(find.byKey(const Key('landscape_search')));
        expect(searchRect.left, 75.0);
        expect(searchRect.right, 844.0 - 75.0);

        // Inside SafeArea (which consumes MediaQuery.padding), neither title
        // nor searchBar is double-padded.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(844, 390),
              padding: EdgeInsets.fromLTRB(59, 0, 59, 21),
            ),
            child: CupertinoApp(
              home: Scaffold(
                body: SafeArea(
                  child: CustomScrollView(
                    controller: ctrl.scrollController,
                    slivers: [
                      GlassLargeTitle(
                        text: 'Landscape',
                        controller: ctrl,
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          16,
                          16,
                          8,
                        ),
                        searchBarPadding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 16,
                        ),
                        searchBar: const SizedBox(
                          key: Key('landscape_search'),
                          width: double.infinity,
                          height: 44,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.getTopLeft(find.text('Landscape')).dx, 75.0);
        final safeSearchRect =
            tester.getRect(find.byKey(const Key('landscape_search')));
        expect(safeSearchRect.left, 75.0);
        expect(safeSearchRect.right, 844.0 - 75.0);
      },
      variant: apple,
    );

    testWidgets(
      'remounting CustomScrollView at offset 0 resets collapseProgress to 0',
      (tester) async {
        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);
        var showList = true;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('Inbox'),
                    largeTitleController: ctrl,
                  ),
                  body: showList
                      ? CustomScrollView(
                          controller: ctrl.scrollController,
                          slivers: [
                            GlassLargeTitle(
                              text: 'Inbox',
                              controller: ctrl,
                            ),
                            SliverList.builder(
                              itemCount: 40,
                              itemBuilder: (_, i) => SizedBox(
                                height: 50,
                                child: Text('Row $i'),
                              ),
                            ),
                          ],
                        )
                      : const Center(child: Text('Loading')),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        ctrl.scrollController.jumpTo(200);
        await tester.pumpAndSettle();
        expect(ctrl.collapseProgress, 1.0);

        setState(() => showList = false);
        await tester.pumpAndSettle();
        setState(() => showList = true);
        await tester.pumpAndSettle();

        expect(ctrl.scrollController.offset, 0.0);
        expect(ctrl.collapseProgress, 0.0);
        expect(isLargeTitleInlineVisible(ctrl, ctrl.collapseProgress), isFalse);
      },
      variant: apple,
    );

    testWidgets(
      'showInlineTitleWhenDetached shows inline heading on frame 1 when '
      'unmounted and hides it on frame 1 when mounted',
      (tester) async {
        final handle = tester.ensureSemantics();
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrl.dispose);
        var showLarge = true;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('Projects'),
                    largeTitleController: ctrl,
                  ),
                  body: showLarge
                      ? CustomScrollView(
                          controller: ctrl.scrollController,
                          slivers: [
                            GlassLargeTitle(
                              text: 'Projects',
                              controller: ctrl,
                            ),
                            SliverList.builder(
                              itemCount: 20,
                              itemBuilder: (_, i) => SizedBox(
                                height: 50,
                                child: Text('Item $i'),
                              ),
                            ),
                          ],
                        )
                      : const Center(child: Text('Empty')),
                );
              },
            ),
          ),
        );
        // Frame 1 with GlassLargeTitle mounted: exactly one heading (no flash).
        expect(hasLargeTitleAttached(ctrl), isTrue);
        final mountedHeadings =
            find.semantics.byLabel('Projects').evaluate().toList();
        expect(mountedHeadings, hasLength(1));
        expectLevel1Heading(mountedHeadings.single.getSemanticsData());

        // Frame 1 after unmounting GlassLargeTitle: inline title takes over immediately.
        setState(() => showLarge = false);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isFalse);
        final detachedHeadings =
            find.semantics.byLabel('Projects').evaluate().toList();
        expect(detachedHeadings, hasLength(1));
        expectLevel1Heading(detachedHeadings.single.getSemanticsData());

        // Frame 1 after remounting GlassLargeTitle: hands back immediately.
        setState(() => showLarge = true);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isTrue);
        final remountedHeadings =
            find.semantics.byLabel('Projects').evaluate().toList();
        expect(remountedHeadings, hasLength(1));
        expectLevel1Heading(remountedHeadings.single.getSemanticsData());
        handle.dispose();
      },
      variant: apple,
    );

    testWidgets(
      'showInlineTitleWhenDetached mounts title once, supports GlobalKey, '
      'and preserves child State across detached <-> attached toggles',
      (tester) async {
        final handle = tester.ensureSemantics();
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrl.dispose);

        final titleKey = GlobalKey<_TitleStateProbeState>();
        var initCount = 0;
        var disposeCount = 0;
        var showLarge = false;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: _TitleStateProbe(
                      key: titleKey,
                      label: 'Home',
                      onInit: () => initCount++,
                      onDispose: () => disposeCount++,
                    ),
                    largeTitleController: ctrl,
                  ),
                  body: showLarge
                      ? CustomScrollView(
                          controller: ctrl.scrollController,
                          slivers: [
                            GlassLargeTitle(
                              text: 'Home',
                              controller: ctrl,
                            ),
                            SliverList.builder(
                              itemCount: 20,
                              itemBuilder: (_, i) => SizedBox(
                                height: 50,
                                child: Text('Item $i'),
                              ),
                            ),
                          ],
                        )
                      : const Center(child: Text('Empty')),
                );
              },
            ),
          ),
        );

        // Mounted once while detached; GlobalKey resolves to the single State.
        expect(initCount, 1);
        expect(disposeCount, 0);
        final initialState = titleKey.currentState;
        expect(initialState, isNotNull);
        expect(hasLargeTitleAttached(ctrl), isFalse);
        expect(find.semantics.byLabel('Home').evaluate(), hasLength(1));

        // Attach GlassLargeTitle: State is preserved and inline heading hides.
        setState(() => showLarge = true);
        await tester.pump();
        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(identical(titleKey.currentState, initialState), isTrue);
        expect(hasLargeTitleAttached(ctrl), isTrue);
        expect(find.semantics.byLabel('Home').evaluate(), hasLength(1));

        // Detach GlassLargeTitle again: State is still the same instance.
        setState(() => showLarge = false);
        await tester.pump();
        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(identical(titleKey.currentState, initialState), isTrue);
        expect(hasLargeTitleAttached(ctrl), isFalse);
        expect(find.semantics.byLabel('Home').evaluate(), hasLength(1));
        handle.dispose();
      },
      variant: apple,
    );

    for (final showDetached in [false, true]) {
      testWidgets(
        'remounting scrolled CustomScrollView at offset 0 has single large '
        'heading on frame 1 and no dismiss spring '
        '(showInlineTitleWhenDetached: $showDetached)',
        (tester) async {
          final handle = tester.ensureSemantics();
          final ctrl = GlassLargeTitleController(
            showInlineTitleWhenDetached: showDetached,
          );
          addTearDown(ctrl.dispose);
          var showList = true;
          late StateSetter setState;

          await tester.pumpWidget(
            CupertinoApp(
              home: StatefulBuilder(
                builder: (context, setter) {
                  setState = setter;
                  return GlassScaffold(
                    appBar: GlassAppBar(
                      title: const Text('Inbox'),
                      largeTitleController: ctrl,
                    ),
                    body: showList
                        ? CustomScrollView(
                            controller: ctrl.scrollController,
                            slivers: [
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 44),
                              ),
                              GlassLargeTitle(
                                text: 'Inbox',
                                controller: ctrl,
                              ),
                              SliverList.builder(
                                itemCount: 40,
                                itemBuilder: (_, i) => SizedBox(
                                  height: 50,
                                  child: Text('Row $i'),
                                ),
                              ),
                            ],
                          )
                        : const Center(child: Text('Loading')),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Scroll until collapsed and inline bar title is fully settled.
          ctrl.scrollController.jumpTo(200);
          await tester.pumpAndSettle();
          expect(ctrl.collapseProgress, 1.0);
          expect(
              isLargeTitleInlineVisible(ctrl, ctrl.collapseProgress), isTrue);

          // Unmount the CustomScrollView, then remount it fresh at offset 0.
          setState(() => showList = false);
          await tester.pumpAndSettle();
          setState(() => showList = true);
          await tester.pump();

          // Frame 1 (before pumpAndSettle): exactly ONE heading (the large
          // title, not the inline bar title) and zero dismiss-spring callbacks.
          expect(ctrl.collapseProgress, 0.0);
          final frame1Headings =
              find.semantics.byLabel('Inbox').evaluate().toList();
          expect(frame1Headings, hasLength(1));
          final largeTitleFinder = find.descendant(
            of: find.byType(GlassLargeTitle),
            matching: find.text('Inbox'),
          );
          expect(
            frame1Headings.single.id,
            tester.getSemantics(largeTitleFinder).id,
          );
          expectLevel1Heading(frame1Headings.single.getSemanticsData());
          expect(tester.binding.transientCallbackCount, 0);

          // Frame 2: post-frame rebuild settles cleanly with no animation.
          await tester.pump();
          expect(tester.binding.transientCallbackCount, 0);
          final frame2Headings =
              find.semantics.byLabel('Inbox').evaluate().toList();
          expect(frame2Headings, hasLength(1));
          expect(
            frame2Headings.single.id,
            tester.getSemantics(largeTitleFinder).id,
          );
          handle.dispose();
        },
        variant: apple,
      );
    }

    testWidgets(
      'two CustomScrollViews temporarily sharing scrollController do not crash',
      (tester) async {
        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);
        var showBoth = true;
        late StateSetter setState;

        Widget buildScrollView(String prefix) => CustomScrollView(
              controller: ctrl.scrollController,
              scrollBehavior:
                  const CupertinoScrollBehavior().copyWith(scrollbars: false),
              slivers: [
                GlassLargeTitle(text: '$prefix Title', controller: ctrl),
                SliverList.builder(
                  itemCount: 30,
                  itemBuilder: (_, i) => SizedBox(
                    height: 50,
                    child: Text('$prefix $i'),
                  ),
                ),
              ],
            );

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('Switch'),
                    largeTitleController: ctrl,
                  ),
                  body: Stack(
                    children: [
                      buildScrollView('Incoming'),
                      if (showBoth) buildScrollView('Outgoing'),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();
        expect(ctrl.scrollController.positions.length, 2);

        // Trigger scroll updates and height measurement while 2 positions exist.
        ctrl.scrollController.positions.first.jumpTo(150);
        ctrl.reportMeasuredHeight(60.0);
        await tester.pump();
        // While 2 positions are attached, collapseProgress stays at 0.0.
        expect(ctrl.collapseProgress, 0.0);

        // Once the outgoing scroll view unmounts (2 -> 1), onDetach syncs
        // collapseProgress to the surviving position's offset (150) immediately
        // without requiring another scroll event.
        setState(() => showBoth = false);
        await tester.pump();
        expect(ctrl.scrollController.positions.length, 1);
        expect(ctrl.collapseProgress, 1.0);
        await tester.pumpAndSettle();
        expect(ctrl.collapseProgress, 1.0);
      },
      variant: apple,
    );

    testWidgets(
      'remounting CustomScrollView at scrolled offset 200 reveals inline '
      'title on frame 1 with showInlineTitleWhenDetached: false',
      (tester) async {
        final handle = tester.ensureSemantics();
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: false,
        );
        addTearDown(ctrl.dispose);
        final bucket = PageStorageBucket();
        var showList = true;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: PageStorage(
              bucket: bucket,
              child: StatefulBuilder(
                builder: (context, setter) {
                  setState = setter;
                  return GlassScaffold(
                    appBar: GlassAppBar(
                      title: const Text('Archive'),
                      largeTitleController: ctrl,
                    ),
                    body: showList
                        ? CustomScrollView(
                            key: const PageStorageKey<String>('archive_list'),
                            controller: ctrl.scrollController,
                            slivers: [
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 44),
                              ),
                              GlassLargeTitle(
                                text: 'Archive',
                                controller: ctrl,
                              ),
                              SliverList.builder(
                                itemCount: 40,
                                itemBuilder: (_, i) => SizedBox(
                                  height: 50,
                                  child: Text('Row $i'),
                                ),
                              ),
                            ],
                          )
                        : const Center(child: Text('Paused')),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll to 200 so PageStorage records offset 200.0, then unmount.
        ctrl.scrollController.jumpTo(200);
        await tester.pumpAndSettle();
        expect(ctrl.collapseProgress, 1.0);

        // Reset controller state to 0 by mounting a fresh scroll view at 0,
        // then unmount it and remount the stored scrolled view at 200.
        setState(() => showList = false);
        await tester.pumpAndSettle();

        // Simulate a fresh controller whose _visible starts at false while
        // PageStorage restores the remounted scroll view at offset 200.0.
        final freshCtrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: false,
        );
        addTearDown(freshCtrl.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: PageStorage(
              bucket: bucket,
              child: GlassScaffold(
                appBar: GlassAppBar(
                  title: const Text('Archive'),
                  largeTitleController: freshCtrl,
                ),
                body: CustomScrollView(
                  key: const PageStorageKey<String>('archive_list'),
                  controller: freshCtrl.scrollController,
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 44)),
                    GlassLargeTitle(text: 'Archive', controller: freshCtrl),
                    SliverList.builder(
                      itemCount: 40,
                      itemBuilder: (_, i) => SizedBox(
                        height: 50,
                        child: Text('Row $i'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Frame 1: inline bar title must already be revealed (no blank bar).
        expect(freshCtrl.scrollController.offset, 200.0);
        expect(freshCtrl.collapseProgress, 1.0);
        final frame1Headings =
            find.semantics.byLabel('Archive').evaluate().toList();
        expect(frame1Headings, hasLength(1));
        final archiveBarTitle = find.descendant(
          of: find.byType(GlassAppBar),
          matching: find.text('Archive'),
        );
        expect(
          frame1Headings.single.id,
          tester.getSemantics(archiveBarTitle).id,
        );
        expectLevel1Heading(frame1Headings.single.getSemanticsData());

        RenderObject? gate = tester.renderObject(archiveBarTitle);
        while (gate != null &&
            gate.runtimeType.toString() != '_RenderLargeTitleInlineGate') {
          gate = gate.parent;
        }
        expect(gate, isNotNull);
        final opacityProp = gate!
            .toDiagnosticsNode()
            .getProperties()
            .firstWhere((p) => p.name == 'effectiveOpacity');
        expect(opacityProp.value, 1.0);
        handle.dispose();
      },
      variant: apple,
    );

    testWidgets(
      'swapping largeTitleController between showInlineTitleWhenDetached false '
      'and true preserves title child State',
      (tester) async {
        final ctrlFalse = GlassLargeTitleController(
          showInlineTitleWhenDetached: false,
        );
        final ctrlTrue = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrlFalse.dispose);
        addTearDown(ctrlTrue.dispose);

        final titleKey = GlobalKey<_TitleStateProbeState>();
        var initCount = 0;
        var disposeCount = 0;

        Widget buildWith(GlassLargeTitleController active) => CupertinoApp(
              home: GlassScaffold(
                appBar: GlassAppBar(
                  title: _TitleStateProbe(
                    key: titleKey,
                    label: 'Swap',
                    onInit: () => initCount++,
                    onDispose: () => disposeCount++,
                  ),
                  largeTitleController: active,
                ),
                body: const Center(child: Text('Body')),
              ),
            );

        await tester.pumpWidget(buildWith(ctrlFalse));
        final firstState = titleKey.currentState;
        expect(initCount, 1);
        expect(disposeCount, 0);

        await tester.pumpWidget(buildWith(ctrlTrue));
        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(identical(titleKey.currentState, firstState), isTrue);
      },
      variant: apple,
    );

    RenderProxyBox findInlineGate(WidgetTester tester, Finder barTitle) {
      RenderObject? current = tester.renderObject(barTitle);
      while (current != null &&
          current.runtimeType.toString() != '_RenderLargeTitleInlineGate') {
        current = current.parent;
      }
      expect(current, isNotNull);
      return current! as RenderProxyBox;
    }

    double inlineGateOpacity(WidgetTester tester, Finder barTitle) {
      final gate = findInlineGate(tester, barTitle);
      return gate
          .toDiagnosticsNode()
          .getProperties()
          .firstWhere((p) => p.name == 'effectiveOpacity')
          .value! as double;
    }

    double inlineGateDouble(
      WidgetTester tester,
      Finder barTitle,
      String name,
    ) {
      final gate = findInlineGate(tester, barTitle);
      return gate
          .toDiagnosticsNode()
          .getProperties()
          .firstWhere((p) => p.name == name)
          .value! as double;
    }

    RenderProxyBox findLargePaintGate(WidgetTester tester, Finder largeTitle) {
      RenderObject? current = tester.renderObject(largeTitle);
      while (current != null) {
        if (current.runtimeType.toString() == '_RenderLargeTitlePaintGate') {
          return current as RenderProxyBox;
        }
        current = current.parent;
      }
      fail('Expected an ancestor _RenderLargeTitlePaintGate for $largeTitle');
    }

    double largePaintGateOpacity(WidgetTester tester, Finder largeTitle) {
      final gate = findLargePaintGate(tester, largeTitle);
      return gate
          .toDiagnosticsNode()
          .getProperties()
          .firstWhere((p) => p.name == 'effectiveOpacity')
          .value! as double;
    }

    testWidgets(
      'remounting at offset 0 mid-dismiss-spring stops the dismiss spring '
      'immediately even when collapseProgress is already 0.0',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final ctrl = GlassLargeTitleController();
          addTearDown(ctrl.dispose);
          var showList = true;
          late StateSetter setState;

          await tester.pumpWidget(
            CupertinoApp(
              home: StatefulBuilder(
                builder: (context, setter) {
                  setState = setter;
                  return GlassScaffold(
                    appBar: GlassAppBar(
                      title: const Text('Feed'),
                      largeTitleController: ctrl,
                    ),
                    body: showList
                        ? CustomScrollView(
                            controller: ctrl.scrollController,
                            slivers: [
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 44),
                              ),
                              GlassLargeTitle(text: 'Feed', controller: ctrl),
                              SliverList.builder(
                                itemCount: 40,
                                itemBuilder: (_, i) => SizedBox(
                                  height: 50,
                                  child: Text('Row $i'),
                                ),
                              ),
                            ],
                          )
                        : const Center(child: Text('Loading')),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          final barTitle = find.descendant(
            of: find.byType(GlassAppBar),
            matching: find.text('Feed'),
          );

          // Scroll to 200 -> settled inline visible, then jump to 0 to launch
          // the 670 ms dismiss spring while collapseProgress is already 0.0.
          ctrl.scrollController.jumpTo(200);
          await tester.pumpAndSettle();
          ctrl.scrollController.jumpTo(0);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(ctrl.collapseProgress, 0.0);
          expect(inlineGateOpacity(tester, barTitle), greaterThan(0.1));
          expect(tester.binding.transientCallbackCount, greaterThan(0));

          // Unmount and remount a fresh CustomScrollView at offset 0 mid-spring.
          setState(() => showList = false);
          await tester.pump();
          setState(() => showList = true);
          await tester.pump();

          // Dismiss spring must stop immediately on frame 1 of remount.
          expect(ctrl.collapseProgress, 0.0);
          expect(inlineGateOpacity(tester, barTitle), 0.0);
          expect(tester.binding.transientCallbackCount, 0);
          final headings = find.semantics.byLabel('Feed').evaluate().toList();
          expect(headings, hasLength(1));
        } finally {
          handle.dispose();
        }
      },
      variant: apple,
    );

    testWidgets(
      'transient second ScrollPosition attach does not clobber '
      'collapseProgress, and 2 -> 1 detach syncs frame 1 with single heading '
      'and no animation',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final ctrl = GlassLargeTitleController();
          addTearDown(ctrl.dispose);
          var showPrimary = true;
          var showSecondary = false;
          late StateSetter setState;

          Widget buildView(String keyName) => CustomScrollView(
                key: ValueKey<String>(keyName),
                controller: ctrl.scrollController,
                scrollBehavior:
                    const CupertinoScrollBehavior().copyWith(scrollbars: false),
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 44)),
                  GlassLargeTitle(text: 'Library', controller: ctrl),
                  SliverList.builder(
                    itemCount: 40,
                    itemBuilder: (_, i) => SizedBox(
                      height: 50,
                      child: Text('$keyName $i'),
                    ),
                  ),
                ],
              );

          await tester.pumpWidget(
            CupertinoApp(
              home: StatefulBuilder(
                builder: (context, setter) {
                  setState = setter;
                  return GlassScaffold(
                    appBar: GlassAppBar(
                      title: const Text('Library'),
                      largeTitleController: ctrl,
                    ),
                    body: Stack(
                      children: [
                        if (showPrimary) buildView('primary'),
                        if (showSecondary) buildView('secondary'),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          final barTitle = find.descendant(
            of: find.byType(GlassAppBar),
            matching: find.text('Library'),
          );

          // Scroll primary to 200 (collapsed, inline title fully visible).
          ctrl.scrollController.jumpTo(200);
          await tester.pumpAndSettle();
          expect(ctrl.collapseProgress, 1.0);
          expect(inlineGateOpacity(tester, barTitle), 1.0);

          // Mount a transient second ScrollPosition at offset 0: must NOT clobber
          // primary's collapseProgress (1.0) or inline visibility.
          setState(() => showSecondary = true);
          await tester.pump();
          expect(ctrl.scrollController.positions.length, 2);
          expect(ctrl.collapseProgress, 1.0);
          expect(inlineGateOpacity(tester, barTitle), 1.0);

          // Detach primary (2 -> 1) so secondary at offset 0 is the sole
          // surviving position: onDetach syncs synchronously during finalizeTree
          // with zero duplicate headings, zero 1-frame blank title gap, and
          // zero spring animation.
          setState(() => showPrimary = false);
          await tester.pump();
          expect(ctrl.scrollController.positions.length, 1);
          expect(ctrl.collapseProgress, 0.0);
          expect(inlineGateOpacity(tester, barTitle), 0.0);
          final inlineGateFrame1 = findInlineGate(tester, barTitle);
          expect(
              inlineGateFrame1.paintsChild(inlineGateFrame1.child!), isFalse);
          final survivingLargeFrame1 = find.descendant(
            of: find.byType(GlassLargeTitle),
            matching: find.text('Library'),
          );
          final largeGateFrame1 =
              findLargePaintGate(tester, survivingLargeFrame1);
          expect(largePaintGateOpacity(tester, survivingLargeFrame1), 1.0);
          expect(largeGateFrame1.paintsChild(largeGateFrame1.child!), isTrue);
          expect(largeGateFrame1.needsCompositing, isFalse);
          expect(tester.binding.transientCallbackCount, 0);
          expect(find.semantics.byLabel('Library').evaluate(), hasLength(1));

          // Next frame flushes the updated semantics tree with surviving large
          // title as the single heading and still zero animation.
          await tester.pump();
          expect(tester.binding.transientCallbackCount, 0);
          final syncedAt0 =
              find.semantics.byLabel('Library').evaluate().toList();
          expect(syncedAt0, hasLength(1));
          final survivingLarge = find.descendant(
            of: find.byType(GlassLargeTitle),
            matching: find.text('Library'),
          );
          expect(syncedAt0.single.id, tester.getSemantics(survivingLarge).id);
          expect(largePaintGateOpacity(tester, survivingLarge), 1.0);

          // Now test the reverse 2 -> 1 transition: mount primary again (now at
          // offset 0), scroll secondary to 50 (partially still in viewport but
          // past the 0.85 handover threshold), then detach primary so secondary
          // becomes sole surviving position.
          setState(() => showPrimary = true);
          await tester.pump();
          expect(ctrl.scrollController.positions.length, 2);
          ctrl.scrollController.positions.first.jumpTo(50);
          await tester.pump();
          expect(ctrl.collapseProgress, 0.0);

          setState(() => showPrimary = false);
          await tester.pump();
          expect(ctrl.scrollController.positions.length, 1);
          expect(ctrl.collapseProgress, greaterThanOrEqualTo(0.85));
          expect(inlineGateOpacity(tester, barTitle), 1.0);
          expect(largePaintGateOpacity(tester, survivingLarge), 0.0);
          final largeGateAt50 = findLargePaintGate(tester, survivingLarge);
          expect(largeGateAt50.paintsChild(largeGateAt50.child!), isFalse);
          expect(largeGateAt50.needsCompositing, isFalse);
          expect(tester.binding.transientCallbackCount, 0);
          expect(find.semantics.byLabel('Library').evaluate(), hasLength(1));

          await tester.pump();
          expect(tester.binding.transientCallbackCount, 0);
          final syncedAt50 =
              find.semantics.byLabel('Library').evaluate().toList();
          expect(syncedAt50, hasLength(1));
          expect(syncedAt50.single.id, tester.getSemantics(barTitle).id);
        } finally {
          handle.dispose();
        }
      },
      variant: apple,
    );

    testWidgets(
      'scrolling while GlassLargeTitle is detached under '
      'showInlineTitleWhenDetached: true starts no spring ticker',
      (tester) async {
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrl.dispose);
        var showLarge = false;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  edgeFade: false,
                  appBar: GlassAppBar(
                    title: const Text('Detached'),
                    largeTitleController: ctrl,
                    surfaceStyle: GlassAppBarSurfaceStyle.transparent,
                  ),
                  body: CustomScrollView(
                    controller: ctrl.scrollController,
                    scrollBehavior: const CupertinoScrollBehavior()
                        .copyWith(scrollbars: false),
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 44)),
                      if (showLarge)
                        GlassLargeTitle(text: 'Detached', controller: ctrl),
                      SliverFixedExtentList.builder(
                        itemExtent: 50,
                        itemCount: 40,
                        itemBuilder: (_, i) => Text('Item $i'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(hasLargeTitleAttached(ctrl), isFalse);

        final barTitle = find.descendant(
          of: find.byType(GlassAppBar),
          matching: find.text('Detached'),
        );

        // Scroll past reveal threshold while detached: no spring ticker may run.
        // Flutter's ScrollPosition schedules one post-layout ScrollMetricsNotification
        // microtask for _ScrollSemantics, so after flushing Frame 1 there must
        // be zero transient ticker callbacks and pumpAndSettle settles in 1 frame.
        ctrl.scrollController.jumpTo(200);
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0);
        expect(await tester.pumpAndSettle(), 1);
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(inlineGateOpacity(tester, barTitle), 1.0);

        // Scroll back to 0 while detached: still no spring ticker.
        ctrl.scrollController.jumpTo(0);
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0);
        expect(await tester.pumpAndSettle(), 1);
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(inlineGateOpacity(tester, barTitle), 1.0);

        // Scroll to 200 again, then mount GlassLargeTitle: inline stays visible.
        ctrl.scrollController.jumpTo(200);
        await tester.pump();
        setState(() => showLarge = true);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isTrue);
        expect(inlineGateOpacity(tester, barTitle), 1.0);
        expect(tester.binding.transientCallbackCount, 0);
      },
      variant: apple,
    );

    testWidgets(
      'swapping controller mid-spring with identical visible state stops the '
      'old spring cleanly',
      (tester) async {
        final ctrlA = GlassLargeTitleController();
        final ctrlB = GlassLargeTitleController();
        addTearDown(ctrlA.dispose);
        addTearDown(ctrlB.dispose);
        var active = ctrlA;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('SwapSpring'),
                    largeTitleController: active,
                  ),
                  body: CustomScrollView(
                    controller: active.scrollController,
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 44)),
                      GlassLargeTitle(text: 'SwapSpring', controller: active),
                      SliverList.builder(
                        itemCount: 40,
                        itemBuilder: (_, i) => SizedBox(
                          height: 50,
                          child: Text('Row $i'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barTitle = find.descendant(
          of: find.byType(GlassAppBar),
          matching: find.text('SwapSpring'),
        );

        // Collapse on ctrlA, then jump to 0 so both inline dismiss spring and
        // large-title handover fade are running with target _visible == false.
        ctrlA.scrollController.jumpTo(200);
        await tester.pumpAndSettle();
        ctrlA.scrollController.jumpTo(0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        expect(inlineGateOpacity(tester, barTitle), greaterThan(0.1));

        // Swap to fresh ctrlB (whose visible state is ALSO false): old spring
        // and handover fade must stop immediately instead of coasting.
        setState(() => active = ctrlB);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0);
        expect(inlineGateOpacity(tester, barTitle), 0.0);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0);
      },
      variant: apple,
    );

    testWidgets(
      '_RenderLargeTitleInlineGate.paintsChild reflects hidden, visible, and '
      'detached states',
      (tester) async {
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrl.dispose);
        var showLarge = true;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('GatePaint'),
                    largeTitleController: ctrl,
                  ),
                  body: showLarge
                      ? CustomScrollView(
                          controller: ctrl.scrollController,
                          slivers: [
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 44),
                            ),
                            GlassLargeTitle(
                              text: 'GatePaint',
                              controller: ctrl,
                            ),
                            SliverList.builder(
                              itemCount: 40,
                              itemBuilder: (_, i) => SizedBox(
                                height: 50,
                                child: Text('Row $i'),
                              ),
                            ),
                          ],
                        )
                      : const Center(child: Text('Empty')),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barTitle = find.descendant(
          of: find.byType(GlassAppBar),
          matching: find.text('GatePaint'),
        );
        final gate = findInlineGate(tester, barTitle);
        final child = gate.child!;

        // Attached & expanded -> hidden, paintsChild must be false.
        expect(gate.paintsChild(child), isFalse);

        // Attached & collapsed -> visible, paintsChild must be true.
        ctrl.scrollController.jumpTo(200);
        await tester.pumpAndSettle();
        expect(gate.paintsChild(child), isTrue);

        // Return to expanded -> hidden again.
        ctrl.scrollController.jumpTo(0);
        await tester.pumpAndSettle();
        expect(gate.paintsChild(child), isFalse);

        // Detach while at offset 0 -> detached override shows title, paintsChild true.
        setState(() => showLarge = false);
        await tester.pump();
        expect(gate.paintsChild(child), isTrue);
      },
      variant: apple,
    );

    testWidgets(
      'reportMeasuredHeight and reportSearchBarHeight reject non-finite and '
      'non-positive heights without poisoning progress',
      (tester) async {
        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);
        var notifyCount = 0;

        await tester.pumpWidget(
          CupertinoApp(
            home: CustomScrollView(
              controller: ctrl.scrollController,
              slivers: [
                SliverList.builder(
                  itemCount: 30,
                  itemBuilder: (_, i) => SizedBox(
                    height: 50,
                    child: Text('Row $i'),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Phase 1 midpoint: offset 26 / default 52 == 0.5.
        ctrl.scrollController.jumpTo(26);
        await tester.pump();
        expect(ctrl.collapseProgress, closeTo(0.5, 0.01));

        ctrl.addListener(() => notifyCount++);
        ctrl.reportMeasuredHeight(0);
        ctrl.reportMeasuredHeight(-24);
        ctrl.reportMeasuredHeight(double.nan);
        ctrl.reportMeasuredHeight(double.infinity);
        ctrl.reportMeasuredHeight(double.negativeInfinity);
        expect(notifyCount, 0);
        expect(ctrl.collapseProgress.isFinite, isTrue);
        expect(ctrl.collapseProgress, closeTo(0.5, 0.01));

        // Prove valid measurement still recalculates live progress.
        ctrl.reportMeasuredHeight(104);
        expect(notifyCount, 1);
        expect(ctrl.collapseProgress, closeTo(0.25, 0.01));

        // Phase 2 midpoint: offset 104 + 22 == 126 / default search 44 == 0.5.
        ctrl.scrollController.jumpTo(126);
        await tester.pump();
        expect(ctrl.collapseProgress, 1.0);
        expect(ctrl.searchBarCollapseProgress, closeTo(0.5, 0.01));

        notifyCount = 0;
        ctrl.reportSearchBarHeight(0);
        ctrl.reportSearchBarHeight(-12);
        ctrl.reportSearchBarHeight(double.nan);
        ctrl.reportSearchBarHeight(double.infinity);
        ctrl.reportSearchBarHeight(double.negativeInfinity);
        expect(notifyCount, 0);
        expect(ctrl.searchBarCollapseProgress.isFinite, isTrue);
        expect(ctrl.searchBarCollapseProgress, closeTo(0.5, 0.01));

        // Prove valid search bar measurement still recalculates live progress.
        ctrl.reportSearchBarHeight(88);
        expect(notifyCount, 1);
        expect(ctrl.searchBarCollapseProgress, closeTo(0.25, 0.01));
      },
      variant: apple,
    );

    testWidgets(
      'mid-spring detach inside LayoutBuilder and re-attach on same '
      'ScrollPosition settles at rest with zero ghost blur',
      (tester) async {
        final ctrl = GlassLargeTitleController(
          showInlineTitleWhenDetached: true,
        );
        addTearDown(ctrl.dispose);
        var hostWidth = 400.0;
        late StateSetter setState;

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setter) {
                setState = setter;
                return GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('BlurGuard'),
                    largeTitleController: ctrl,
                  ),
                  body: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: hostWidth,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final showLarge = constraints.maxWidth >= 350;
                          return CustomScrollView(
                            controller: ctrl.scrollController,
                            slivers: [
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 44),
                              ),
                              if (showLarge)
                                GlassLargeTitle(
                                  text: 'BlurGuard',
                                  controller: ctrl,
                                ),
                              SliverList.builder(
                                itemCount: 40,
                                itemBuilder: (_, i) => SizedBox(
                                  height: 50,
                                  child: Text('Row $i'),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barTitle = find.descendant(
          of: find.byType(GlassAppBar),
          matching: find.text('BlurGuard'),
        );

        // 1) Mid-dismiss-spring detach during flushLayout() + re-attach at 0.
        ctrl.scrollController.jumpTo(200);
        await tester.pumpAndSettle();
        expect(inlineGateOpacity(tester, barTitle), 1.0);

        ctrl.scrollController.jumpTo(0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(inlineGateOpacity(tester, barTitle), greaterThan(0.1));
        expect(inlineGateOpacity(tester, barTitle), lessThan(0.95));
        expect(
          inlineGateDouble(tester, barTitle, 'effectiveBlurSigma'),
          greaterThan(largeTitleInlineBlurThreshold),
        );
        expect(findInlineGate(tester, barTitle).needsCompositing, isTrue);

        // Detach via LayoutBuilder during flushLayout().
        setState(() => hostWidth = 300.0);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isFalse);
        expect(tester.binding.transientCallbackCount, 0);
        expect(inlineGateOpacity(tester, barTitle), 1.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveOffsetY'), 0.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveBlurSigma'), 0.0);
        expect(
          findInlineGate(tester, barTitle).needsCompositing,
          isFalse,
        );

        // Re-attach on the exact same ScrollPosition (offset still 0, no reset):
        // inline title must be cleanly hidden at rest, never frozen mid-blur.
        setState(() => hostWidth = 400.0);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isTrue);
        expect(tester.binding.transientCallbackCount, 0);
        final dismissGate = findInlineGate(tester, barTitle);
        expect(inlineGateOpacity(tester, barTitle), 0.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveOffsetY'), 0.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveBlurSigma'), 0.0);
        expect(dismissGate.needsCompositing, isFalse);
        expect(dismissGate.paintsChild(dismissGate.child!), isFalse);

        // 2) Mid-reveal-spring detach during flushLayout() + re-attach at 200.
        ctrl.scrollController.jumpTo(200);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(inlineGateOpacity(tester, barTitle), greaterThan(0.1));
        expect(inlineGateOpacity(tester, barTitle), lessThan(0.95));
        expect(
          inlineGateDouble(tester, barTitle, 'effectiveBlurSigma'),
          greaterThan(largeTitleInlineBlurThreshold),
        );
        expect(findInlineGate(tester, barTitle).needsCompositing, isTrue);

        setState(() => hostWidth = 300.0);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isFalse);
        expect(tester.binding.transientCallbackCount, 0);
        expect(inlineGateOpacity(tester, barTitle), 1.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveOffsetY'), 0.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveBlurSigma'), 0.0);

        setState(() => hostWidth = 400.0);
        await tester.pump();
        expect(hasLargeTitleAttached(ctrl), isTrue);
        expect(tester.binding.transientCallbackCount, 0);
        final revealGate = findInlineGate(tester, barTitle);
        expect(inlineGateOpacity(tester, barTitle), 1.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveOffsetY'), 0.0);
        expect(inlineGateDouble(tester, barTitle, 'effectiveBlurSigma'), 0.0);
        expect(revealGate.needsCompositing, isFalse);
        expect(revealGate.paintsChild(revealGate.child!), isTrue);
      },
      variant: apple,
    );

    testWidgets(
      '_RenderLargeTitlePaintGate excludes collapsed trailing from semantics '
      'and blocks hit-testing whenever quantized alpha is 0',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final ctrl = GlassLargeTitleController();
          addTearDown(ctrl.dispose);
          var trailingTaps = 0;

          await tester.pumpWidget(
            CupertinoApp(
              home: GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Library'),
                  largeTitleController: ctrl,
                ),
                body: CustomScrollView(
                  controller: ctrl.scrollController,
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 120)),
                    GlassLargeTitle(
                      text: 'Library',
                      controller: ctrl,
                      trailing: Semantics(
                        button: true,
                        label: 'ProfileAvatar',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => trailingTaps++,
                          child: const SizedBox(
                            key: ValueKey('profile_avatar'),
                            width: 44,
                            height: 44,
                          ),
                        ),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: 30,
                      itemBuilder: (_, i) =>
                          SizedBox(height: 60, child: Text('Item $i')),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          bool hasProfileSemantics() {
            bool found = false;
            void walk(SemanticsNode node) {
              if (node.label.contains('ProfileAvatar')) found = true;
              node.visitChildren((child) {
                walk(child);
                return true;
              });
            }

            walk(
              tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!,
            );
            return found;
          }

          // Expanded: trailing is in semantics and tappable.
          expect(hasProfileSemantics(), isTrue);
          await tester.tap(find.byKey(const ValueKey('profile_avatar')));
          expect(trailingTaps, 1);

          // Scroll past collapse (sliver stays in viewport due to spacer above):
          // alpha == 0 must exclude trailing from semantics AND block taps.
          ctrl.scrollController.jumpTo(80);
          await tester.pumpAndSettle();
          expect(ctrl.collapseProgress, 1.0);
          expect(hasProfileSemantics(), isFalse);
          await tester.tap(
            find.byKey(const ValueKey('profile_avatar')),
            warnIfMissed: false,
          );
          expect(trailingTaps, 1);
        } finally {
          semantics.dispose();
        }
      },
      variant: apple,
    );
  });

  group('GlassLargeTitle CupertinoTextThemeData typography', () {
    Future<TextStyle> pumpLargeTitle(
      WidgetTester tester, {
      required GlassLargeTitleController controller,
      required GlassLargeTitle sliver,
      Brightness brightness = Brightness.light,
      TextStyle? navLargeTitleTextStyle,
    }) async {
      await tester.pumpWidget(
        CupertinoApp(
          theme: CupertinoThemeData(
            brightness: brightness,
            textTheme: CupertinoTextThemeData(
              navLargeTitleTextStyle: navLargeTitleTextStyle,
            ),
          ),
          home: CupertinoPageScaffold(
            child: CustomScrollView(
              controller: controller.scrollController,
              slivers: [sliver],
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.widget<Text>(find.text(sliver.text)).style!;
    }

    testWidgets(
      'resolves CupertinoSystemDisplay defaults, preserves 1.x getters, and '
      'isolates from MaterialApp body font across scroll handover',
      (tester) async {
        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);

        final omitted = GlassLargeTitle(text: 'Library', controller: ctrl);
        final double defaultSize = omitted.fontSize;
        final FontWeight defaultWeight = omitted.fontWeight;
        final double defaultSpacing = omitted.letterSpacing;
        expect(defaultSize, 34.0);
        expect(defaultWeight, FontWeight.w700);
        expect(defaultSpacing, closeTo(0.38, 0.001));

        for (final b in Brightness.values) {
          final style = await pumpLargeTitle(
            tester,
            controller: ctrl,
            sliver: omitted,
            brightness: b,
          );
          expect(style.inherit, isFalse);
          expect(style.fontFamily, 'CupertinoSystemDisplay');
          expect(style.fontSize, 34.0);
          expect(style.fontWeight, FontWeight.w700);
          expect(style.letterSpacing, closeTo(0.38, 0.001));
          expect(
            style.color?.toARGB32(),
            (b == Brightness.dark
                    ? CupertinoColors.label.darkColor
                    : CupertinoColors.label.color)
                .toARGB32(),
          );
        }

        const stock = CupertinoTextThemeData();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              fontFamily: 'AppBodyFont',
              cupertinoOverrideTheme: CupertinoThemeData(
                textTheme: CupertinoTextThemeData(
                  navTitleTextStyle: stock.navTitleTextStyle.copyWith(
                    fontFamilyFallback: const ['CJKFallback'],
                  ),
                  navLargeTitleTextStyle: stock.navLargeTitleTextStyle.copyWith(
                    fontFamilyFallback: const ['CJKFallback'],
                  ),
                ),
              ),
            ),
            home: Scaffold(
              extendBodyBehindAppBar: true,
              appBar: GlassAppBar(
                title: const Text('Projects'),
                largeTitleController: ctrl,
              ),
              body: CustomScrollView(
                controller: ctrl.scrollController,
                slivers: [
                  GlassLargeTitle(text: 'Projects', controller: ctrl),
                  SliverList.builder(
                    itemCount: 30,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 60, child: Text('Item $i')),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final largeStyle = tester
            .widget<Text>(
              find.descendant(
                of: find.byType(GlassLargeTitle),
                matching: find.text('Projects'),
              ),
            )
            .style!;
        expect(largeStyle.inherit, isFalse);
        expect(largeStyle.fontFamily, 'CupertinoSystemDisplay');
        expect(largeStyle.fontFamilyFallback, ['CJKFallback']);
        expect(
          tester
              .renderObject<RenderParagraph>(find.text('Item 0'))
              .text
              .style
              ?.fontFamily,
          'AppBodyFont',
        );

        ctrl.scrollController.jumpTo(120);
        await tester.pumpAndSettle();
        final barStyle = tester
            .widget<DefaultTextStyle>(
              find
                  .ancestor(
                    of: find.descendant(
                      of: find.byType(GlassAppBar),
                      matching: find.text('Projects'),
                    ),
                    matching: find.byType(DefaultTextStyle),
                  )
                  .first,
            )
            .style;
        expect(barStyle.inherit, isFalse);
        expect(barStyle.fontFamily, 'CupertinoSystemText');
        expect(barStyle.fontFamilyFallback, ['CJKFallback']);
      },
    );

    testWidgets(
      'backfills partial inherit: false styles and honours Paint foreground '
      'and explicit widget overrides',
      (tester) async {
        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);

        final partial = await pumpLargeTitle(
          tester,
          controller: ctrl,
          sliver: GlassLargeTitle(text: 'Explore', controller: ctrl),
          brightness: Brightness.dark,
          navLargeTitleTextStyle: const TextStyle(
            inherit: false,
            fontFamily: 'BrandDisplay',
          ),
        );
        expect(partial.inherit, isFalse);
        expect(partial.fontFamily, 'BrandDisplay');
        expect(partial.fontSize, 34.0);
        expect(partial.fontWeight, FontWeight.w700);
        expect(partial.letterSpacing, closeTo(0.38, 0.001));
        expect(
          partial.color?.toARGB32(),
          CupertinoColors.label.darkColor.toARGB32(),
        );

        final themedSize = await pumpLargeTitle(
          tester,
          controller: ctrl,
          sliver: GlassLargeTitle(text: 'Compact', controller: ctrl),
          navLargeTitleTextStyle: const TextStyle(fontSize: 26.0),
        );
        expect(themedSize.inherit, isFalse);
        expect(themedSize.fontFamily, 'CupertinoSystemDisplay');
        expect(themedSize.fontSize, 26.0);
        expect(themedSize.fontWeight, FontWeight.w700);
        expect(themedSize.letterSpacing, closeTo(0.38, 0.001));

        final themePaint = Paint()..color = const Color(0xFFFF0000);
        final painted = await pumpLargeTitle(
          tester,
          controller: ctrl,
          sliver: GlassLargeTitle(text: 'Painted', controller: ctrl),
          navLargeTitleTextStyle:
              TextStyle(inherit: false, foreground: themePaint),
        );
        expect(painted.foreground, same(themePaint));
        expect(painted.color, isNull);

        final explicit = GlassLargeTitle(
          text: 'Custom',
          controller: ctrl,
          fontSize: 28.0,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: CupertinoColors.systemBlue,
        );
        expect(explicit.fontSize, 28.0);
        expect(explicit.fontWeight, FontWeight.w600);
        expect(explicit.letterSpacing, closeTo(-0.2, 0.001));
        final overridden = await pumpLargeTitle(
          tester,
          controller: ctrl,
          sliver: explicit,
          brightness: Brightness.dark,
          navLargeTitleTextStyle:
              TextStyle(inherit: false, foreground: themePaint),
        );
        expect(overridden.foreground, isNull);
        expect(overridden.fontFamily, 'CupertinoSystemDisplay');
        expect(overridden.fontSize, 28.0);
        expect(overridden.fontWeight, FontWeight.w600);
        expect(overridden.letterSpacing, closeTo(-0.2, 0.001));
        expect(
          overridden.color?.toARGB32(),
          CupertinoColors.systemBlue.darkColor.toARGB32(),
        );
      },
    );

    testWidgets(
      're-measures collapse height on textScaler, navLargeTitleTextStyle, and '
      'wrapped title changes',
      (tester) async {
        final ctrl = GlassLargeTitleController();
        addTearDown(ctrl.dispose);

        Future<double> pumpAndProgress({
          double scale = 1.0,
          double size = 34.0,
          String title = 'Notes',
          bool jump = false,
        }) async {
          await tester.pumpWidget(
            CupertinoApp(
              theme: CupertinoThemeData(
                textTheme: CupertinoTextThemeData(
                  navLargeTitleTextStyle: TextStyle(fontSize: size),
                ),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: const Size(320, 800),
                  textScaler: TextScaler.linear(scale),
                ),
                child: child!,
              ),
              home: CupertinoPageScaffold(
                child: CustomScrollView(
                  controller: ctrl.scrollController,
                  slivers: [
                    GlassLargeTitle(text: title, controller: ctrl),
                    SliverList.builder(
                      itemCount: 30,
                      itemBuilder: (_, i) =>
                          SizedBox(height: 60, child: Text('Item $i')),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (jump) {
            ctrl.scrollController.jumpTo(30);
            await tester.pumpAndSettle();
          }
          return ctrl.collapseProgress;
        }

        final at1x = await pumpAndProgress(jump: true);
        expect(at1x, inExclusiveRange(0.0, 1.0));
        final at175x = await pumpAndProgress(scale: 1.75);
        expect(at175x, lessThan(at1x));
        final at20pt = await pumpAndProgress(scale: 1.75, size: 20.0);
        expect(at20pt, greaterThan(at175x));
        expect(
          await pumpAndProgress(
            scale: 1.75,
            size: 20.0,
            title: 'Very Long Multi Line Navigation Title Header',
          ),
          lessThan(at20pt),
        );
      },
    );
  });
}

class _TitleStateProbe extends StatefulWidget {
  const _TitleStateProbe({
    super.key,
    required this.label,
    required this.onInit,
    required this.onDispose,
  });

  final String label;
  final VoidCallback onInit;
  final VoidCallback onDispose;

  @override
  State<_TitleStateProbe> createState() => _TitleStateProbeState();
}

class _TitleStateProbeState extends State<_TitleStateProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(widget.label);
}

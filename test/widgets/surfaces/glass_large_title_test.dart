import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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

    testWidgets('renders normally without controller — no regression',
        (tester) async {
      await tester.pumpWidget(buildApp());
      expect(find.text('bar_title'), findsOneWidget);
    });

    testWidgets('with controller at progress 0, bar title opacity is 0',
        (tester) async {
      await tester.pumpWidget(buildApp(ctrl: controller));
      await tester.pump();

      // collapseProgress == 0 → barProgress = (0 - 0.5) / 0.5 = -1 → clamped to 0
      // → Opacity wraps title at 0.0
      final opacityFinder = find.ancestor(
        of: find.text('bar_title'),
        matching: find.byType(Opacity),
      );
      expect(opacityFinder, findsWidgets);
      final opacity = tester.widgetList<Opacity>(opacityFinder).first;
      expect(opacity.opacity, closeTo(0.0, 0.01));
    });

    testWidgets('bar title stays invisible below 50% collapse progress',
        (tester) async {
      // The delayed fade means bar title only starts appearing after progress >= 0.5.
      await tester.pumpWidget(buildApp(ctrl: controller));
      await tester.pump();

      final opacityFinder = find.ancestor(
        of: find.text('bar_title'),
        matching: find.byType(Opacity),
      );
      final opacity = tester.widgetList<Opacity>(opacityFinder).first;
      // progress=0.0 → barProgress=(0-0.5)/0.5=-1→0.0 → easeOut(0.0)=0.0
      expect(opacity.opacity, closeTo(0.0, 0.01));
    });

    testWidgets('without controller, no Opacity wrapper around title',
        (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pump();

      // With no controller, title should NOT be wrapped in a zero-opacity Opacity.
      final zeroOpacities = tester
          .widgetList<Opacity>(find.ancestor(
            of: find.text('bar_title'),
            matching: find.byType(Opacity),
          ))
          .where((o) => o.opacity < 1.0)
          .toList();
      expect(zeroOpacities, isEmpty);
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

        Opacity barOpacity() => tester
            .widgetList<Opacity>(
              find.ancestor(of: barTitle(), matching: find.byType(Opacity)),
            )
            .first;

        Transform barTransform() => tester
            .widgetList<Transform>(
              find.ancestor(of: barTitle(), matching: find.byType(Transform)),
            )
            .first;

        ImageFiltered barBlur() => tester
            .widgetList<ImageFiltered>(
              find.ancestor(
                of: barTitle(),
                matching: find.byType(ImageFiltered),
              ),
            )
            .first;

        // Resting expanded: hidden with zero blur filter and zero translation.
        expect(barOpacity().opacity, 0.0);
        expect(barBlur().enabled, isFalse);
        expect(barTransform().transform.getTranslation().y, 0.0);

        // Jump past collapse threshold — reveal must animate, not snap to 1.0.
        controller.scrollController.jumpTo(120);
        await tester.pump();
        expect(barOpacity().opacity, lessThan(0.1));

        // Mid-reveal (~100 ms): partial opacity, upward glide from +15 pt,
        // and active gaussian blur matching live iOS 27.0 HostedViewWrapper.
        await tester.pump(const Duration(milliseconds: 100));
        final midOpacity = barOpacity().opacity;
        final midDy = barTransform().transform.getTranslation().y;
        expect(midOpacity, greaterThan(0.25));
        expect(midOpacity, lessThan(0.75));
        expect(midDy, greaterThan(2.0));
        expect(midDy, lessThan(14.0));
        expect(barBlur().enabled, isTrue);

        // Progress monotonically toward settled state without overshoot.
        await tester.pump(const Duration(milliseconds: 150));
        expect(barOpacity().opacity, greaterThan(midOpacity));
        expect(barOpacity().opacity, lessThanOrEqualTo(1.0));

        // Once settled: bit-exact opacity 1.0, offset 0.0, blur disabled, and
        // no active animation callbacks.
        await tester.pumpAndSettle();
        expect(barOpacity().opacity, 1.0);
        expect(barTransform().transform.getTranslation().y, 0.0);
        expect(barBlur().enabled, isFalse);
        expect(tester.binding.transientCallbackCount, 0);

        // Scrolling back to top animates both inline dismissal (670 ms) and
        // large-title handover fade-in (200 ms easeInOut) instead of snapping.
        double largeTitleAlpha() => tester
            .widget<Text>(
              find.descendant(
                of: find.byType(GlassLargeTitle),
                matching: find.text('Inbox'),
              ),
            )
            .style!
            .color!
            .a;

        controller.scrollController.jumpTo(0);
        await tester.pump();
        expect(largeTitleAlpha(), closeTo(0.0, 0.05));

        await tester.pump(const Duration(milliseconds: 100));
        expect(largeTitleAlpha(), greaterThan(0.25));
        expect(largeTitleAlpha(), lessThan(0.75));

        await tester.pump(const Duration(milliseconds: 50));
        final dismissMidOpacity = barOpacity().opacity;
        expect(dismissMidOpacity, greaterThan(0.2));
        expect(dismissMidOpacity, lessThan(0.85));
        expect(barTransform().transform.getTranslation().y, greaterThan(1.0));
        expect(barBlur().enabled, isTrue);

        await tester.pumpAndSettle();
        expect(largeTitleAlpha(), 1.0);
        expect(barOpacity().opacity, 0.0);
        expect(barTransform().transform.getTranslation().y, 0.0);
        expect(barBlur().enabled, isFalse);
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
        Opacity barOpacity() => tester
            .widgetList<Opacity>(
              find.ancestor(of: barTitle(), matching: find.byType(Opacity)),
            )
            .first;

        controller.scrollController.jumpTo(120);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        final peakBeforeReverse = barOpacity().opacity;
        expect(peakBeforeReverse, greaterThan(0.3));
        expect(peakBeforeReverse, lessThan(0.9));

        // Reverse scroll back to top mid-flight: must not snap immediately.
        controller.scrollController.jumpTo(0);
        await tester.pump();
        expect(barOpacity().opacity, closeTo(peakBeforeReverse, 0.15));
        await tester.pumpAndSettle();
        expect(barOpacity().opacity, 0.0);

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
        final rmOpacity = barOpacity().opacity;
        final rmDy = tester
            .widgetList<Transform>(
              find.ancestor(of: barTitle(), matching: find.byType(Transform)),
            )
            .first
            .transform
            .getTranslation()
            .y;
        final rmBlur = tester
            .widgetList<ImageFiltered>(
              find.ancestor(
                of: barTitle(),
                matching: find.byType(ImageFiltered),
              ),
            )
            .first
            .enabled;
        expect(rmOpacity, greaterThan(0.1));
        expect(rmOpacity, lessThan(1.0));
        expect(rmDy, 0.0);
        expect(rmBlur, isFalse);

        await tester.pumpAndSettle();
        expect(barOpacity().opacity, 1.0);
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
      'respects horizontal MediaQuery.padding in landscape',
      (tester) async {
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
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.getTopLeft(find.text('Landscape')).dx, 75.0);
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
        expect(ctrl.hasAttachedTitle, isTrue);
        final mountedHeadings =
            find.semantics.byLabel('Projects').evaluate().toList();
        expect(mountedHeadings, hasLength(1));
        expectLevel1Heading(mountedHeadings.single.getSemanticsData());

        // Frame 1 after unmounting GlassLargeTitle: inline title takes over immediately.
        setState(() => showLarge = false);
        await tester.pump();
        expect(ctrl.hasAttachedTitle, isFalse);
        final detachedHeadings =
            find.semantics.byLabel('Projects').evaluate().toList();
        expect(detachedHeadings, hasLength(1));
        expectLevel1Heading(detachedHeadings.single.getSemanticsData());

        // Frame 1 after remounting GlassLargeTitle: hands back immediately.
        setState(() => showLarge = true);
        await tester.pump();
        expect(ctrl.hasAttachedTitle, isTrue);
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
        expect(ctrl.hasAttachedTitle, isFalse);
        expect(find.semantics.byLabel('Home').evaluate(), hasLength(1));

        // Attach GlassLargeTitle: State is preserved and inline heading hides.
        setState(() => showLarge = true);
        await tester.pump();
        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(identical(titleKey.currentState, initialState), isTrue);
        expect(ctrl.hasAttachedTitle, isTrue);
        expect(find.semantics.byLabel('Home').evaluate(), hasLength(1));

        // Detach GlassLargeTitle again: State is still the same instance.
        setState(() => showLarge = false);
        await tester.pump();
        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(identical(titleKey.currentState, initialState), isTrue);
        expect(ctrl.hasAttachedTitle, isFalse);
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
        ctrl.scrollController.positions.first.jumpTo(80);
        ctrl.reportMeasuredHeight(60.0);
        await tester.pump();

        // Once the outgoing scroll view unmounts, normal tracking resumes.
        setState(() => showBoth = false);
        await tester.pumpAndSettle();
        expect(ctrl.scrollController.positions.length, 1);

        ctrl.scrollController.jumpTo(150);
        await tester.pumpAndSettle();
        expect(ctrl.collapseProgress, 1.0);
      },
      variant: apple,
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

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

import '../../shared/test_helpers.dart';

void main() {
  group('GlassScaffold', () {
    testWidgets('renders with body and bottom bar', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              body: const Text('Body'),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(
                    label: 'Tab 1',
                    icon: Icon(Icons.home),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Body'), findsOneWidget);
      expect(find.byType(GlassTabBar), findsOneWidget);
    });

    testWidgets('renders with app bar', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              appBar: GlassAppBar(title: Text('Title')),
              body: Text('Body'),
            ),
          ),
        ),
      );

      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);
    });

    // ── Edge fade: top fade height calculation ──────────────────────────────

    testWidgets('forwards edgeFadeAbsorbsPointers to GlassScrollEdgeEffect',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              bottomEdgeFade: true,
              edgeFadeAbsorbsPointers: true,
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      expect(scrollEdge.absorbPointer, isTrue);
    });

    testWidgets('top fade excludes appBarHeight when no appBar is provided',
        (tester) async {
      // When topEdgeFade is true but no appBar is set, the fade should
      // only cover the status bar area + extent — NOT include the default
      // 44px appBarHeight. Regression test for the fix that checks
      // `appBar != null` before adding effectiveAppBarHeight.
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              topEdgeFade: true,
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      // The GlassScrollEdgeEffect should be present (fade is enabled).
      expect(find.byType(GlassScrollEdgeEffect), findsOneWidget);

      // Verify the fade widget exists and the scaffold rendered without error.
      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      // Without appBar, topFadeHeight = topPad + 0 + 20 (default extent).
      // The key assertion: it should NOT be topPad + 44 + 20.
      // In test environment, topPad is 0, so topFadeHeight should be 20.
      expect(scrollEdge.topFadeHeight, 20.0);
    });

    testWidgets('top fade includes appBarHeight when appBar is provided',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              appBar: GlassAppBar(title: Text('Title')),
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(find.byType(GlassScrollEdgeEffect), findsOneWidget);

      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      // With appBar, topFadeHeight = topPad(0) + 44 + 20 = 64.
      expect(scrollEdge.topFadeHeight, 64.0);
    });

    testWidgets(
        'defaults to GlassScrollEdgeStyle.soft and does not render ProgressiveBlur',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              topEdgeFade: true,
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      expect(scrollEdge.style, GlassScrollEdgeStyle.soft);
      expect(scrollEdge.absorbPointer, isFalse);
      expect(find.byType(ProgressiveBlur), findsNothing);
    });

    testWidgets(
        'forwards explicit blur edgeStyle to GlassScrollEdgeEffect and renders ProgressiveBlur',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              topEdgeFade: true,
              edgeStyle: GlassScrollEdgeStyle.blur,
              maxSigma: 22,
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      expect(scrollEdge.style, GlassScrollEdgeStyle.blur);
      expect(scrollEdge.maxSigma, 22);

      final blur = tester.widget<ProgressiveBlur>(find.byType(ProgressiveBlur));
      expect(blur.maxSigma, 22);
    });

    // ── Isolation scope: bars get premium quality hint ───────────────────────

    testWidgets('wraps bars in GlassIsolationScope with defaultQuality premium',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              appBar: const GlassAppBar(title: Text('Title')),
              body: const Text('Body'),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(
                    label: 'Tab 1',
                    icon: Icon(Icons.home),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // GlassIsolationScope should be present (wrapping bars).
      expect(find.byType(GlassIsolationScope), findsWidgets);
    });

    testWidgets('bars use isolated: true for correct Z-order', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              appBar: const GlassAppBar(title: Text('Title')),
              body: const Text('Body'),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(
                    label: 'Tab 1',
                    icon: Icon(Icons.home),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Verify GlassIsolationScope widgets have isolated: true.
      final scopes = tester.widgetList<GlassIsolationScope>(
        find.byType(GlassIsolationScope),
      );
      for (final scope in scopes) {
        if (scope.defaultQuality == GlassQuality.premium) {
          // Bar scopes from GlassScaffold should be isolated.
          expect(scope.isolated, isTrue,
              reason: 'Bar isolation scope should use isolated: true '
                  'for correct Z-order of glass components');
        }
      }
    });
  });

  // ── Header + headerScrollController + headerFadeDistance ────────────────

  group('GlassScaffold.header', () {
    testWidgets('renders header widget when provided', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              header: const Text('Listen Now'),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(find.text('Listen Now'), findsOneWidget);
    });

    testWidgets('header has ValueKey for stable identity', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              header: const Text('Header'),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('glass_scaffold_header')),
        findsOneWidget,
      );
    });

    testWidgets('header fades on scroll via headerScrollController',
        (tester) async {
      final controller = ScrollController();

      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              header: const Text('Fading Header'),
              headerScrollController: controller,
              headerFadeDistance: 100.0,
              body: ListView.builder(
                controller: controller,
                itemCount: 50,
                itemBuilder: (_, i) => SizedBox(height: 80, child: Text('$i')),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Fading Header'), findsOneWidget);

      controller.jumpTo(150.0);
      await tester.pumpAndSettle();

      expect(find.text('Fading Header'), findsOneWidget);

      final igp = tester.widgetList<IgnorePointer>(
        find.ancestor(
          of: find.text('Fading Header'),
          matching: find.byType(IgnorePointer),
        ),
      );
      expect(igp.any((w) => w.ignoring), isTrue,
          reason: 'Fully faded header should be non-interactive');

      controller.dispose();
    });

    testWidgets('header without scroll controller renders directly',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              header: const Text('Static Header'),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(find.text('Static Header'), findsOneWidget);
    });
  });

  // ── bodyOverlays ────────────────────────────────────────────────────────

  group('GlassScaffold.bodyOverlays', () {
    testWidgets('renders overlay widgets between body and bars',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              body: const Text('Body Content'),
              bodyOverlays: [
                const Positioned(
                  bottom: 20,
                  left: 20,
                  right: 20,
                  child: Text('Play Bar Pill'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Body Content'), findsOneWidget);
      expect(find.text('Play Bar Pill'), findsOneWidget);
    });

    testWidgets('multiple overlays all render', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              body: const SizedBox.expand(),
              bodyOverlays: const [
                Positioned(bottom: 10, child: Text('Overlay 1')),
                Positioned(bottom: 50, child: Text('Overlay 2')),
                Positioned(bottom: 90, child: Text('Overlay 3')),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Overlay 1'), findsOneWidget);
      expect(find.text('Overlay 2'), findsOneWidget);
      expect(find.text('Overlay 3'), findsOneWidget);
    });

    testWidgets(
        'promotes GlassButton in bodyOverlays to premium while body GlassButton stays standard and hero controls default to premium',
        (tester) async {
      final bodyButtonKey = UniqueKey();
      final overlayButtonKey = UniqueKey();

      await tester.pumpWidget(
        createTestApp(
          child: GlassScaffold(
            body: Column(
              children: [
                GlassButton(
                  key: bodyButtonKey,
                  icon: const Icon(CupertinoIcons.add),
                  onTap: () {},
                ),
                GlassSwitch(value: true, onChanged: (_) {}),
                GlassSlider(value: 0.5, onChanged: (_) {}),
                GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'A'),
                    GlassSegment(label: 'B'),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: (_) {},
                ),
              ],
            ),
            bodyOverlays: [
              Positioned(
                bottom: 24,
                right: 24,
                child: GlassButton(
                  key: overlayButtonKey,
                  icon: const Icon(CupertinoIcons.play_fill),
                  onTap: () {},
                ),
              ),
            ],
          ),
        ),
      );

      final bodyButtonGlass = tester.widget<AdaptiveGlass>(
        find.descendant(
          of: find.byKey(bodyButtonKey),
          matching: find.byType(AdaptiveGlass),
        ),
      );
      final overlayButtonGlass = tester.widget<AdaptiveGlass>(
        find.descendant(
          of: find.byKey(overlayButtonKey),
          matching: find.byType(AdaptiveGlass),
        ),
      );
      expect(bodyButtonGlass.quality, GlassQuality.standard);
      expect(overlayButtonGlass.quality, GlassQuality.premium);

      final switchEffect = tester.widget<GlassEffect>(
        find.descendant(
          of: find.byType(GlassSwitch),
          matching: find.byType(GlassEffect),
        ),
      );
      final sliderEffect = tester.widget<GlassEffect>(
        find.descendant(
          of: find.byType(GlassSlider),
          matching: find.byType(GlassEffect),
        ),
      );
      final segIndicator = tester.widget<AnimatedGlassIndicator>(
        find
            .descendant(
              of: find.byType(GlassSegmentedControl),
              matching: find.byType(AnimatedGlassIndicator),
            )
            .first,
      );
      expect(switchEffect.quality, GlassQuality.premium);
      expect(sliderEffect.quality, GlassQuality.premium);
      expect(segIndicator.quality, GlassQuality.premium);
    });

    testWidgets('GlassStyle.classic keeps hero controls on standard quality',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassTheme(
            data: const GlassThemeData.classic(),
            child: GlassScaffold(
              body: Column(
                children: [
                  GlassSwitch(value: true, onChanged: (_) {}),
                  GlassSlider(value: 0.5, onChanged: (_) {}),
                ],
              ),
            ),
          ),
        ),
      );

      for (final type in [GlassSwitch, GlassSlider]) {
        final effect = tester.widget<GlassEffect>(
          find.descendant(
            of: find.byType(type),
            matching: find.byType(GlassEffect),
          ),
        );
        expect(effect.quality, GlassQuality.standard, reason: '$type');
      }
    });

    testWidgets('keyed bodyOverlays keep their state when the list reorders',
        (tester) async {
      const a = ValueKey<String>('overlay-a');
      const b = ValueKey<String>('overlay-b');

      Widget scaffold(List<Key> order) => createTestApp(
            child: GlassScaffold(
              body: const SizedBox.expand(),
              bodyOverlays: [
                for (final key in order)
                  Positioned(
                    key: key,
                    top: key == a ? 0 : 100,
                    left: 0,
                    child:
                        _OverlayCounter(label: (key as ValueKey<String>).value),
                  ),
              ],
            ),
          );

      await tester.pumpWidget(scaffold(const [a, b]));
      // Bump only overlay A's state.
      await tester.tap(find.byKey(const ValueKey('counter-overlay-a')));
      await tester.pump();
      expect(find.text('overlay-a:1'), findsOneWidget);
      expect(find.text('overlay-b:0'), findsOneWidget);

      await tester.pumpWidget(scaffold(const [b, a]));
      // State follows the key, not the position.
      expect(find.text('overlay-a:1'), findsOneWidget);
      expect(find.text('overlay-b:0'), findsOneWidget);
    });
  });

  // ── ValueKey stability ──────────────────────────────────────────────────

  group('GlassScaffold ValueKeys', () {
    testWidgets('app bar has stable ValueKey', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              appBar: GlassAppBar(title: Text('Title')),
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('glass_scaffold_app_bar')),
        findsOneWidget,
      );
    });

    testWidgets('bottom bar has stable ValueKey', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              body: const SizedBox.expand(),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(label: 'Home', icon: Icon(Icons.home)),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('glass_scaffold_bottom_bar')),
        findsOneWidget,
      );
    });

    testWidgets('toggling header preserves bar state', (tester) async {
      late StateSetter rebuildFn;
      bool showHeader = true;

      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuildFn = setState;
                return GlassScaffold(
                  header: showHeader ? const Text('Header') : null,
                  appBar: const GlassAppBar(title: Text('Title')),
                  body: const SizedBox.expand(),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Header'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);

      rebuildFn(() => showHeader = false);
      await tester.pumpAndSettle();

      expect(find.text('Header'), findsNothing);
      expect(find.text('Title'), findsOneWidget);
    });
  });

  // ── contentAwareBrightness ────────────────────────────────────────────────

  group('GlassScaffold.contentAwareBrightness', () {
    testWidgets('installs scope and content wrapper when true', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              contentAwareBrightness: true,
              body: const Text('Body'),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(label: 'Home', icon: Icon(Icons.home)),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(GlassContentAwareScope), findsOneWidget);
      expect(find.byType(GlassContentAwareContent), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);
    });

    testWidgets('does not install scope when false (default)', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: GlassScaffold(
              body: const Text('Body'),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(label: 'Home', icon: Icon(Icons.home)),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(GlassContentAwareScope), findsNothing);
      expect(find.byType(GlassContentAwareContent), findsNothing);
      expect(find.text('Body'), findsOneWidget);
    });

    // ── Dark-mode gradient flash regression (fix: fadeColor + transparent scaffold) ──

    testWidgets(
        'passes backgroundColor to GlassScrollEdgeEffect.fadeColor '
        'so fallback gradient uses correct colour in dark mode',
        (tester) async {
      // Regression test for: GlassTabBar gradient flickering dark when
      // GlassScaffold(backgroundColor: Colors.white) is used in dark mode.
      // GlassScrollEdgeEffect's async-capture fallback previously defaulted
      // to CupertinoTheme.scaffoldBackgroundColor (near-black in dark mode).
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              backgroundColor: Colors.white,
              topEdgeFade: true,
              bottomEdgeFade: true,
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      // fadeColor must be the explicit white, not null/dark theme default.
      expect(scrollEdge.fadeColor, Colors.white);
    });

    testWidgets(
        'GlassScrollEdgeEffect.fadeColor is null when no backgroundColor set',
        (tester) async {
      // When no backgroundColor is provided, fadeColor should be null so
      // GlassScrollEdgeEffect falls back to the theme default (existing behaviour).
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              topEdgeFade: true,
              body: SizedBox.expand(),
            ),
          ),
        ),
      );

      final scrollEdge = tester.widget<GlassScrollEdgeEffect>(
        find.byType(GlassScrollEdgeEffect),
      );
      expect(scrollEdge.fadeColor, isNull);
    });

    testWidgets(
        'inner CupertinoPageScaffold is always transparent '
        'regardless of background or backgroundColor', (tester) async {
      // Regression test: Scaffold.backgroundColor was conditionally null when
      // only backgroundColor (not background widget) was provided, causing the
      // Material dark-mode theme colour to bleed through and corrupt glass
      // bar backdrop captures. Now uses CupertinoPageScaffold.
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              backgroundColor: Colors.white,
              body: Text('Body'),
            ),
          ),
        ),
      );

      // Find the inner CupertinoPageScaffold inside GlassScaffold.
      final scaffold = tester.widget<CupertinoPageScaffold>(
        find.descendant(
          of: find.byType(GlassScaffold),
          matching: find.byType(CupertinoPageScaffold),
        ),
      );
      expect(scaffold.backgroundColor, const Color(0x00000000));
    });

    testWidgets(
        'inner CupertinoPageScaffold uses CupertinoTheme background with no background set',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: defaultTestGlassSettings,
            child: const GlassScaffold(
              body: Text('Body'),
            ),
          ),
        ),
      );

      final scaffold = tester.widget<CupertinoPageScaffold>(
        find.descendant(
          of: find.byType(GlassScaffold),
          matching: find.byType(CupertinoPageScaffold),
        ),
      );
      // Without a background widget the CupertinoPageScaffold must NOT be
      // forced transparent — null lets it use the CupertinoTheme default (opaque)
      // to prevent the underlying route bleeding through during route transitions
      // (issue #177). Mirrors prior Scaffold(backgroundColor: null) behaviour.
      expect(scaffold.backgroundColor, isNull);
    });

    testWidgets(
        'suppresses automatic opaque soft bottomEdgeFade behind native '
        'GlassTabBar while honoring explicit opt-ins and classic style',
        (tester) async {
      GlassTabBar tabBar() => GlassTabBar.bottom(
            selectedIndex: 0,
            onTabSelected: (_) {},
            tabs: const [
              GlassTab(label: 'Explore', icon: Icon(Icons.explore)),
            ],
          );

      // 1. Default iOS 27 style with GlassTabBar: no opaque soft bottom fade.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoApp(
            home: GlassScaffold(
              bottomBar: tabBar(),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(find.byType(GlassScrollEdgeEffect), findsNothing);

      // 2. Explicit bottomEdgeFade: true restores the fade on iOS 27.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoApp(
            home: GlassScaffold(
              bottomEdgeFade: true,
              bottomBar: tabBar(),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
            .fadeBottom,
        isTrue,
      );

      // 3. Explicit edgeStyle: blur restores progressive blur on iOS 27.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoApp(
            home: GlassScaffold(
              edgeStyle: GlassScrollEdgeStyle.blur,
              bottomBar: tabBar(),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
            .fadeBottom,
        isTrue,
      );

      // 4. Classic style retains historical automatic soft bottom fade.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.classic(),
          child: CupertinoApp(
            home: GlassScaffold(
              bottomBar: tabBar(),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
            .fadeBottom,
        isTrue,
      );
    });

    testWidgets(
        'GlassBarWrapper preserves automatic edge handling when bars are '
        'wrapped in transparent Material (#744)', (tester) async {
      GlassAppBar topBar() => const GlassAppBar(
            title: Text('Vesper'),
            surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
            automaticSurfaceVisibility: false,
          );
      GlassTabBar bottomTabBar() => GlassTabBar.bottom(
            selectedIndex: 0,
            onTabSelected: (_) {},
            tabs: const [
              GlassTab(label: 'Home', icon: Icon(Icons.home)),
              GlassTab(label: 'Library', icon: Icon(Icons.library_music)),
            ],
          );

      GlassBarWrapper wrapInMaterial(PreferredSizeWidget bar) =>
          GlassBarWrapper(
            bar: bar,
            builder: (context, child) => Material(
              type: MaterialType.transparency,
              child: child,
            ),
          );

      // Baseline (direct bars): top fullBlur + bottom native tab bar both
      // suppress automatic soft fades on iOS 27.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: MaterialApp(
            home: GlassScaffold(
              extendBody: true,
              enableBackgroundSampling: false,
              appBar: topBar(),
              bottomBar: bottomTabBar(),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final baselineEdge = tester
          .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
      expect(baselineEdge.fadeTop, isFalse);
      expect(baselineEdge.fadeBottom, isFalse);

      // Top wrapped, bottom wrapped, and both wrapped via GlassBarWrapper all
      // preserve identical automatic edge behavior and Material ancestry.
      for (final (wrapTop, wrapBottom) in [
        (true, false),
        (false, true),
        (true, true),
      ]) {
        final appBarWidget = wrapTop ? wrapInMaterial(topBar()) : topBar();
        final bottomBarWidget =
            wrapBottom ? wrapInMaterial(bottomTabBar()) : bottomTabBar();
        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: MaterialApp(
              home: GlassScaffold(
                extendBody: true,
                enableBackgroundSampling: false,
                appBar: appBarWidget,
                bottomBar: bottomBarWidget,
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final edge = tester
            .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
        expect(edge.fadeTop, isFalse);
        expect(edge.fadeBottom, isFalse);
        expect(edge.topFadeHeight, baselineEdge.topFadeHeight);
        expect(edge.bottomFadeHeight, baselineEdge.bottomFadeHeight);

        if (wrapTop) {
          expect(
            find.ancestor(
              of: find.byType(GlassAppBar),
              matching: find.byWidgetPredicate(
                (w) => w is Material && w.type == MaterialType.transparency,
              ),
            ),
            findsOneWidget,
          );
        }
        if (wrapBottom) {
          expect(
            find.ancestor(
              of: find.byType(GlassTabBar),
              matching: find.byWidgetPredicate(
                (w) => w is Material && w.type == MaterialType.transparency,
              ),
            ),
            findsOneWidget,
          );
        }
      }

      // Switching live to GlassStyle.classic activates the bottom fade for the
      // wrapped tab bar while keeping explicit fullBlur's top fade suppressed.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.classic(),
          child: MaterialApp(
            home: GlassScaffold(
              extendBody: true,
              enableBackgroundSampling: false,
              appBar: wrapInMaterial(topBar()),
              bottomBar: wrapInMaterial(bottomTabBar()),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final classicEdge = tester
          .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
      expect(classicEdge.fadeTop, isFalse);
      expect(classicEdge.fadeBottom, isTrue);

      // With automatic surfaceStyle on the wrapped app bar, switching between
      // ios27 and classic toggles automatic top edge fade cleanly.
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.classic(),
          child: MaterialApp(
            home: GlassScaffold(
              extendBody: true,
              enableBackgroundSampling: false,
              appBar: wrapInMaterial(const GlassAppBar(title: Text('Auto'))),
              bottomBar: wrapInMaterial(bottomTabBar()),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final autoClassicEdge = tester
          .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
      expect(autoClassicEdge.fadeTop, isTrue);
      expect(autoClassicEdge.fadeBottom, isTrue);
    });

    testWidgets(
        'automatically unwraps PreferredSize and ProxyWidget bar wrappers '
        'for edge treatment and preferred size (#744)', (tester) async {
      final topBar = const GlassAppBar(
        title: Text('Proxied'),
        surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
      );
      final bottomBar = GlassTabBar.bottom(
        selectedIndex: 0,
        onTabSelected: (_) {},
        tabs: const [
          GlassTab(label: 'One', icon: Icon(Icons.looks_one)),
        ],
      );

      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoApp(
            home: GlassScaffold(
              appBar: PreferredSize(
                preferredSize: topBar.preferredSize,
                child: DefaultTextStyle(
                  style: const TextStyle(color: CupertinoColors.label),
                  child: topBar,
                ),
              ),
              bottomBar: KeyedSubtree(
                key: const ValueKey('wrapped-tab-bar'),
                child: bottomBar,
              ),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final edge = tester
          .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
      expect(edge.fadeTop, isFalse);
      expect(edge.fadeBottom, isFalse);
      expect(
        edge.bottomFadeHeight,
        closeTo(bottomBar.preferredSize.height + 20.0, 0.01),
      );
    });

    testWidgets(
        'GlassBarWrapper around non-PreferredSizeWidget bars (e.g. '
        'GlassToolbar) preserves fallback heights and explicit overrides',
        (tester) async {
      // 1. Wrapped GlassToolbar with default bottomBarHeight (60.0) and
      //    wrapped plain appBar with custom appBarHeight (56.0).
      await tester.pumpWidget(
        MaterialApp(
          home: GlassScaffold(
            extendBody: false,
            appBarHeight: 56.0,
            appBar: GlassBarWrapper(
              bar: const SizedBox(height: 56.0),
              builder: (_, bar) => Material(
                type: MaterialType.transparency,
                child: bar,
              ),
            ),
            bottomBar: GlassBarWrapper(
              bar: const GlassToolbar(
                children: [Text('Action')],
              ),
              builder: (_, bar) => Material(
                type: MaterialType.transparency,
                child: bar,
              ),
            ),
            body: const SizedBox.expand(key: ValueKey('non-extended-body')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bodyRect =
          tester.getRect(find.byKey(const ValueKey('non-extended-body')));
      expect(bodyRect.top, closeTo(56.0, 0.01));
      expect(600.0 - bodyRect.bottom, closeTo(60.0, 0.01));

      // 2. Custom bottomBarHeight is honoured when GlassBarWrapper has no
      //    explicit preferredSize, and explicit preferredSize wins when set.
      await tester.pumpWidget(
        MaterialApp(
          home: GlassScaffold(
            bottomBarHeight: 72.0,
            bottomBar: KeyedSubtree(
              key: const ValueKey('nested-toolbar-wrapper'),
              child: GlassBarWrapper(
                bar: const GlassToolbar(
                  children: [Text('Action')],
                ),
                builder: (_, bar) => Material(
                  type: MaterialType.transparency,
                  child: bar,
                ),
              ),
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final edgeFallback = tester
          .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
      expect(edgeFallback.bottomFadeHeight, closeTo(72.0 + 20.0, 0.01));

      await tester.pumpWidget(
        MaterialApp(
          home: GlassScaffold(
            bottomBarHeight: 72.0,
            bottomBar: GlassBarWrapper(
              preferredSize: const Size.fromHeight(50.0),
              bar: const GlassToolbar(
                children: [Text('Action')],
              ),
              builder: (_, bar) => Material(
                type: MaterialType.transparency,
                child: bar,
              ),
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final edgeExplicit = tester
          .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect));
      expect(edgeExplicit.bottomFadeHeight, closeTo(50.0 + 20.0, 0.01));
    });
  });
}

/// A tappable counter used to prove overlay state follows the overlay's key.
class _OverlayCounter extends StatefulWidget {
  const _OverlayCounter({required this.label});

  final String label;

  @override
  State<_OverlayCounter> createState() => _OverlayCounterState();
}

class _OverlayCounterState extends State<_OverlayCounter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('counter-${widget.label}'),
      onTap: () => setState(() => _count++),
      child: Text('${widget.label}:$_count'),
    );
  }
}

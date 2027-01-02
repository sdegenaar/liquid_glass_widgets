import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/app_bar_scroll_under_surface.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/vertical_bar_regions.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';

import '../../shared/test_helpers.dart';

void main() {
  /// Finds the scroll-under surface's [BackdropFilter], if currently mounted.
  Finder findScrollUnderBackdropFilter() => find.descendant(
        of: find.byType(GlassAppBarScrollUnderSurface),
        matching: find.byType(BackdropFilter),
      );

  /// Finds the scroll-under surface's [DecoratedBox], if currently mounted.
  Finder findScrollUnderDecoratedBox() => find.descendant(
        of: find.byType(GlassAppBarScrollUnderSurface),
        matching: find.byType(DecoratedBox),
      );

  Widget buildScrollableScaffold({
    GlassAppBar appBar = const GlassAppBar(title: Text('Messages')),
    GlassThemeData theme = const GlassThemeData(),
    GlassThemeData? themeOverride,
    GlassScrollEdgeStyle edgeStyle = GlassScrollEdgeStyle.soft,
    bool? topEdgeFade,
    double topEdgeFadeExtent = 20.0,
    bool edgeFade = true,
    Widget? bottomBar,
    ScrollController? controller,
    bool reverse = false,
    Axis scrollDirection = Axis.vertical,
    int itemCount = 40,
    bool reduceTransparency = false,
    double devicePixelRatio = 3.0,
    bool useCupertinoApp = true,
    Brightness platformBrightness = Brightness.light,
  }) {
    final Widget scaffold = GlassScaffold(
      appBar: appBar,
      bottomBar: bottomBar,
      themeOverride: themeOverride,
      edgeStyle: edgeStyle,
      topEdgeFade: topEdgeFade,
      topEdgeFadeExtent: topEdgeFadeExtent,
      edgeFade: edgeFade,
      body: ListView.builder(
        controller: controller,
        reverse: reverse,
        scrollDirection: scrollDirection,
        itemCount: itemCount,
        itemExtent: 60,
        itemBuilder: (_, i) => Text('Item $i'),
      ),
    );

    final Widget themed = GlassAccessibilityScope(
      reduceTransparency: reduceTransparency,
      child: GlassTheme(
        data: theme,
        child: AdaptiveLiquidGlassLayer(
          settings: defaultTestGlassSettings,
          child: scaffold,
        ),
      ),
    );

    final Widget app = useCupertinoApp
        ? CupertinoApp(
            theme: CupertinoThemeData(brightness: platformBrightness),
            home: themed,
          )
        : MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: platformBrightness == Brightness.dark
                ? ThemeMode.dark
                : ThemeMode.light,
            home: themed,
          );

    return MediaQuery(
      data: MediaQueryData(
        size: const Size(402, 874),
        devicePixelRatio: devicePixelRatio,
        padding: const EdgeInsets.only(top: 62, bottom: 34),
        platformBrightness: platformBrightness,
      ),
      child: app,
    );
  }

  group('GlassAppBar scroll-under surface (#534)', () {
    testWidgets(
      'ios27 automatic default: transparent at offset 0, interpolates over '
      '10pt, reaches full blur + 1px hairline, and hides again at top',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
              controller: controller, devicePixelRatio: 3.0),
        );
        await tester.pump();

        // At scroll offset 0: no BackdropFilter and no DecoratedBox painted.
        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(findScrollUnderDecoratedBox(), findsNothing);

        // Mid-transition (5 logical px / 10 extent => visibility = 0.5).
        controller.jumpTo(5.0);
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        final midFilter =
            tester.widget<BackdropFilter>(findScrollUnderBackdropFilter());
        expect(
          midFilter.filter,
          equals(
            ui.ImageFilter.blur(
              sigmaX: 10.0,
              sigmaY: 10.0,
              tileMode: ui.TileMode.clamp,
            ),
          ),
        );
        final midDec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(
          midDec.color!.a,
          closeTo(kGlassAppBarBlurTintLight.a * 0.5, 1e-2),
        );
        final midBorder = (midDec.border! as Border).bottom;
        expect(midBorder.width, closeTo(1.0 / 3.0, 1e-6));
        expect(
          midBorder.color.a,
          closeTo(kGlassAppBarHairlineLight.a * 0.5, 1e-2),
        );

        // Fully scrolled under (50 logical px >= 10 => visibility = 1.0).
        controller.jumpTo(50.0);
        await tester.pump();

        final fullFilter =
            tester.widget<BackdropFilter>(findScrollUnderBackdropFilter());
        expect(
          fullFilter.filter,
          equals(
            ui.ImageFilter.blur(
              sigmaX: 20.0,
              sigmaY: 20.0,
              tileMode: ui.TileMode.clamp,
            ),
          ),
        );
        final fullDec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(fullDec.color!.toARGB32(), kGlassAppBarBlurTintLight.toARGB32());
        final fullBorder = (fullDec.border! as Border).bottom;
        expect(
            fullBorder.color.toARGB32(), kGlassAppBarHairlineLight.toARGB32());
        expect(fullBorder.width, closeTo(1.0 / 3.0, 1e-6));

        // Scroll back to 0 => surface disappears completely (zero BackdropFilter).
        controller.jumpTo(0.0);
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(findScrollUnderDecoratedBox(), findsNothing);
      },
    );

    testWidgets(
        'dark mode uses calibrated dark frost tint and white 0.10 hairline',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildScrollableScaffold(
          controller: controller,
          theme: const GlassThemeData(brightness: Brightness.dark),
          platformBrightness: Brightness.dark,
        ),
      );
      controller.jumpTo(40.0);
      await tester.pump();

      final dec = tester
          .widget<DecoratedBox>(findScrollUnderDecoratedBox())
          .decoration as BoxDecoration;
      expect(dec.color!.toARGB32(), kGlassAppBarBlurTintDark.toARGB32());
      final border = (dec.border! as Border).bottom;
      expect(border.color.toARGB32(), kGlassAppBarHairlineDark.toARGB32());
    });

    testWidgets(
      'GlassStyle.ios26 and GlassStyle.classic keep automatic transparent and '
      'preserve GlassScaffold top edge fade',
      (tester) async {
        for (final theme in [
          const GlassThemeData.ios26(),
          const GlassThemeData.classic(),
        ]) {
          final controller = ScrollController();
          await tester.pumpWidget(
            buildScrollableScaffold(controller: controller, theme: theme),
          );
          controller.jumpTo(80.0);
          await tester.pump();

          expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
          final edge = tester.widget<GlassScrollEdgeEffect>(
            find.byType(GlassScrollEdgeEffect),
          );
          expect(edge.fadeTop, isTrue);
          controller.dispose();
        }
      },
    );

    testWidgets(
      'explicit surfaceStyle overrides GlassStyle in both directions',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        // Explicit fullBlur on ios26 enables scroll-under blur.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            theme: const GlassThemeData.ios26(),
            appBar: const GlassAppBar(
              title: Text('iOS 26 Full Blur'),
              surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
            ),
          ),
        );
        controller.jumpTo(40.0);
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isFalse,
        );

        // Explicit transparent on ios27 restores GlassScaffold top edge fade.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            theme: const GlassThemeData.ios27(),
            appBar: const GlassAppBar(
              title: Text('iOS 27 Transparent'),
              surfaceStyle: GlassAppBarSurfaceStyle.transparent,
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isTrue,
        );
      },
    );

    testWidgets(
      'GlassScaffold coordination suppresses default soft top fade without '
      'affecting bottom fade, and yields automatic to explicit scaffold edge',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        // 1. Default ios27 scaffold + appBar + bottomBar: top suppressed by
        //    scroll-under fullBlur and automatic soft bottom fade suppressed
        //    behind native GlassTabBar (matching native iOS 27 UITabBar).
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            bottomBar: GlassTabBar.bottom(
              selectedIndex: 0,
              onTabSelected: (_) {},
              tabs: const [
                GlassTab(icon: Icon(CupertinoIcons.house), label: 'Home'),
              ],
            ),
          ),
        );
        await tester.pump();

        var edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isFalse);
        expect(edge.fadeBottom, isFalse);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);

        // 1b. Non-tab bottom bar (GlassToolbar) keeps default bottom fade while
        //     top fade remains suppressed by GlassAppBar scroll-under surface.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            bottomBar: GlassToolbar(
              children: [
                GlassIconButton(
                  icon: const Icon(CupertinoIcons.share),
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isFalse);
        expect(edge.fadeBottom, isTrue);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);

        // 2. Explicit edgeStyle: blur on GlassScaffold => automatic yields to scaffold.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            edgeStyle: GlassScrollEdgeStyle.blur,
          ),
        );
        controller.jumpTo(50.0);
        await tester.pump();

        edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isTrue);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);

        // 3. Explicit topEdgeFade: true => automatic yields to scaffold.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            topEdgeFade: true,
          ),
        );
        await tester.pump();

        edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isTrue);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);

        // 4. Explicit custom topEdgeFadeExtent => automatic yields to scaffold.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            topEdgeFadeExtent: 40.0,
          ),
        );
        await tester.pump();

        edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isTrue);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);

        // 5. Explicit GlassAppBar(surfaceStyle: fullBlur) wins over scaffold edgeStyle: blur.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            edgeStyle: GlassScrollEdgeStyle.blur,
            appBar: const GlassAppBar(
              title: Text('Explicit Blur'),
              surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
            ),
          ),
        );
        controller.jumpTo(60.0);
        await tester.pump();

        edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isFalse);
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // 6. GlassScaffold themeOverride: ios26 keeps top fade and suppresses fullBlur.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            themeOverride: const GlassThemeData.ios26(),
          ),
        );
        await tester.pump();

        edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isTrue);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
      },
    );

    testWidgets(
      'non-transparent backgroundColor disables automatic fullBlur',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            appBar: const GlassAppBar(
              title: Text('Solid'),
              backgroundColor: Color(0xFF2C2C2E),
            ),
          ),
        );
        controller.jumpTo(80.0);
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
      },
    );

    testWidgets(
      'works with GlassAppBar.pinned and GlassNavigationShell without wrapping '
      'buttons in BackdropFilter',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: GlassTheme(
              data: const GlassThemeData.ios27(),
              child: CupertinoApp(
                builder: (context, child) =>
                    GlassNavigationShell(child: child!),
                home: GlassScaffold(
                  appBar: GlassAppBar.pinned(
                    title: const Text('Pinned'),
                    actions: [
                      GlassBarItem.icon(
                        icon: const Icon(CupertinoIcons.add),
                        onTap: () {},
                      ),
                    ],
                  ),
                  body: ListView.builder(
                    controller: controller,
                    itemCount: 30,
                    itemExtent: 60,
                    itemBuilder: (_, i) => Text('Row $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(findScrollUnderBackdropFilter(), findsNothing);

        controller.jumpTo(30.0);
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        // The scroll-under BackdropFilter must be a sibling behind bar chrome,
        // never an ancestor of the title or action buttons.
        expect(
          find.ancestor(
            of: find.text('Pinned'),
            matching: find.byType(GlassAppBarScrollUnderSurface),
          ),
          findsNothing,
        );
        expect(
          find.ancestor(
            of: find.byIcon(CupertinoIcons.add),
            matching: find.byType(GlassAppBarScrollUnderSurface),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'works inside CupertinoPageScaffold and Material Scaffold',
      (tester) async {
        final cupertinoCtrl = ScrollController();
        addTearDown(cupertinoCtrl.dispose);

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              home: CupertinoPageScaffold(
                navigationBar: const GlassAppBar(title: Text('Cupertino')),
                child: ListView.builder(
                  controller: cupertinoCtrl,
                  itemCount: 30,
                  itemExtent: 60,
                  itemBuilder: (_, i) => Text('C $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);
        cupertinoCtrl.jumpTo(25.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        final materialCtrl = ScrollController();
        addTearDown(materialCtrl.dispose);

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: MaterialApp(
              home: Scaffold(
                extendBodyBehindAppBar: true,
                appBar: const GlassAppBar(title: Text('Material')),
                body: ListView.builder(
                  controller: materialCtrl,
                  itemCount: 30,
                  itemExtent: 60,
                  itemBuilder: (_, i) => Text('M $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);
        materialCtrl.jumpTo(25.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
      },
    );

    testWidgets(
      'automaticSurfaceVisibility: false stays visible without any scroll '
      'observer, and live toggles update visibility immediately',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        // Standalone without ScrollNotificationObserver.
        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: const MediaQueryData(size: Size(402, 874)),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: const GlassAppBar(
                    title: Text('Always Blurred'),
                    automaticSurfaceVisibility: false,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Live toggle automaticSurfaceVisibility & surfaceAppearanceExtent.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            appBar: const GlassAppBar(
              title: Text('Dynamic'),
              surfaceAppearanceExtent: 10.0,
            ),
          ),
        );
        controller.jumpTo(10.0);
        await tester.pump();
        var dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.a, closeTo(kGlassAppBarBlurTintLight.a, 1e-2));

        // Expand appearanceExtent to 40 -> at offset 10 visibility drops to 0.25.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            appBar: const GlassAppBar(
              title: Text('Dynamic'),
              surfaceAppearanceExtent: 40.0,
            ),
          ),
        );
        await tester.pump();
        dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.a, closeTo(kGlassAppBarBlurTintLight.a * 0.25, 1e-2));

        // Flip automaticSurfaceVisibility to false -> immediately snaps to 1.0.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            appBar: const GlassAppBar(
              title: Text('Dynamic'),
              automaticSurfaceVisibility: false,
              surfaceAppearanceExtent: 40.0,
            ),
          ),
        );
        await tester.pump();
        dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.a, closeTo(kGlassAppBarBlurTintLight.a, 1e-2));
      },
    );

    testWidgets(
      'surfaceAppearanceExtent: 0 snaps immediately once offset > 0',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            appBar: const GlassAppBar(
              title: Text('Snap'),
              surfaceAppearanceExtent: 0.0,
            ),
          ),
        );
        expect(findScrollUnderBackdropFilter(), findsNothing);

        controller.jumpTo(0.5);
        await tester.pump();

        final dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.toARGB32(), kGlassAppBarBlurTintLight.toARGB32());

        controller.jumpTo(0.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);
      },
    );

    testWidgets(
      'ignores horizontal scroll notifications and respects notificationPredicate '
      'for nested vertical scroll views',
      (tester) async {
        final hController = ScrollController();
        addTearDown(hController.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: hController,
            scrollDirection: Axis.horizontal,
          ),
        );
        hController.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // Nested vertical ListView (depth 1 inside PageView depth 0).
        final nestedCtrl = ScrollController();
        addTearDown(nestedCtrl.dispose);

        Widget buildNested(ScrollNotificationPredicate predicate) => MediaQuery(
              data: const MediaQueryData(size: Size(402, 874)),
              child: CupertinoApp(
                home: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    appBar: GlassAppBar(
                      title: const Text('Nested'),
                      notificationPredicate: predicate,
                    ),
                    body: PageView(
                      children: [
                        ListView.builder(
                          controller: nestedCtrl,
                          itemCount: 30,
                          itemExtent: 60,
                          itemBuilder: (_, i) => Text('Nested $i'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );

        // Default predicate (depth == 0) ignores depth-1 inner vertical list.
        await tester
            .pumpWidget(buildNested(defaultScrollNotificationPredicate));
        nestedCtrl.jumpTo(40.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // Custom predicate accepting depth == 1 activates on the inner list.
        await tester.pumpWidget(buildNested((n) => n.depth == 1));
        nestedCtrl.jumpTo(50.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
      },
    );

    testWidgets(
      'handles reversed vertical scroll views (AxisDirection.up) and '
      'ScrollMetricsNotification when content shrinks',
      (tester) async {
        final revCtrl = ScrollController();
        addTearDown(revCtrl.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: revCtrl,
            reverse: true,
            itemCount: 40,
          ),
        );
        await tester.pump();

        // At bottom of a long reversed list, content extends above viewport
        // (behind the top bar), so ScrollMetricsNotification activates blur.
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Scroll to the very top of the reversed list (extentAfter == 0).
        revCtrl.jumpTo(revCtrl.position.maxScrollExtent);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // Normal list: scroll down, then shrink itemCount so list resets via
        // ScrollMetricsNotification without a drag event.
        final shrinkCtrl = ScrollController();
        addTearDown(shrinkCtrl.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(controller: shrinkCtrl, itemCount: 40),
        );
        shrinkCtrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        await tester.pumpWidget(
          buildScrollableScaffold(controller: shrinkCtrl, itemCount: 1),
        );
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsNothing);
      },
    );

    testWidgets(
      'custom backdropTint, backdropBlurSigma, bottomBorder, and '
      'CupertinoDynamicColor in dark MaterialApp',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        const dynamicTint = CupertinoDynamicColor.withBrightness(
          color: Color(0x66FF0000),
          darkColor: Color(0x8800FF00),
        );
        const dynamicBorderColor = CupertinoDynamicColor.withBrightness(
          color: Color(0x440000FF),
          darkColor: Color(0x66FFFF00),
        );

        // MaterialApp in dark mode with GlassTheme dark brightness + dynamic colours.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            useCupertinoApp: false,
            theme: const GlassThemeData(brightness: Brightness.dark),
            platformBrightness: Brightness.dark,
            devicePixelRatio: 2.0,
            appBar: const GlassAppBar(
              title: Text('Custom'),
              backdropBlurSigma: 12.0,
              backdropTint: dynamicTint,
              bottomBorder: BorderSide(color: dynamicBorderColor, width: 0.0),
            ),
          ),
        );
        controller.jumpTo(30.0);
        await tester.pump();

        final filter =
            tester.widget<BackdropFilter>(findScrollUnderBackdropFilter());
        expect(
          filter.filter,
          equals(
            ui.ImageFilter.blur(
              sigmaX: 12.0,
              sigmaY: 12.0,
              tileMode: ui.TileMode.clamp,
            ),
          ),
        );
        final dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.toARGB32(), const Color(0x8800FF00).toARGB32());
        final border = (dec.border! as Border).bottom;
        expect(border.color.toARGB32(), const Color(0x66FFFF00).toARGB32());
        expect(border.width, closeTo(0.5, 1e-6)); // 0.0 width -> 1 / dpr

        // BorderSide.none hides border; backdropBlurSigma: 0 skips BackdropFilter.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            useCupertinoApp: false,
            appBar: const GlassAppBar(
              title: Text('No Blur No Border'),
              backdropBlurSigma: 0.0,
              bottomBorder: BorderSide.none,
            ),
          ),
        );
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(findScrollUnderDecoratedBox(), findsOneWidget);
        final noBorderDec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(noBorderDec.border, isNull);

        // BorderSide(style: BorderStyle.none) with non-default color also hides border.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            useCupertinoApp: false,
            appBar: const GlassAppBar(
              title: Text('Custom Style None'),
              backdropBlurSigma: 0.0,
              bottomBorder: BorderSide(
                color: Color(0xFFFF0000),
                style: BorderStyle.none,
              ),
            ),
          ),
        );
        await tester.pump();
        final styleNoneDec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(styleNoneDec.border, isNull);
      },
    );

    testWidgets(
      'reduceTransparency skips BackdropFilter and renders high-opacity fill '
      'and higher-contrast hairline',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            reduceTransparency: true,
          ),
        );
        controller.jumpTo(40.0);
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(findScrollUnderDecoratedBox(), findsOneWidget);
        final dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(
          dec.color!.toARGB32(),
          kGlassAppBarReduceTransparencyTintLight.toARGB32(),
        );
        expect(
          (dec.border! as Border).bottom.color.toARGB32(),
          kGlassAppBarHairlineHighContrastLight.toARGB32(),
        );

        // Custom translucent tint is boosted to >= 0.96 under reduceTransparency.
        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            reduceTransparency: true,
            appBar: const GlassAppBar(
              title: Text('Custom RT'),
              backdropTint: Color(0x40336699),
            ),
          ),
        );
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsNothing);
        final customDec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(customDec.color!.a, greaterThanOrEqualTo(0.96));
      },
    );

    testWidgets(
      'scrolling does not rebuild GlassAppBar title/chrome and preserves '
      'shouldFullyObstruct == false for translucent fullBlur',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        int titleBuilds = 0;

        const bar = GlassAppBar(
          surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
          automaticSurfaceVisibility: false,
        );

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            appBar: GlassAppBar(
              title: Builder(
                builder: (_) {
                  titleBuilds++;
                  return const Text('Counting');
                },
              ),
            ),
          ),
        );
        await tester.pump();

        final ctx = tester.element(find.byType(GlassAppBar));
        expect(bar.shouldFullyObstruct(ctx), isFalse);

        final buildsBeforeScroll = titleBuilds;
        for (double offset = 2; offset <= 100; offset += 4) {
          controller.jumpTo(offset);
          await tester.pump();
        }
        expect(titleBuilds, equals(buildsBeforeScroll));
      },
    );

    testWidgets(
      'live GlassStyle ios27 <-> ios26 toggle preserves GlassAppBar child state',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            theme: const GlassThemeData.ios27(),
            appBar: const GlassAppBar(title: _StatefulTitle()),
          ),
        );
        final stateBefore = tester.state<_StatefulTitleState>(
          find.byType(_StatefulTitle),
        );

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: controller,
            theme: const GlassThemeData.ios26(),
            appBar: const GlassAppBar(title: _StatefulTitle()),
          ),
        );
        final stateAfter = tester.state<_StatefulTitleState>(
          find.byType(_StatefulTitle),
        );
        expect(identical(stateBefore, stateAfter), isTrue);
      },
    );

    testWidgets(
      'resolves all CupertinoDynamicColor variants when GlassTheme brightness '
      'diverges from CupertinoTheme brightness',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        const fullDynamic = CupertinoDynamicColor(
          color: Color(0xFF111111),
          darkColor: Color(0xFF222222),
          highContrastColor: Color(0xFF333333),
          darkHighContrastColor: Color(0xFF444444),
          elevatedColor: Color(0xFF555555),
          darkElevatedColor: Color(0xFF666666),
          highContrastElevatedColor: Color(0xFF777777),
          darkHighContrastElevatedColor: Color(0xFF888888),
        );

        Future<int> probeVariant({
          required Brightness glassBrightness,
          required bool highContrast,
          required bool elevated,
        }) async {
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: const Size(402, 874),
                highContrast: highContrast,
              ),
              child: CupertinoApp(
                // Force opposite CupertinoTheme brightness so the manual
                // GlassTheme-synced resolver branch executes for every variant.
                theme: CupertinoThemeData(
                  brightness: glassBrightness == Brightness.dark
                      ? Brightness.light
                      : Brightness.dark,
                ),
                home: GlassAccessibilityScope(
                  reduceTransparency: false,
                  child: GlassTheme(
                    data: GlassThemeData(brightness: glassBrightness),
                    child: CupertinoUserInterfaceLevel(
                      data: elevated
                          ? CupertinoUserInterfaceLevelData.elevated
                          : CupertinoUserInterfaceLevelData.base,
                      child: const Scaffold(
                        extendBodyBehindAppBar: true,
                        appBar: GlassAppBar(
                          title: Text('Variant'),
                          automaticSurfaceVisibility: false,
                          backdropTint: fullDynamic,
                        ),
                        body: SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final dec = tester
              .widget<DecoratedBox>(findScrollUnderDecoratedBox())
              .decoration as BoxDecoration;
          return dec.color!.toARGB32();
        }

        expect(
          await probeVariant(
            glassBrightness: Brightness.light,
            highContrast: false,
            elevated: false,
          ),
          0xFF111111,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.dark,
            highContrast: false,
            elevated: false,
          ),
          0xFF222222,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.light,
            highContrast: true,
            elevated: false,
          ),
          0xFF333333,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.dark,
            highContrast: true,
            elevated: false,
          ),
          0xFF444444,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.light,
            highContrast: false,
            elevated: true,
          ),
          0xFF555555,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.dark,
            highContrast: false,
            elevated: true,
          ),
          0xFF666666,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.light,
            highContrast: true,
            elevated: true,
          ),
          0xFF777777,
        );
        expect(
          await probeVariant(
            glassBrightness: Brightness.dark,
            highContrast: true,
            elevated: true,
          ),
          0xFF888888,
        );
      },
    );

    testWidgets(
      'stays transparent on top rubber-band overscroll and spans optional '
      'bottom widget height when scrolled under',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassTheme(
                data: const GlassThemeData.ios27(),
                child: GlassScaffold(
                  appBar: const GlassAppBar(
                    title: Text('With Bottom'),
                    bottom: PreferredSize(
                      preferredSize: Size.fromHeight(36),
                      child: SizedBox(height: 36),
                    ),
                  ),
                  body: ListView.builder(
                    controller: controller,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    itemCount: 30,
                    itemExtent: 60,
                    itemBuilder: (_, i) => Text('Item $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Rubber-band pull down past offset 0 stays transparent.
        controller.jumpTo(-40.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // Scroll under: surface spans status bar (62) + toolbar (44) + bottom (36) = 142.
        controller.jumpTo(40.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        final surfaceSize =
            tester.getSize(find.byType(GlassAppBarScrollUnderSurface));
        expect(surfaceSize.height, closeTo(62.0 + 44.0 + 36.0, 1e-3));
      },
    );

    testWidgets(
      'ends 54pt below the status bar like UINavigationBar, without moving the '
      'bar, its title, or the content',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        for (final (appBar, surfaceEnd, rowHeight) in [
          (const GlassAppBar(title: Text('Bar')), 116.0, 44.0),
          (GlassAppBar.pinned(title: const Text('Bar')), 116.0, 44.0),
          (
            GlassAppBar.pinned(title: const Text('Bar'), buttonSize: 48),
            116.0,
            48.0
          ),
          // A bar that is already taller, or compact on purpose, keeps its own
          // height.
          (
            const GlassAppBar(title: Text('Bar'), toolbarHeight: 60),
            122.0,
            60.0
          ),
          (
            const GlassAppBar(title: Text('Bar'), toolbarHeight: 32),
            94.0,
            32.0
          ),
          // Always visible: it must not cover the content at rest.
          (
            const GlassAppBar(
              title: Text('Bar'),
              automaticSurfaceVisibility: false,
            ),
            106.0,
            44.0
          ),
        ]) {
          await tester.pumpWidget(
            buildScrollableScaffold(appBar: appBar, controller: controller),
          );
          controller.jumpTo(0);
          await tester.pump();
          expect(appBar.preferredSize.height, rowHeight);
          expect(
              tester.getSize(find.byType(GlassAppBar)).height, 62 + rowHeight);
          expect(tester.getCenter(find.text('Bar')).dy,
              closeTo(62 + rowHeight / 2, 0.5));
          final restingItem = tester.getTopLeft(find.text('Item 0')).dy;

          controller.jumpTo(40);
          await tester.pump();
          expect(tester.getRect(findScrollUnderBackdropFilter()),
              Rect.fromLTRB(0, 0, 800, surfaceEnd));
          expect(tester.getTopLeft(find.text('Item 1')).dy,
              closeTo(restingItem + 60 - 40, 0.01));
        }
      },
    );

    testWidgets(
      'GlassScaffold(extendBody: false) suppresses automatic fullBlur while '
      'still honoring explicit surfaceStyle: fullBlur',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        Widget buildNoExtend(GlassAppBar appBar) => MediaQuery(
              data: const MediaQueryData(
                size: Size(402, 874),
                devicePixelRatio: 3.0,
                padding: EdgeInsets.only(top: 62, bottom: 34),
              ),
              child: CupertinoApp(
                home: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    extendBody: false,
                    appBar: appBar,
                    body: ListView.builder(
                      controller: controller,
                      itemCount: 30,
                      itemExtent: 60,
                      itemBuilder: (_, i) => Text('Item $i'),
                    ),
                  ),
                ),
              ),
            );

        // Automatic backs off because body does not extend behind the bar.
        await tester.pumpWidget(
          buildNoExtend(const GlassAppBar(title: Text('No Extend'))),
        );
        controller.jumpTo(80.0);
        await tester.pump();
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);

        // Explicit fullBlur is still respected if explicitly requested.
        await tester.pumpWidget(
          buildNoExtend(
            const GlassAppBar(
              title: Text('Explicit Full Blur'),
              surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
            ),
          ),
        );
        controller.jumpTo(90.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
      },
    );

    testWidgets(
      'ScrollController(initialScrollOffset: 200) activates surface on mount '
      'via ScrollMetricsNotification',
      (tester) async {
        final controller = ScrollController(initialScrollOffset: 200.0);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(controller: controller),
        );
        await tester.pump();

        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        final dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.toARGB32(), kGlassAppBarBlurTintLight.toARGB32());
      },
    );

    testWidgets(
      'iPhone Duo vertical bar strip suppresses even explicit fullBlur on '
      'GlassAppBar.pinned',
      (tester) async {
        GlassNavigationShellState.debugPinningSupported = true;
        addTearDown(() {
          GlassNavigationShellState.debugPinningSupported = null;
          VerticalBarRegions.instance.debugReset();
        });

        const dpr = 3.0;
        const size = Size(466, 678);
        const viewPad = FakeViewPadding(right: 84 * dpr, bottom: 34 * dpr);
        tester.view
          ..devicePixelRatio = dpr
          ..physicalSize = size * dpr
          ..viewPadding = viewPad
          ..padding = viewPad;
        addTearDown(tester.view.reset);

        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              builder: (context, child) => GlassNavigationShell(child: child!),
              home: GlassScaffold(
                appBar: const GlassAppBar.pinned(
                  title: Text('Duo'),
                  surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
                  automaticSurfaceVisibility: false,
                ),
                body: ListView.builder(
                  controller: controller,
                  itemCount: 30,
                  itemExtent: 60,
                  itemBuilder: (_, i) => Text('Row $i'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(GlassAppBar));
        expect(GlassVerticalBar.maybeOf(ctx), isNotNull);
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    test('rejects infinite surfaceAppearanceExtent and backdropBlurSigma', () {
      expect(
        () => GlassAppBar(surfaceAppearanceExtent: double.infinity),
        throwsAssertionError,
      );
      expect(
        () => GlassAppBar(backdropBlurSigma: double.infinity),
        throwsAssertionError,
      );
      expect(
        () => GlassAppBar.pinned(surfaceAppearanceExtent: double.infinity),
        throwsAssertionError,
      );
      expect(
        () => GlassAppBar.pinned(backdropBlurSigma: double.infinity),
        throwsAssertionError,
      );
    });
  });

  group('GlassAppBar — GlassAdaptiveScope minimal degradation (#674)', () {
    List<ui.FrameTiming> makeFrames(int count, int rasterUs) => List.generate(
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
      'GlassScaffold + automatic GlassAppBar yields blur to lightweight soft '
      'top fade on live degradation to minimal without remounting body or title',
      (tester) async {
        final scopeKey = GlobalKey();
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassAdaptiveScope(
                key: scopeKey,
                allowStepUp: true,
                child: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    appBar: const GlassAppBar(title: _StatefulTitle()),
                    body: ListView.builder(
                      controller: controller,
                      itemCount: 40,
                      itemExtent: 60,
                      itemBuilder: (_, i) => Text('Item $i'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        controller.jumpTo(120.0);
        await tester.pump();

        final titleStateBefore = tester.state<_StatefulTitleState>(
          find.byType(_StatefulTitle),
        );
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isFalse,
        );

        // Degrade to minimal during warm-up (> 28 ms P75).
        // ignore: avoid_dynamic_calls
        final adapter =
            (scopeKey.currentState! as dynamic).adapter as GlassQualityAdapter;
        adapter.simulateFrameTimings(makeFrames(3, 35000));
        await tester.pump();
        await tester.pump();

        // Scroll-under BackdropFilter is gone; GlassScaffold soft fade takes over.
        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isTrue,
        );
        expect(find.byType(ProgressiveBlur), findsNothing);
        // Scroll offset and app bar title state are preserved.
        expect(controller.offset, closeTo(120.0, 1e-3));
        expect(
          identical(
            titleStateBefore,
            tester.state<_StatefulTitleState>(find.byType(_StatefulTitle)),
          ),
          isTrue,
        );

        // Recover to standard -> automatic scroll-under blur returns.
        adapter.simulateFrameTimings(makeFrames(6, 2000));
        await tester.pump();
        await tester.pump();
        controller.jumpTo(124.0);
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isFalse,
        );
        expect(
          identical(
            titleStateBefore,
            tester.state<_StatefulTitleState>(find.byType(_StatefulTitle)),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'GlassScaffold(edgeStyle: blur) degrades to soft under minimal scope',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassAdaptiveScope(
                initialQuality: GlassQuality.minimal,
                child: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    edgeStyle: GlassScrollEdgeStyle.blur,
                    appBar: const GlassAppBar(title: Text('Blur Scaffold')),
                    body: ListView.builder(
                      controller: controller,
                      itemCount: 30,
                      itemExtent: 60,
                      itemBuilder: (_, i) => Text('Row $i'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        controller.jumpTo(80.0);
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsNothing);
        expect(find.byType(ProgressiveBlur), findsNothing);
        final edge = tester.widget<GlassScrollEdgeEffect>(
          find.byType(GlassScrollEdgeEffect),
        );
        expect(edge.fadeTop, isTrue);
      },
    );

    testWidgets(
      'standalone CupertinoPageScaffold GlassAppBar skips BackdropFilter at '
      'minimal and lifts tint opacity for light, dark, and minimalOpacity',
      (tester) async {
        Future<BoxDecoration> pumpStandalone({
          required Brightness brightness,
          double? minimalOpacity,
          Color? backdropTint,
          bool reduceTransparency = false,
        }) async {
          final ctrl = ScrollController();
          addTearDown(ctrl.dispose);

          await tester.pumpWidget(
            MediaQuery(
              key: UniqueKey(),
              data: MediaQueryData(
                size: const Size(402, 874),
                devicePixelRatio: 3.0,
                padding: const EdgeInsets.only(top: 62, bottom: 34),
                platformBrightness: brightness,
              ),
              child: CupertinoApp(
                theme: CupertinoThemeData(brightness: brightness),
                home: GlassAccessibilityScope(
                  reduceTransparency: reduceTransparency,
                  child: GlassAdaptiveScope(
                    initialQuality: GlassQuality.minimal,
                    minimalOpacity: minimalOpacity,
                    child: GlassTheme(
                      data: GlassThemeData(brightness: brightness),
                      child: CupertinoPageScaffold(
                        navigationBar: GlassAppBar(
                          title: const Text('Standalone'),
                          backdropTint: backdropTint,
                        ),
                        child: ListView.builder(
                          controller: ctrl,
                          itemCount: 30,
                          itemExtent: 60,
                          itemBuilder: (_, i) => Text('Row $i'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          // Still invisible at scroll offset 0.
          expect(findScrollUnderBackdropFilter(), findsNothing);
          expect(findScrollUnderDecoratedBox(), findsNothing);

          ctrl.jumpTo(50.0);
          await tester.pump();

          expect(findScrollUnderBackdropFilter(), findsNothing);
          expect(findScrollUnderDecoratedBox(), findsOneWidget);
          return tester
              .widget<DecoratedBox>(findScrollUnderDecoratedBox())
              .decoration as BoxDecoration;
        }

        final lightDec = await pumpStandalone(brightness: Brightness.light);
        expect(
          lightDec.color!.a,
          closeTo(kGlassAppBarMinimalTintAlphaLight, 1e-2),
        );
        expect(
          (lightDec.border! as Border).bottom.color.toARGB32(),
          kGlassAppBarHairlineLight.toARGB32(),
        );

        final darkDec = await pumpStandalone(brightness: Brightness.dark);
        expect(
          darkDec.color!.a,
          closeTo(kGlassAppBarMinimalTintAlphaDark, 1e-2),
        );
        expect(
          (darkDec.border! as Border).bottom.color.toARGB32(),
          kGlassAppBarHairlineDark.toARGB32(),
        );

        final customFloorDec = await pumpStandalone(
          brightness: Brightness.light,
          minimalOpacity: 0.75,
        );
        expect(customFloorDec.color!.a, closeTo(0.75, 1e-2));

        // Reduce Transparency takes precedence over adaptive minimal defaults.
        final rtDec = await pumpStandalone(
          brightness: Brightness.light,
          reduceTransparency: true,
        );
        expect(
          rtDec.color!.toARGB32(),
          kGlassAppBarReduceTransparencyTintLight.toARGB32(),
        );
        expect(
          (rtDec.border! as Border).bottom.color.toARGB32(),
          kGlassAppBarHairlineHighContrastLight.toARGB32(),
        );
      },
    );

    testWidgets(
      'explicit fullBlur and edgeFade: false keep scroll-under tint surface '
      'without BackdropFilter at minimal',
      (tester) async {
        final ctrl1 = ScrollController();
        addTearDown(ctrl1.dispose);

        // Explicit fullBlur inside GlassScaffold keeps top fade off and skips blur.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassAdaptiveScope(
                initialQuality: GlassQuality.minimal,
                child: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    appBar: const GlassAppBar(
                      title: Text('Explicit FullBlur'),
                      surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
                    ),
                    body: ListView.builder(
                      controller: ctrl1,
                      itemCount: 30,
                      itemExtent: 60,
                      itemBuilder: (_, i) => Text('Row $i'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        ctrl1.jumpTo(40.0);
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(findScrollUnderDecoratedBox(), findsOneWidget);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isFalse,
        );

        // GlassScaffold(edgeFade: false) + automatic keeps fadeTop off and skips blur.
        final ctrl2 = ScrollController();
        addTearDown(ctrl2.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassAdaptiveScope(
                initialQuality: GlassQuality.minimal,
                child: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    edgeFade: false,
                    appBar: const GlassAppBar(title: Text('No Edge Fade')),
                    body: ListView.builder(
                      controller: ctrl2,
                      itemCount: 30,
                      itemExtent: 60,
                      itemBuilder: (_, i) => Text('Row $i'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        ctrl2.jumpTo(40.0);
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(findScrollUnderDecoratedBox(), findsOneWidget);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isFalse,
        );
      },
    );

    testWidgets(
      'backdropBlurSigma: 0.0 is neither suppressed nor opacity-lifted at minimal',
      (tester) async {
        final ctrl = ScrollController();
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassAdaptiveScope(
                initialQuality: GlassQuality.minimal,
                child: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: GlassScaffold(
                    appBar: const GlassAppBar(
                      title: Text('Zero Sigma'),
                      backdropBlurSigma: 0.0,
                      backdropTint: Color(0x40336699),
                    ),
                    body: ListView.builder(
                      controller: ctrl,
                      itemCount: 30,
                      itemExtent: 60,
                      itemBuilder: (_, i) => Text('Row $i'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        ctrl.jumpTo(50.0);
        await tester.pump();

        expect(find.byType(GlassAppBarScrollUnderSurface), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsNothing);
        expect(
          tester
              .widget<GlassScrollEdgeEffect>(find.byType(GlassScrollEdgeEffect))
              .fadeTop,
          isFalse,
        );
        final dec = tester
            .widget<DecoratedBox>(findScrollUnderDecoratedBox())
            .decoration as BoxDecoration;
        expect(dec.color!.toARGB32(), const Color(0x40336699).toARGB32());
      },
    );
  });

  group('Issue #676 — overlay scroll isolation & scrollController ownership',
      () {
    testWidgets(
      'scrollable GlassMenu inside GlassScaffold does not wipe or falsely '
      'activate GlassAppBar fullBlur',
      (tester) async {
        final pageCtrl = ScrollController();
        final menuCtrl = GlassMenuController();
        addTearDown(pageCtrl.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: pageCtrl,
            appBar: GlassAppBar(
              title: const Text('Menu Isolation'),
              actions: [
                GlassMenu(
                  controller: menuCtrl,
                  menuHeight: 200,
                  triggerBuilder: (context, toggle) => GlassIconButton(
                    icon: const Icon(CupertinoIcons.ellipsis),
                    onPressed: toggle,
                  ),
                  items: [
                    for (var i = 0; i < 20; i++)
                      GlassMenuItem(title: 'Option $i', onTap: () {}),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        // 1. Page scrolled under -> opening and scrolling GlassMenu must not
        //    overwrite fullBlur with the menu's extentBefore (0.0).
        pageCtrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        expect(
          tester.widget<BackdropFilter>(findScrollUnderBackdropFilter()).filter,
          equals(
            ui.ImageFilter.blur(
              sigmaX: 20.0,
              sigmaY: 20.0,
              tileMode: ui.TileMode.clamp,
            ),
          ),
        );

        menuCtrl.open();
        await tester.pumpAndSettle();
        expect(find.text('Option 0'), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
        expect(
          tester.widget<BackdropFilter>(findScrollUnderBackdropFilter()).filter,
          equals(
            ui.ImageFilter.blur(
              sigmaX: 20.0,
              sigmaY: 20.0,
              tileMode: ui.TileMode.clamp,
            ),
          ),
        );

        // Scroll inside the open menu — GlassAppBar fullBlur stays intact.
        await tester.drag(find.text('Option 1'), const Offset(0, -140));
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        menuCtrl.close();
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // 2. Page at offset 0 -> opening and scrolling GlassMenu must not
        //    falsely activate GlassAppBar fullBlur.
        pageCtrl.jumpTo(0.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        menuCtrl.open();
        await tester.pumpAndSettle();
        await tester.drag(find.text('Option 1'), const Offset(0, -140));
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        menuCtrl.close();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'scrollable GlassPopover (morphing and arrowed) does not wipe or '
      'falsely activate GlassAppBar fullBlur',
      (tester) async {
        for (final showArrow in [false, true]) {
          final pageCtrl = ScrollController();
          final popoverCtrl = GlassPopoverController();
          final popoverScrollCtrl = ScrollController();
          addTearDown(pageCtrl.dispose);
          addTearDown(popoverScrollCtrl.dispose);

          await tester.pumpWidget(
            buildScrollableScaffold(
              controller: pageCtrl,
              appBar: GlassAppBar(
                title: Text('Popover arrow=$showArrow'),
                actions: [
                  GlassPopover(
                    controller: popoverCtrl,
                    showArrow: showArrow,
                    popoverWidth: 220,
                    popoverHeight: 180,
                    triggerBuilder: (context, toggle) => GlassIconButton(
                      icon: const Icon(CupertinoIcons.info),
                      onPressed: toggle,
                    ),
                    contentBuilder: (context, close) => ListView.builder(
                      controller: popoverScrollCtrl,
                      itemCount: 25,
                      itemExtent: 44,
                      itemBuilder: (_, i) => Text('PopRow $i'),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();

          // Scrolled page keeps fullBlur across popover open + scroll.
          pageCtrl.jumpTo(120.0);
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsOneWidget);

          popoverCtrl.open();
          await tester.pumpAndSettle();
          expect(find.text('PopRow 0'), findsOneWidget);
          expect(findScrollUnderBackdropFilter(), findsOneWidget);

          popoverScrollCtrl.jumpTo(120.0);
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsOneWidget);

          popoverCtrl.close();
          await tester.pumpAndSettle();

          // Page at offset 0 stays transparent when popover scrolls.
          pageCtrl.jumpTo(0.0);
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsNothing);

          popoverCtrl.open();
          await tester.pumpAndSettle();
          popoverScrollCtrl.jumpTo(120.0);
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsNothing);

          popoverCtrl.close();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'scrollable GlassTip popover and expanded GlassEditMenu do not wipe '
      'GlassAppBar fullBlur',
      (tester) async {
        // 1. GlassTip with scrollable custom content
        final pageCtrl = ScrollController();
        final tipCtrl = GlassTipController();
        final tipScrollCtrl = ScrollController();
        addTearDown(pageCtrl.dispose);
        addTearDown(tipScrollCtrl.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: pageCtrl,
            appBar: GlassAppBar(
              title: const Text('Tip Isolation'),
              actions: [
                GlassTip(
                  controller: tipCtrl,
                  title: 'Tips',
                  content: SizedBox(
                    height: 100,
                    child: ListView.builder(
                      controller: tipScrollCtrl,
                      itemCount: 15,
                      itemExtent: 36,
                      itemBuilder: (_, i) => Text('TipRow $i'),
                    ),
                  ),
                  child: GlassIconButton(
                    icon: const Icon(CupertinoIcons.question),
                    onPressed: tipCtrl.show,
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        pageCtrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        tipCtrl.show();
        await tester.pumpAndSettle();
        expect(find.text('TipRow 0'), findsOneWidget);
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        tipScrollCtrl.jumpTo(80.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        tipCtrl.dismiss();
        await tester.pumpAndSettle();

        // 2. GlassEditMenu vertical overflow SingleChildScrollView inside GlassScaffold
        final editPageCtrl = ScrollController();
        addTearDown(editPageCtrl.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassTheme(
                data: const GlassThemeData.ios27(),
                child: GlassScaffold(
                  appBar: const GlassAppBar(title: Text('EditMenu Isolation')),
                  bodyOverlays: [
                    Positioned.fill(
                      child: GlassEditMenu(
                        anchors: const TextSelectionToolbarAnchors(
                          primaryAnchor: Offset(200, 300),
                        ),
                        items: [
                          for (var i = 0; i < 16; i++)
                            GlassEditMenuItem(
                              label: 'Action $i',
                              onPressed: () {},
                            ),
                        ],
                      ),
                    ),
                  ],
                  body: ListView.builder(
                    controller: editPageCtrl,
                    itemCount: 40,
                    itemExtent: 60,
                    itemBuilder: (_, i) => Text('Row $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        editPageCtrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Expand the overflow pill into the vertical scrollable menu.
        final chevron = find.byIcon(CupertinoIcons.chevron_right);
        expect(chevron, findsOneWidget);
        await tester.tap(chevron);
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Scroll the vertical edit menu — GlassAppBar fullBlur stays intact.
        final editScroll = find.descendant(
          of: find.byType(GlassEditMenu),
          matching: find.byType(SingleChildScrollView),
        );
        expect(editScroll, findsOneWidget);
        await tester.drag(editScroll, const Offset(0, -120));
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
      },
    );

    testWidgets(
      'kept-alive IndexedStack tab remounting GlassAppBar and GlassAppBar.pinned '
      'with scrollController restores fullBlur and backdrop isolation on frame 0',
      (tester) async {
        for (final usePinned in [false, true]) {
          final tab0Ctrl = ScrollController();
          final tab1Ctrl = ScrollController();
          addTearDown(tab0Ctrl.dispose);
          addTearDown(tab1Ctrl.dispose);

          var activeTab = 0;
          late StateSetter setTab;

          Widget buildBar(int tab) {
            final ctrl = tab == 0 ? tab0Ctrl : tab1Ctrl;
            return usePinned
                ? GlassAppBar.pinned(
                    key: ValueKey('bar-$tab'),
                    title: Text('Tab $tab'),
                    scrollController: ctrl,
                  )
                : GlassAppBar(
                    key: ValueKey('bar-$tab'),
                    title: Text('Tab $tab'),
                    scrollController: ctrl,
                  );
          }

          await tester.pumpWidget(
            MediaQuery(
              key: ValueKey('indexed-stack-pinned-$usePinned'),
              data: const MediaQueryData(
                size: Size(402, 874),
                devicePixelRatio: 3.0,
                padding: EdgeInsets.only(top: 62, bottom: 34),
              ),
              child: CupertinoApp(
                home: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      setTab = setState;
                      return GlassScaffold(
                        appBar: buildBar(activeTab),
                        body: IndexedStack(
                          index: activeTab,
                          children: [
                            ListView.builder(
                              controller: tab0Ctrl,
                              itemCount: 40,
                              itemExtent: 60,
                              itemBuilder: (_, i) => Text('T0-$i'),
                            ),
                            ListView.builder(
                              controller: tab1Ctrl,
                              itemCount: 40,
                              itemExtent: 60,
                              itemBuilder: (_, i) => Text('T1-$i'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsNothing);

          // Scroll Tab 0 down to 120.
          tab0Ctrl.jumpTo(120.0);
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsOneWidget);

          // Switch to Tab 1 (at offset 0) — unmounts bar-0, mounts bar-1.
          setTab(() => activeTab = 1);
          await tester.pump();
          expect(findScrollUnderBackdropFilter(), findsNothing);
          expect(
            find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
            findsNothing,
          );

          // Switch back to Tab 0 (kept alive at offset 120) — mounts a fresh
          // bar-0 over the already-scrolled Tab 0 list. Must restore fullBlur
          // and local backdrop isolation on frame 0 without flicker!
          setTab(() => activeTab = 0);
          await tester.pump();
          expect(
            findScrollUnderBackdropFilter(),
            findsOneWidget,
            reason: 'pinned=$usePinned must restore fullBlur on frame 0',
          );
          expect(
            tester
                .widget<BackdropFilter>(findScrollUnderBackdropFilter())
                .filter,
            equals(
              ui.ImageFilter.blur(
                sigmaX: 20.0,
                sigmaY: 20.0,
                tileMode: ui.TileMode.clamp,
              ),
            ),
          );
          expect(
            find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
            findsOneWidget,
            reason: 'pinned=$usePinned must isolate backdrop group on frame 0',
          );
        }
      },
    );

    testWidgets(
      'swapping scrollController on a mounted GlassAppBar updates fullBlur '
      'immediately and ignores sibling/unrelated scrollables',
      (tester) async {
        final tab0Ctrl = ScrollController();
        final tab1Ctrl = ScrollController();
        final siblingCtrl = ScrollController();
        addTearDown(tab0Ctrl.dispose);
        addTearDown(tab1Ctrl.dispose);
        addTearDown(siblingCtrl.dispose);

        var activeTab = 0;
        late StateSetter setTab;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassTheme(
                data: const GlassThemeData.ios27(),
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setTab = setState;
                    return GlassScaffold(
                      appBar: GlassAppBar(
                        title: Text('Shared Bar $activeTab'),
                        scrollController: activeTab == 0 ? tab0Ctrl : tab1Ctrl,
                      ),
                      body: IndexedStack(
                        index: activeTab,
                        children: [
                          ListView.builder(
                            controller: tab0Ctrl,
                            itemCount: 40,
                            itemExtent: 60,
                            itemBuilder: (_, i) => Text('A-$i'),
                          ),
                          Column(
                            children: [
                              Expanded(
                                child: ListView.builder(
                                  controller: tab1Ctrl,
                                  itemCount: 40,
                                  itemExtent: 60,
                                  itemBuilder: (_, i) => Text('B-$i'),
                                ),
                              ),
                              SizedBox(
                                height: 150,
                                child: ListView.builder(
                                  controller: siblingCtrl,
                                  itemCount: 40,
                                  itemExtent: 40,
                                  itemBuilder: (_, i) => Text('Sib-$i'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Scroll tab 0 -> active.
        tab0Ctrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Swap controller to tab 1 (at 0) -> immediately clears on frame 0.
        setTab(() => activeTab = 1);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // Scrolling an unrelated sibling vertical ListView must not activate blur.
        siblingCtrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // Scroll tab 1 -> activates; scrolling sibling back to 0 must not wipe it.
        tab1Ctrl.jumpTo(80.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        siblingCtrl.jumpTo(0.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Swap back to tab 0 (still at 120) -> stays active on frame 0.
        setTab(() => activeTab = 0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
      },
    );

    testWidgets(
      'GlassAppBar forwards largeTitleController.scrollController automatically '
      'on remount and allows explicit scrollController override',
      (tester) async {
        final largeTitleCtrl = GlassLargeTitleController();
        final overrideCtrl = ScrollController();
        addTearDown(largeTitleCtrl.dispose);
        addTearDown(overrideCtrl.dispose);

        var barEpoch = 0;
        ScrollController? explicitOverride;
        late StateSetter rebuild;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: CupertinoApp(
              home: GlassTheme(
                data: const GlassThemeData.ios27(),
                child: StatefulBuilder(
                  builder: (context, setState) {
                    rebuild = setState;
                    return GlassScaffold(
                      appBar: GlassAppBar(
                        key: ValueKey('lt-bar-$barEpoch'),
                        title: const Text('Chats'),
                        largeTitleController: largeTitleCtrl,
                        scrollController: explicitOverride,
                      ),
                      body: Column(
                        children: [
                          Expanded(
                            child: CustomScrollView(
                              controller: largeTitleCtrl.scrollController,
                              slivers: [
                                GlassLargeTitle(
                                  text: 'Chats',
                                  controller: largeTitleCtrl,
                                ),
                                SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (_, i) => SizedBox(
                                      height: 50,
                                      child: Text('Chat $i'),
                                    ),
                                    childCount: 40,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 120,
                            child: ListView.builder(
                              controller: overrideCtrl,
                              itemCount: 30,
                              itemExtent: 40,
                              itemBuilder: (_, i) => Text('Over $i'),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        largeTitleCtrl.scrollController.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Force-remount GlassAppBar over already-scrolled largeTitleController.
        rebuild(() => barEpoch = 1);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // Explicit scrollController takes precedence over largeTitleController.
        rebuild(() => explicitOverride = overrideCtrl);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        overrideCtrl.jumpTo(50.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);
      },
    );

    testWidgets(
      'scrollController syncs same-frame attachment without '
      'ScrollNotificationObserver, handles nested depth > 0, reversed lists, '
      'content shrink, and ignores horizontal controllers',
      (tester) async {
        // 1. Standalone Stack (no ScrollNotificationObserver), appBar mounted
        //    BEFORE ListView with initialScrollOffset > 0.
        final standaloneCtrl = ScrollController(initialScrollOffset: 120.0);
        addTearDown(standaloneCtrl.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              devicePixelRatio: 3.0,
              padding: EdgeInsets.only(top: 62, bottom: 34),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: CupertinoTheme(
                data: const CupertinoThemeData(),
                child: GlassTheme(
                  data: const GlassThemeData.ios27(),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: GlassAppBar(
                          title: const Text('Standalone'),
                          scrollController: standaloneCtrl,
                        ),
                      ),
                      Positioned.fill(
                        child: ListView.builder(
                          controller: standaloneCtrl,
                          itemCount: 40,
                          itemExtent: 60,
                          itemBuilder: (_, i) => Text('S-$i'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        // Post-frame sync picks up same-frame attachment.
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        standaloneCtrl.jumpTo(0.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        standaloneCtrl.jumpTo(40.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // 2. Nested vertical list inside PageView (depth == 1) works with
        //    explicit scrollController without custom notificationPredicate.
        final nestedCtrl = ScrollController();
        addTearDown(nestedCtrl.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(size: Size(402, 874)),
            child: CupertinoApp(
              home: GlassTheme(
                data: const GlassThemeData.ios27(),
                child: GlassScaffold(
                  appBar: GlassAppBar(
                    title: const Text('Nested Bound'),
                    scrollController: nestedCtrl,
                  ),
                  body: PageView(
                    children: [
                      ListView.builder(
                        controller: nestedCtrl,
                        itemCount: 30,
                        itemExtent: 60,
                        itemBuilder: (_, i) => Text('NB-$i'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        nestedCtrl.jumpTo(50.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        // 3. Reversed vertical list with scrollController activates on mount
        //    and clears when content shrinks via ScrollMetricsNotification.
        final revCtrl = ScrollController();
        addTearDown(revCtrl.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: revCtrl,
            reverse: true,
            itemCount: 40,
            appBar: GlassAppBar(
              title: const Text('Reversed Bound'),
              scrollController: revCtrl,
            ),
          ),
        );
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsOneWidget);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: revCtrl,
            reverse: true,
            itemCount: 1,
            appBar: GlassAppBar(
              title: const Text('Reversed Bound'),
              scrollController: revCtrl,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(findScrollUnderBackdropFilter(), findsNothing);

        // 4. Horizontal ScrollController is ignored.
        final hCtrl = ScrollController();
        addTearDown(hCtrl.dispose);

        await tester.pumpWidget(
          buildScrollableScaffold(
            controller: hCtrl,
            scrollDirection: Axis.horizontal,
            appBar: GlassAppBar(
              title: const Text('Horizontal Bound'),
              scrollController: hCtrl,
            ),
          ),
        );
        await tester.pump();
        hCtrl.jumpTo(120.0);
        await tester.pump();
        expect(findScrollUnderBackdropFilter(), findsNothing);
      },
    );
  });
}

class _StatefulTitle extends StatefulWidget {
  const _StatefulTitle();

  @override
  State<_StatefulTitle> createState() => _StatefulTitleState();
}

class _StatefulTitleState extends State<_StatefulTitle> {
  @override
  Widget build(BuildContext context) => const Text('Stateful');
}

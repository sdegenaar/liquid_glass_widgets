import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_backdrop_group_boundary.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';

void main() {
  tearDown(() {
    LensContentWarp.debugMenuOpenWarpSupported = null;
  });

  List<Widget> sampleItems({bool includeSubmenu = false}) => [
        GlassMenuItem(
          title: 'Open',
          icon: const Icon(CupertinoIcons.doc),
          onTap: () {},
        ),
        GlassMenuItem(
          title: 'Favorite',
          icon: const Icon(CupertinoIcons.star),
          onTap: () {},
        ),
        if (includeSubmenu)
          GlassMenuItem(
            title: 'Share',
            icon: const Icon(CupertinoIcons.share),
            onTap: () {},
            submenu: [
              GlassMenuItem(title: 'Messages', onTap: () {}),
              GlassMenuItem(title: 'Mail', onTap: () {}),
              GlassMenuItem(title: 'Copy Link', onTap: () {}),
            ],
          ),
        GlassMenuItem(
          title: 'Duplicate',
          icon: const Icon(CupertinoIcons.doc_on_doc),
          onTap: () {},
        ),
        GlassMenuItem(
          title: 'Delete',
          icon: const Icon(CupertinoIcons.trash),
          isDestructive: true,
          onTap: () {},
        ),
      ];

  Widget buildHost({
    required GlassMenuController controller,
    GlassQuality quality = GlassQuality.premium,
    bool platformViewBackdrop = false,
    Color? opaqueColor,
    bool disableAnimations = false,
    bool? reduceMotion,
    bool? reduceTransparency,
    bool includeSubmenu = false,
    bool morphFromZero = false,
  }) {
    Widget body = Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassMenu(
          controller: controller,
          quality: quality,
          platformViewBackdrop: platformViewBackdrop,
          opaqueColor: opaqueColor,
          morphFromZero: morphFromZero,
          triggerBuilder: (context, toggle) => GlassButton(
            icon: const Icon(CupertinoIcons.ellipsis),
            onTap: toggle,
          ),
          items: sampleItems(includeSubmenu: includeSubmenu),
        ),
      ),
    );
    if (reduceMotion != null || reduceTransparency != null) {
      body = GlassAccessibilityScope(
        reduceMotion: reduceMotion,
        reduceTransparency: reduceTransparency,
        child: body,
      );
    }
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: body),
      ),
    );
  }

  group('GlassMenu opening edge refraction (#593)', () {
    testWidgets(
      'applies calibrated inward LensContentWarp mid-open and settles to '
      'strict zero cost without remounting menu content',
      (tester) async {
        LensContentWarp.debugMenuOpenWarpSupported = true;
        final controller = GlassMenuController();

        await tester.pumpWidget(buildHost(controller: controller));
        await tester.pumpAndSettle();

        // Idle closed menu mounts zero LensContentWarp.
        expect(find.byType(LensContentWarp), findsNothing);

        controller.open();
        // Advance into the row-reveal window (~192 ms, 12 × 16 ms frames).
        Element? scrollElementMidOpen;
        LensContentWarp? peakWarp;
        for (var i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final warpFinder = find.byType(LensContentWarp);
          if (warpFinder.evaluate().isNotEmpty) {
            final w = tester.widget<LensContentWarp>(warpFinder);
            if (w.lift > 0.5 &&
                (peakWarp == null ||
                    w.optics.contentDisplacement.abs() >
                        peakWarp.optics.contentDisplacement.abs())) {
              peakWarp = w;
            }
          }
          final scrollFinder = find.byType(SingleChildScrollView);
          if (scrollElementMidOpen == null &&
              scrollFinder.evaluate().isNotEmpty) {
            scrollElementMidOpen = tester.element(scrollFinder);
          }
        }

        expect(
          peakWarp,
          isNotNull,
          reason: 'Expected active LensContentWarp during GlassMenu open',
        );
        expect(peakWarp!.lift, equals(1.0));
        expect(peakWarp.optics.enabled, isTrue);
        expect(peakWarp.optics.contentDisplacement, lessThan(-15.0));
        expect(peakWarp.optics.contentBevel, greaterThan(15.0));
        expect(peakWarp.optics.ovalization, closeTo(0.5, 1e-6));
        expect(peakWarp.optics.aberration, equals(0.0));
        expect(peakWarp.clipBehavior, equals(Clip.none));

        // Verify lensGeometry resolves a valid rounded rect covering the box.
        final geom = peakWarp.lensGeometry(const Size(250, 220));
        expect(
            geom.rrect.outerRect, equals(const Rect.fromLTWH(0, 0, 250, 220)));
        expect(geom.transform, equals(Matrix4.identity()));

        // Settle completely.
        await tester.pumpAndSettle();

        // Menu content element must remain identical (zero remount when warp
        // settles to rest).
        expect(scrollElementMidOpen, isNotNull);
        expect(
          tester.element(find.byType(SingleChildScrollView)),
          same(scrollElementMidOpen),
          reason:
              'Settling LensContentWarp must not remount SingleChildScrollView.',
        );

        // Strict zero resting cost assertions.
        final settledWarp =
            tester.widget<LensContentWarp>(find.byType(LensContentWarp));
        expect(settledWarp.lift, equals(0.0));
        expect(settledWarp.optics.enabled, isFalse);

        // Inspect LensContentWarp's own ClipPath -> ImageFiltered -> ClipRect
        // chain (descendant SingleChildScrollView may mount its own
        // StretchingOverscrollIndicator ImageFiltered under Impeller).
        final clipPath = tester.widget<ClipPath>(
          find
              .descendant(
                of: find.byType(LensContentWarp),
                matching: find.byType(ClipPath),
              )
              .first,
        );
        expect(clipPath.clipBehavior, equals(Clip.none));

        final filter = clipPath.child! as ImageFiltered;
        expect(filter.enabled, isFalse);

        final clipRect = filter.child! as ClipRect;
        expect(clipRect.clipBehavior, equals(Clip.none));

        expect(
          find.descendant(
            of: find.byType(LensContentWarp),
            matching: find.byWidgetPredicate(
              (w) => w is ColoredBox && w.color == const Color(0x01000000),
            ),
          ),
          findsNothing,
          reason: 'Settled menu must not paint 1/255 alpha ColoredBox.',
        );

        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );

    testWidgets(
      'keeps LensContentWarp disabled throughout close animation',
      (tester) async {
        LensContentWarp.debugMenuOpenWarpSupported = true;
        final controller = GlassMenuController();

        await tester.pumpWidget(buildHost(controller: controller));
        controller.open();
        await tester.pumpAndSettle();

        controller.close();
        for (var i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final warpFinder = find.byType(LensContentWarp);
          if (warpFinder.evaluate().isNotEmpty) {
            final warp = tester.widget<LensContentWarp>(warpFinder);
            expect(
              warp.lift,
              equals(0.0),
              reason: 'Closing GlassMenu must not apply opening edge warp',
            );
            expect(warp.optics.enabled, isFalse);
          }
        }
        await tester.pumpAndSettle();
        expect(find.byType(LensContentWarp), findsNothing);
      },
    );
  });

  group('GlassMenu opening warp gating', () {
    Future<void> expectNoOpenWarp(
      WidgetTester tester,
      Widget host,
      GlassMenuController controller,
    ) async {
      await tester.pumpWidget(host);
      await tester.pumpAndSettle();
      controller.open();
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(LensContentWarp), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.byType(LensContentWarp), findsNothing);
    }

    testWidgets('omits LensContentWarp on GlassQuality.standard',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, quality: GlassQuality.standard),
        c,
      );
    });

    testWidgets('omits LensContentWarp on GlassQuality.minimal',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, quality: GlassQuality.minimal),
        c,
      );
    });

    testWidgets('omits LensContentWarp when shader filters are unsupported',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = false;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, quality: GlassQuality.premium),
        c,
      );
    });

    testWidgets('omits LensContentWarp when platformViewBackdrop is true',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, platformViewBackdrop: true),
        c,
      );
    });

    testWidgets('omits LensContentWarp under MediaQuery disableAnimations',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, disableAnimations: true),
        c,
      );
    });

    testWidgets(
        'omits LensContentWarp under GlassAccessibilityScope reduceMotion',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, reduceMotion: true),
        c,
      );
    });

    testWidgets('omits LensContentWarp under reduceTransparency',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, reduceTransparency: true),
        c,
      );
    });

    testWidgets('omits LensContentWarp when opaqueColor is provided',
        (tester) async {
      LensContentWarp.debugMenuOpenWarpSupported = true;
      final c = GlassMenuController();
      await expectNoOpenWarp(
        tester,
        buildHost(controller: c, opaqueColor: CupertinoColors.systemBackground),
        c,
      );
    });
  });

  group('GlassMenu warp composition', () {
    testWidgets(
      'preserves GlassBackdropGroup eligibility when closed and isolates '
      'open menu overlay with GlassBackdropGroup(enabled: false)',
      (tester) async {
        LensContentWarp.debugMenuOpenWarpSupported = true;
        final controller = GlassMenuController();

        await tester.pumpWidget(
          MaterialApp(
            home: GlassScaffold(
              appBar: GlassAppBar(
                title: const Text('Menu Group'),
                actions: [
                  GlassMenu(
                    controller: controller,
                    quality: GlassQuality.premium,
                    triggerBuilder: (context, toggle) => GlassButton(
                      icon: const Icon(CupertinoIcons.ellipsis),
                      onTap: toggle,
                    ),
                    items: sampleItems(),
                  ),
                ],
              ),
              body: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger stays eligible for enclosing GlassBackdropGroup while idle.
        final buttonRo = tester.renderObject(find.byType(GlassButton));
        final boundaryRo = tester
            .renderObjectList<RenderGlassBackdropGroupBoundary>(
              find.byType(GlassBackdropGroupBoundary, skipOffstage: false),
            )
            .last;
        var blockedByRenderPass = false;
        RenderObject? cursor = buttonRo.parent;
        while (cursor != null && cursor != boundaryRo) {
          if (opensRenderPassBelow(cursor)) {
            blockedByRenderPass = true;
            break;
          }
          cursor = cursor.parent;
        }
        expect(blockedByRenderPass, isFalse);

        // Open menu: LensContentWarp sits inside GlassBackdropGroup(enabled: false).
        controller.open();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(LensContentWarp), findsOneWidget);
        final enclosingGroups = tester
            .widgetList<GlassBackdropGroup>(
              find.ancestor(
                of: find.byType(LensContentWarp),
                matching: find.byType(GlassBackdropGroup),
              ),
            )
            .toList();
        expect(enclosingGroups, isNotEmpty);
        expect(enclosingGroups.first.enabled, isFalse);

        await tester.pumpAndSettle();
        expect(
          tester.widget<LensContentWarp>(find.byType(LensContentWarp)).lift,
          equals(0.0),
        );
      },
    );

    testWidgets(
      'composes with OverlayEscapeScope and nested submenus (zero warp on '
      'submenu cards, Escape pops submenu before closing root menu)',
      (tester) async {
        LensContentWarp.debugMenuOpenWarpSupported = true;
        final controller = GlassMenuController();

        await tester.pumpWidget(
          buildHost(controller: controller, includeSubmenu: true),
        );
        await tester.pumpAndSettle();

        controller.open();
        await tester.pumpAndSettle();
        expect(find.text('Share'), findsOneWidget);
        expect(find.byType(LensContentWarp), findsOneWidget);
        expect(
          tester.widget<LensContentWarp>(find.byType(LensContentWarp)).lift,
          equals(0.0),
        );

        // Push submenu: no LensContentWarp added on submenu card (matches
        // native iOS 27 where submenus have 0 LensingSDFLayer passes) and root
        // warp stays strictly idle.
        await tester.tap(find.text('Share'));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(find.byType(LensContentWarp), findsOneWidget);
          expect(
            tester.widget<LensContentWarp>(find.byType(LensContentWarp)).lift,
            equals(0.0),
          );
        }
        await tester.pumpAndSettle();
        expect(find.text('Messages'), findsOneWidget);
        expect(controller.submenuDepth, equals(1));

        // First Escape pops the submenu, keeping root menu open at rest.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(controller.submenuDepth, equals(0));
        expect(controller.isOpen, isTrue);
        expect(find.text('Messages'), findsNothing);
        expect(find.text('Open'), findsOneWidget);
        expect(
          tester.widget<LensContentWarp>(find.byType(LensContentWarp)).lift,
          equals(0.0),
        );

        // Second Escape closes the menu completely.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
        expect(find.byType(LensContentWarp), findsNothing);
      },
    );

    testWidgets(
      'morphFromZero: true keeps displacement and bevel bounded within live '
      'LensContentWarp dimensions across every opening frame',
      (tester) async {
        LensContentWarp.debugMenuOpenWarpSupported = true;
        final controller = GlassMenuController();

        await tester.pumpWidget(
          buildHost(controller: controller, morphFromZero: true),
        );
        await tester.pumpAndSettle();

        controller.open();
        var sawActiveWarp = false;
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final warpFinder = find.byType(LensContentWarp);
          if (warpFinder.evaluate().isNotEmpty) {
            final warp = tester.widget<LensContentWarp>(warpFinder);
            final size = tester.getSize(warpFinder);
            final minSide = size.width < size.height ? size.width : size.height;
            if (warp.lift > 0.5) {
              sawActiveWarp = true;
              expect(
                warp.optics.contentDisplacement.abs(),
                lessThanOrEqualTo(minSide * 0.45 + 0.5),
                reason:
                    'Frame $i: displacement must stay within 45% of live $size',
              );
              expect(
                warp.optics.contentBevel,
                lessThanOrEqualTo(minSide * 0.5 + 0.5),
                reason: 'Frame $i: bevel must stay within 50% of live $size',
              );
            }
          }
        }
        expect(sawActiveWarp, isTrue);

        await tester.pumpAndSettle();
        expect(
          tester.widget<LensContentWarp>(find.byType(LensContentWarp)).lift,
          equals(0.0),
        );
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );
  });
}

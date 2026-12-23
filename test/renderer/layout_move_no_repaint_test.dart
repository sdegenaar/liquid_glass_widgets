// ignore_for_file: invalid_use_of_protected_member
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/shader_image_filter.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_backdrop_group_boundary.dart';

// Glass that layout only moves is drawn at its new place in the same frame by
// RenderLiquidGlassLayer.updateAtComposite. Everything the glass is made of
// moved along with it, so nothing else is owed: no further frame, and no new
// geometry matte. These pin that down, and that a shape or a group that really
// moved relative to its layer still gets its matte rebuilt.
//
// The glass needs ImageFilter.shader, which flutter_tester only has under
// Impeller:
//
//   flutter test --enable-impeller test/renderer/layout_move_no_repaint_test.dart
void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  Future<void> initialize(WidgetTester tester) => tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );

  RenderLiquidGlassLayer glassLayerIn(WidgetTester tester, Finder from) {
    final found = <RenderLiquidGlassLayer>[];
    void visit(RenderObject node) {
      if (node is RenderLiquidGlassLayer) found.add(node);
      node.visitChildren(visit);
    }

    visit(tester.renderObject(from));
    expect(found, hasLength(1));
    return found.single;
  }

  Widget moving(ValueNotifier<Offset> position, Widget child) =>
      ValueListenableBuilder<Offset>(
        valueListenable: position,
        // Built once, so moving it only re-lays out the Positioned.
        child: child,
        builder: (context, value, child) => Stack(
          children: [
            Positioned(left: value.dx, top: value.dy, child: child!),
          ],
        ),
      );

  Widget host(Widget child) => LiquidGlassWidgets.wrap(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: child,
        ),
      );

  const shape = LiquidRoundedSuperellipse(borderRadius: 24);

  for (final (label, settings) in [
    ('interleaved frost', LiquidGlassSettings.ios27Dark),
    (
      'full-opacity frost',
      LiquidGlassSettings.ios27Dark.copyWith(frostOpacity: 1.0),
    ),
    ('no frost', const LiquidGlassSettings(blur: 8)),
  ]) {
    testWidgets(
        'glass that layout only moves schedules no frame and keeps its matte '
        '($label)',
        skip: skip, (tester) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await initialize(tester);
      final position = ValueNotifier(const Offset(20, 21));
      addTearDown(position.dispose);
      await tester.pumpWidget(host(moving(
        position,
        GlassContainer(
          useOwnLayer: true,
          quality: GlassQuality.premium,
          settings: settings,
          width: 120,
          height: 48,
          shape: shape,
        ),
      )));
      await tester.pumpAndSettle();
      final layer = glassLayerIn(tester, find.byType(GlassContainer));
      final matte = layer.geometryImage;
      expect(matte, isNotNull);

      // Odd physical rows down, so the frost rows change phase too.
      position.value = const Offset(57, 22);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse,
          reason: 'a move the layer follows at composite owes no repaint');
      await tester.pump();
      expect(identical(layer.geometryImage, matte), isTrue,
          reason: 'the matte is in local space and did not change');
      if (settings.frost > 0) {
        if (settings.frostOpacity >= 1.0) {
          expect(layer.debugFrostActive, isTrue);
          expect(layer.debugFrostRowsBuilds, 0,
              reason: 'full-opacity frost bypasses FrostRows stripe building');
        } else {
          expect(layer.debugFrostRowsBuilds, 1,
              reason: 'moving must not rebuild the frost-row base path');
        }
        expect(layer.debugFrostRowsShifts, 0,
            reason: 'phase shift uses OffsetLayer, never Path.shift()');
      }
    });
  }

  testWidgets(
      'transitioning between full-opacity frost and interleaved frost rows '
      'preserves clean layer ownership on Impeller',
      skip: skip, (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await initialize(tester);
    final frostOpacity = ValueNotifier<double>(1.0);
    addTearDown(frostOpacity.dispose);
    await tester.pumpWidget(
      host(
        Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder<double>(
            valueListenable: frostOpacity,
            builder: (_, opacity, __) => GlassContainer(
              useOwnLayer: true,
              quality: GlassQuality.premium,
              settings: LiquidGlassSettings.ios27Dark.copyWith(
                frostOpacity: opacity,
              ),
              width: 120,
              height: 48,
              shape: shape,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final layer = glassLayerIn(tester, find.byType(GlassContainer));
    expect(layer.debugFrostActive, isTrue);
    expect(layer.debugFrostRowsBuilds, 0);

    // Switch to interleaved frost rows (< 1.0).
    frostOpacity.value = 0.65;
    await tester.pumpAndSettle();
    expect(layer.debugFrostActive, isTrue);
    expect(layer.debugFrostRowsBuilds, 1);

    // Switch back to full-opacity frost (1.0).
    frostOpacity.value = 1.0;
    await tester.pumpAndSettle();
    expect(layer.debugFrostActive, isTrue);
    expect(layer.debugFrostRowsBuilds, 1);
  });

  for (final boundaryBetween in [false, true]) {
    final suffix = boundaryBetween ? ' across a RepaintBoundary' : '';

    testWidgets(
        'a group that moved within its layer still rebuilds the matte$suffix',
        skip: skip, (tester) async {
      await initialize(tester);
      final position = ValueNotifier(const Offset(20, 21));
      addTearDown(position.dispose);
      Widget moved = moving(
        position,
        const LiquidGlass(
          shape: shape,
          child: SizedBox(width: 120, height: 48),
        ),
      );
      if (boundaryBetween) moved = RepaintBoundary(child: moved);
      await tester.pumpWidget(host(LiquidGlassLayer(
        settings: const LiquidGlassSettings(blur: 8),
        // A plain LiquidGlass is a group of its own, so the whole group moves.
        child: moved,
      )));
      await tester.pumpAndSettle();
      final layer = glassLayerIn(tester, find.byType(LiquidGlassLayer));
      final matte = layer.geometryImage;
      expect(matte, isNotNull);

      position.value = const Offset(57, 22);
      await tester.pump();
      if (!boundaryBetween) {
        expect(identical(layer.geometryImage, matte), isFalse,
            reason: 'rebuilt in the same frame when the layer paints');
        expect(tester.binding.hasScheduledFrame, isFalse,
            reason: 'no second frame needed once the matte is already current');
      } else {
        await tester.pump();
        expect(identical(layer.geometryImage, matte), isFalse,
            reason: 'wakes the enclosing glass layer across a RepaintBoundary');
      }
    });

    testWidgets(
        'a shape that moved within its group still rebuilds the matte$suffix',
        skip: skip, (tester) async {
      await initialize(tester);
      final position = ValueNotifier(const Offset(20, 21));
      addTearDown(position.dispose);
      Widget moved = moving(
        position,
        const LiquidGlass.grouped(
          shape: shape,
          child: SizedBox(width: 120, height: 48),
        ),
      );
      if (boundaryBetween) moved = RepaintBoundary(child: moved);
      await tester.pumpWidget(host(LiquidGlassLayer(
        settings: const LiquidGlassSettings(blur: 8),
        child: LiquidGlassBlendGroup(
          // Only the shape moves; the group stays where it is.
          child: moved,
        ),
      )));
      await tester.pumpAndSettle();
      final layer = glassLayerIn(tester, find.byType(LiquidGlassLayer));
      final matte = layer.geometryImage;
      expect(matte, isNotNull);

      position.value = const Offset(57, 22);
      await tester.pump();
      if (!boundaryBetween) {
        expect(identical(layer.geometryImage, matte), isFalse,
            reason: 'rebuilt in the same frame when the layer paints');
        expect(tester.binding.hasScheduledFrame, isFalse,
            reason: 'no second frame needed once the matte is already current');
      } else {
        await tester.pump();
        expect(identical(layer.geometryImage, matte), isFalse,
            reason: 'wakes the enclosing glass layer across a RepaintBoundary');
      }
    });
  }

  testWidgets(
      'moving hoisted surfaces in GlassBackdropGroup.hoisted sync Pass 1 '
      'before scene build with zero scheduled post-frame repaints',
      skip: skip, (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await initialize(tester);
    final dy = ValueNotifier<double>(0);
    addTearDown(dy.dispose);

    await tester.pumpWidget(
      host(
        GlassBackdropGroup.hoisted(
          backdrop: const ColoredBox(color: Color(0xFF202028)),
          overlay: ValueListenableBuilder<double>(
            valueListenable: dy,
            builder: (context, offset, child) => Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 40 + offset,
                  child: const GlassContainer(
                    key: ValueKey('hoist_card_a'),
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    settings: LiquidGlassSettings.ios27Dark,
                    width: 200,
                    height: 52,
                    shape: shape,
                  ),
                ),
                Positioned(
                  left: 20,
                  top: 140 + offset,
                  child: const GlassContainer(
                    key: ValueKey('hoist_card_b'),
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    settings: LiquidGlassSettings.ios27Dark,
                    width: 200,
                    height: 52,
                    shape: shape,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final layerA =
        glassLayerIn(tester, find.byKey(const ValueKey('hoist_card_a')));
    final layerB =
        glassLayerIn(tester, find.byKey(const ValueKey('hoist_card_b')));
    expect(layerA.debugIsHoisted, isTrue);
    expect(layerB.debugIsHoisted, isTrue);
    final matteA = layerA.geometryImage;
    final matteB = layerB.geometryImage;

    // Move both hoisted surfaces together by an odd physical-pixel amount
    // (13.33 logical pt = 40 px; 13.67 pt = 41 px -> frost row phase flips).
    dy.value = 13.67;
    await tester.pump();
    expect(
      tester.binding.hasScheduledFrame,
      isFalse,
      reason: 'moving hoisted surfaces must synchronize Pass 1 + Pass 2 at '
          'composite without falling back to a post-frame repaint',
    );
    expect(identical(layerA.geometryImage, matteA), isTrue);
    expect(identical(layerB.geometryImage, matteB), isTrue);
    expect(layerA.debugFrostRowsBuilds, 1);
    expect(layerA.debugFrostRowsShifts, 0);
  });

  testWidgets(
      'scrolling hoisted ListView prunes off-screen cacheExtent Pass-1 layers '
      'and re-attaches them smoothly on return',
      skip: skip, (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await initialize(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      host(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            height: 260,
            child: GlassBackdropGroup.hoisted(
              backdrop: const ColoredBox(color: Color(0xFF181820)),
              overlay: Positioned.fill(
                child: ListView.builder(
                  controller: controller,
                  cacheExtent: 300,
                  itemCount: 30,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassContainer(
                      key: ValueKey('list_card_$index'),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: LiquidGlassSettings.ios27Dark,
                      width: 280,
                      height: 60,
                      shape: shape,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary = tester.renderObject<RenderGlassBackdropGroupBoundary>(
      find.byType(GlassBackdropGroupBoundary),
    );
    final initialHoisted = boundary.hoistedCount;
    // Viewport is 260 pt tall with 72 pt pitch (~4 visible cards).
    expect(initialHoisted, inInclusiveRange(3, 5));

    // Scroll down 200 pt so early cards enter leading cacheExtent while new
    // cards enter the viewport. Card 0 stays mounted in cacheExtent, yet
    // active hoisted count stays bounded to visible cards (zero stale ghosts).
    controller.jumpTo(200);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('list_card_0'), skipOffstage: false),
      findsOneWidget,
    );
    expect(boundary.hoistedCount, inInclusiveRange(3, 5));

    // Scroll back to 0: initial cards resume cleanly.
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(boundary.hoistedCount, inInclusiveRange(3, 5));
  });

  testWidgets(
      'far off-screen glass cards in SingleChildScrollView skip toImageSync '
      'matte allocation until scrolled into the pre-warm band',
      skip: skip, (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await initialize(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      host(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            height: 300,
            child: SingleChildScrollView(
              controller: controller,
              child: Column(
                children: [
                  for (var i = 0; i < 15; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: GlassContainer(
                        key: ValueKey('scsv_card_$i'),
                        useOwnLayer: true,
                        quality: GlassQuality.premium,
                        settings: LiquidGlassSettings.ios27Dark,
                        width: 280,
                        height: 80,
                        shape: shape,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Card 0 (y=0..80) is visible -> matte built.
    final card0 =
        glassLayerIn(tester, find.byKey(const ValueKey('scsv_card_0')));
    expect(card0.geometryImage, isNotNull);

    // Card 12 (y=1200..1280) is >900 pt outside the 300 pt viewport -> culled!
    final card12 = glassLayerIn(
      tester,
      find.byKey(const ValueKey('scsv_card_12'), skipOffstage: false),
    );
    expect(card12.geometryImage, isNull);

    // Scroll card 12 into view -> pre-warms and builds its matte cleanly.
    controller.jumpTo(1050);
    await tester.pumpAndSettle();
    expect(card12.geometryImage, isNotNull);
  });

  testWidgets(
      'culled off-screen glass card builds matte when viewport expands without '
      'changing the card transform (e.g. keyboard dismissal)',
      skip: skip, (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await initialize(tester);

    final viewportHeight = ValueNotifier<double>(200);
    addTearDown(viewportHeight.dispose);

    // Keep the scroll child constant across viewport resizes so card 5's
    // RepaintBoundary is not rebuilt and its screen transform stays at y=500.
    final scrollChild = Column(
      children: [
        for (var i = 0; i < 8; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: GlassContainer(
              key: ValueKey('resize_card_$i'),
              useOwnLayer: true,
              quality: GlassQuality.premium,
              settings: LiquidGlassSettings.ios27Dark,
              width: 280,
              height: 80,
              shape: shape,
            ),
          ),
      ],
    );

    await tester.pumpWidget(
      host(
        Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder<double>(
            valueListenable: viewportHeight,
            child: SingleChildScrollView(child: scrollChild),
            builder: (_, height, child) => SizedBox(
              width: 320,
              height: height,
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Card 5 sits at y=500..580, far outside the 200 pt viewport -> culled.
    final card5 = glassLayerIn(
      tester,
      find.byKey(const ValueKey('resize_card_5'), skipOffstage: false),
    );
    expect(card5.geometryImage, isNull);
    final beforeTransform = card5.getTransformTo(null);

    // Expand the viewport to 650 pt (like dismissing a keyboard): card 5's
    // screen transform does not change, yet it must uncull and paint its matte.
    viewportHeight.value = 650;
    await tester.pump();
    await tester.pump();

    expect(card5.getTransformTo(null), equals(beforeTransform));
    expect(card5.geometryImage, isNotNull);
  });

  testWidgets(
      'light-mode single-shape glass cards use zero-VRAM analytical RRect '
      'shadows while asymmetric shapes fall back to geometry-matte shadows',
      skip: skip, (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await initialize(tester);

    await tester.pumpWidget(
      host(
        Align(
          alignment: Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassContainer(
                key: const ValueKey('light_uniform_card'),
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: LiquidGlassSettings.ios27Light,
                width: 240,
                height: 84,
                shape: const LiquidRoundedSuperellipse(borderRadius: 20),
              ),
              const SizedBox(height: 16),
              GlassContainer.card(
                key: const ValueKey('light_default_shadow_card'),
                useOwnLayer: true,
                quality: GlassQuality.premium,
                // Exercises GlassShadow.defaults (including 2 pt contact shadow).
                settings: const LiquidGlassSettings(frost: 8),
                width: 240,
                height: 84,
              ),
              const SizedBox(height: 16),
              GlassContainer(
                key: const ValueKey('light_asymmetric_sheet'),
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: LiquidGlassSettings.ios27Light,
                width: 240,
                height: 84,
                shape: const LiquidVerticalRoundedSuperellipse(
                  topRadius: 28,
                  bottomRadius: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final uniformLayer = glassLayerIn(
      tester,
      find.byKey(const ValueKey('light_uniform_card')),
    );
    expect(uniformLayer.debugLastShadowWasAnalytical, isTrue);
    expect(uniformLayer.debugBakedShadow, isNull);

    final defaultShadowCard = glassLayerIn(
      tester,
      find.byKey(const ValueKey('light_default_shadow_card')),
    );
    expect(defaultShadowCard.debugLastShadowWasAnalytical, isTrue);
    expect(defaultShadowCard.debugBakedShadow, isNull);

    final asymmetricLayer = glassLayerIn(
      tester,
      find.byKey(const ValueKey('light_asymmetric_sheet')),
    );
    expect(asymmetricLayer.debugLastShadowWasAnalytical, isFalse);
  });

  testWidgets(
      'createShaderImageFilter probes Flutter 3.50+ FilterQuality.low and '
      'falls back cleanly when unavailable',
      skip: skip, (tester) async {
    await initialize(tester);
    await tester.pumpWidget(
      host(
        Align(
          alignment: Alignment.topLeft,
          child: GlassContainer(
            key: const ValueKey('hw_bilinear_card'),
            useOwnLayer: true,
            quality: GlassQuality.premium,
            settings: LiquidGlassSettings.ios27Dark,
            width: 160,
            height: 60,
            shape: shape,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final layer =
        glassLayerIn(tester, find.byKey(const ValueKey('hw_bilinear_card')));
    final shader = layer.renderShader!;

    // On Flutter >=3.50.0, probing detects filterQuality support and creates a
    // FilterQuality.low ImageFilter; on older SDKs it safely returns false.
    final supported = probeShaderFilterQuality(shader);
    expect(supportsShaderFilterQuality, supported);
    final filter = createShaderImageFilter(
      shader,
      filterQuality: ui.FilterQuality.low,
    );
    if (supported) {
      expect(filter.toString(), contains('FilterQuality.low'));
    } else {
      expect(filter.toString(), isNot(contains('FilterQuality.low')));
    }

    // Simulated Flutter 3.41-3.49 fallback keeps FilterQuality.none cleanly.
    addTearDown(() => debugOverrideShaderFilterQuality(null));
    debugOverrideShaderFilterQuality(false);
    expect(probeShaderFilterQuality(shader), isFalse);
    final fallback = createShaderImageFilter(
      shader,
      filterQuality: ui.FilterQuality.low,
    );
    expect(fallback.toString(), contains('FilterQuality.none'));
  });
}

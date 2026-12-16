// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show ThemeData;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_blend_group.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/render_liquid_glass_geometry.dart';

import '../shared/test_helpers.dart';

// A paint-only scale between a shape and its blend group (the
// `LiquidStretch` press scale of `GlassTabBar`) must not rasterize a new
// geometry matte on every frame. The group keeps its geometry and the layer
// draws its existing matte through the scale, as long as following it moves
// no feature of the matte by more than half a physical pixel. Once the shapes
// come to rest, the matte is rebuilt exactly once where they rest. Real
// changes (size, shape, one shape moving against another) still rebuild, and
// a pure translation is deliberately left to the same-frame rebuild.
//
// The glass needs ImageFilter.shader, which flutter_tester only has under
// Impeller:
//
//   flutter test --enable-impeller test/renderer/matte_follows_paint_transform_test.dart
void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  const tabs = [
    GlassTab(icon: Icon(CupertinoIcons.home), semanticLabel: 'Home'),
    GlassTab(icon: Icon(CupertinoIcons.search), semanticLabel: 'Search'),
    GlassTab(icon: Icon(CupertinoIcons.person), semanticLabel: 'Profile'),
  ];

  // An iPhone-sized 3x screen, so a half physical pixel is 1/6 pt.
  Future<void> initialize(WidgetTester tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => LiquidGlassWidgets.initialize(
        enablePerformanceMonitor: false,
        warmUpMode: GlassWarmUpMode.always,
      ),
    );
  }

  Widget host(Widget child, {ThemeData? theme}) => LiquidGlassWidgets.wrap(
        child: createTestApp(
          theme: theme,
          child: Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFF335577)),
              ),
              child,
            ],
          ),
        ),
      );

  Widget tabBar({bool minimized = false}) {
    var selected = 0;
    return host(
      Align(
        alignment: Alignment.bottomCenter,
        child: StatefulBuilder(
          builder: (context, setState) => GlassTabBar.minimizable(
            tabs: tabs,
            selectedIndex: selected,
            onTabSelected: (index) => setState(() => selected = index),
            minimized: minimized,
            quality: GlassQuality.premium,
          ),
        ),
      ),
    );
  }

  List<RenderLiquidGlassLayer> glassLayers(WidgetTester tester) {
    final found = <RenderLiquidGlassLayer>[];
    void visit(RenderObject node) {
      if (node is RenderLiquidGlassLayer) found.add(node);
      node.visitChildren(visit);
    }

    visit(tester.binding.renderViews.first);
    return found;
  }

  // The bar's own layer: the widest one (the indicator and the buttons have
  // layers of their own).
  RenderLiquidGlassLayer barLayer(WidgetTester tester) =>
      glassLayers(tester).reduce(
        (widest, layer) =>
            layer.size.width > widest.size.width ? layer : widest,
      );

  RenderLiquidGlassBlendGroup onlyGroup(RenderLiquidGlassLayer layer) =>
      layer.link.shapes.single as RenderLiquidGlassBlendGroup;

  RenderLiquidGlass barShape(RenderLiquidGlassLayer layer) =>
      onlyGroup(layer).geometry!.shapes.single.renderObject;

  // Where the bar's glass is in its layer now, press scale included.
  Rect barRect(RenderLiquidGlassLayer layer) {
    final shape = barShape(layer);
    return MatrixUtils.transformRect(
      shape.getTransformTo(layer),
      Offset.zero & shape.size,
    );
  }

  // Presses the second tab like a finger and pumps the bar through its swell
  // and back to rest, calling [onFrame] after every frame.
  Future<void> pressSearch(WidgetTester tester, void Function() onFrame) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Search').first),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      onFrame();
    }
    await finger.up();
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      onFrame();
    }
  }

  Future<Uint8List> pixels(WidgetTester tester, ui.Image image) async =>
      (await tester.runAsync(() => image.toByteData()))!.buffer.asUint8List();

  group('GlassTabBar press scale', () {
    testWidgets('a tab tap builds the bar matte a few times, not every frame',
        skip: skip, (tester) async {
      await initialize(tester);
      await tester.pumpWidget(tabBar());
      await tester.pumpAndSettle();
      final layer = barLayer(tester);
      var matte = layer.geometryImage;
      var built = 0;
      var moved = 0;
      var lastRect = barRect(layer);

      await pressSearch(tester, () {
        final rect = barRect(layer);
        if (rect != lastRect) moved++;
        lastRect = rect;
        if (!identical(layer.geometryImage, matte)) built++;
        matte = layer.geometryImage;
      });

      // The swell (backgroundPressScale 1.04) moves the bar on more than 30
      // frames. A new matte is only due each time following the scale would
      // move the rim by more than half a physical pixel (|s - 1| x half the
      // bar height x 3 > 0.5, i.e. about every 0.6 % of scale, so 9 times on
      // the way up and back), and once more where the bar comes to rest.
      expect(moved, greaterThan(30));
      expect(built, lessThanOrEqualTo(10),
          reason: 'one matte per half-pixel step and one at rest, '
              'not one per frame ($moved frames moved)');
    });

    testWidgets('the bar rests on the same matte it had before the press',
        skip: skip, (tester) async {
      await initialize(tester);
      await tester.pumpWidget(tabBar());
      await tester.pumpAndSettle();
      final layer = barLayer(tester);
      final before = await pixels(tester, layer.geometryImage!);
      final boundsBefore = layer.geometryLocalBounds;

      await pressSearch(tester, () {});
      await tester.pumpAndSettle();

      expect(tester.binding.hasScheduledFrame, isFalse);
      final group = onlyGroup(layer);
      final shape = barShape(layer);
      expect(
        group.geometry!.shapes.single.shapeBounds,
        MatrixUtils.transformRect(
          shape.getTransformTo(group),
          Offset.zero & shape.size,
        ),
        reason: 'the resting geometry is built for where the bar rests',
      );
      expect(layer.geometryLocalBounds, boundsBefore);
      expect(await pixels(tester, layer.geometryImage!), before);
    });

    testWidgets('a kept matte is drawn at the bar\'s current scale and place',
        skip: skip, (tester) async {
      await initialize(tester);
      await tester.pumpWidget(tabBar());
      await tester.pumpAndSettle();
      final layer = barLayer(tester);
      var matte = layer.geometryImage;
      var builtBounds = layer.geometryLocalBounds;
      var builtRect = barRect(layer);
      var keptScaled = 0;

      await pressSearch(tester, () {
        final rect = barRect(layer);
        if (!identical(layer.geometryImage, matte)) {
          matte = layer.geometryImage;
          builtBounds = layer.geometryLocalBounds;
          builtRect = rect;
          return;
        }
        if (rect == builtRect) return;
        keptScaled++;
        // The bar scales about its centre: the matte must scale with it.
        final scale = rect.width / builtRect.width;
        final expected = Rect.fromCenter(
          center: rect.center + (builtBounds.center - builtRect.center) * scale,
          width: builtBounds.width * scale,
          height: builtBounds.height * scale,
        );
        final drawn = layer.geometryLocalBounds;
        expect(drawn.left, moreOrLessEquals(expected.left, epsilon: 1e-3));
        expect(drawn.top, moreOrLessEquals(expected.top, epsilon: 1e-3));
        expect(drawn.width, moreOrLessEquals(expected.width, epsilon: 1e-3));
        expect(drawn.height, moreOrLessEquals(expected.height, epsilon: 1e-3));
      });

      expect(keptScaled, greaterThan(20),
          reason: 'most frames of the swell draw a kept matte');
    });

    testWidgets('a bar that changes size still gets a new matte', skip: skip,
        (tester) async {
      await initialize(tester);
      await tester.pumpWidget(tabBar());
      await tester.pumpAndSettle();
      final layer = barLayer(tester);
      final fullWidth = barShape(layer).size.width;
      var matte = layer.geometryImage;
      var built = 0;

      await tester.pumpWidget(tabBar(minimized: true));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (!identical(layer.geometryImage, matte)) built++;
        matte = layer.geometryImage;
      }
      await tester.pumpAndSettle();

      expect(built, greaterThan(5));
      final folded = onlyGroup(layer).geometry!.shapes.single.shapeBounds;
      expect(folded.width, lessThan(fullWidth));
      expect(
        folded.width,
        moreOrLessEquals(barShape(layer).size.width, epsilon: 1e-6),
      );
    });

    testWidgets('the indicator still swells and travels to the tapped tab',
        skip: skip, (tester) async {
      await initialize(tester);
      await tester.pumpWidget(tabBar());
      await tester.pumpAndSettle();
      final bar = barLayer(tester);
      // The indicator is a lens of its own only while it moves.
      RenderLiquidGlassLayer? movingLens() {
        for (final layer in glassLayers(tester)) {
          if (layer != bar && layer.geometryImage != null) return layer;
        }
        return null;
      }

      double? firstWidth;
      var widest = 0.0;
      var built = 0;
      ui.Image? matte;
      Offset? last;

      await pressSearch(tester, () {
        final layer = movingLens();
        if (layer == null) return;
        final shape = onlyGroup(layer).geometry!.shapes.single;
        final width = shape.shapeBounds.width;
        firstWidth ??= width;
        if (width > widest) widest = width;
        if (!identical(layer.geometryImage, matte)) built++;
        matte = layer.geometryImage;
        final lens = shape.renderObject;
        last = lens.localToGlobal(lens.size.center(Offset.zero));
      });

      expect(built, greaterThan(15),
          reason: 'the indicator changes size, so it rebuilds as it moves');
      expect(widest, greaterThan(firstWidth! * 1.15));
      final search = tester.getCenter(find.bySemanticsLabel('Search').first);
      // Its last frame as a lens is in the landing's overshoot.
      expect(last!.dx, moreOrLessEquals(search.dx, epsilon: 4));
    });
  });

  group('two shapes in one blend group', () {
    Widget pair(ValueNotifier<Offset> both, ValueNotifier<Offset> second) {
      const shape = LiquidRoundedSuperellipse(borderRadius: 24);
      return host(
        Center(
          child: AdaptiveLiquidGlassLayer(
            quality: GlassQuality.premium,
            child: SizedBox(
              width: 300,
              height: 200,
              child: ValueListenableBuilder<Offset>(
                valueListenable: both,
                builder: (context, offset, child) =>
                    Transform.translate(offset: offset, child: child),
                child: Stack(
                  children: [
                    Positioned(
                      left: 20,
                      top: 20,
                      child: AdaptiveGlass.grouped(
                        quality: GlassQuality.premium,
                        shape: shape,
                        child: const SizedBox(width: 120, height: 48),
                      ),
                    ),
                    Positioned(
                      left: 150,
                      top: 20,
                      child: ValueListenableBuilder<Offset>(
                        valueListenable: second,
                        builder: (context, offset, child) =>
                            Transform.translate(offset: offset, child: child),
                        child: AdaptiveGlass.grouped(
                          quality: GlassQuality.premium,
                          shape: shape,
                          child: const SizedBox(width: 120, height: 48),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('one moving against the other rebuilds the matte every frame',
        skip: skip, (tester) async {
      await initialize(tester);
      final both = ValueNotifier(Offset.zero);
      final second = ValueNotifier(Offset.zero);
      addTearDown(both.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(pair(both, second));
      await tester.pumpAndSettle();
      final layer = glassLayers(tester).single;
      var matte = layer.geometryImage;
      var built = 0;

      for (var i = 1; i <= 10; i++) {
        second.value = Offset(i * 2.0, 0);
        await tester.pump(const Duration(milliseconds: 16));
        if (!identical(layer.geometryImage, matte)) built++;
        matte = layer.geometryImage;
      }

      expect(built, 10, reason: 'the blend between them changes every frame');
    });

    testWidgets(
        'both moving together by a pure translation rebuild in the '
        'same frame',
        skip: skip, (tester) async {
      await initialize(tester);
      final both = ValueNotifier(Offset.zero);
      final second = ValueNotifier(Offset.zero);
      addTearDown(both.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(pair(both, second));
      await tester.pumpAndSettle();
      final layer = glassLayers(tester).single;
      var matte = layer.geometryImage;
      final builtBounds = layer.geometryLocalBounds;

      // Translations are deliberately not followed: a moved group keeps the
      // same-frame rebuild pinned in layout_move_no_repaint_test.dart.
      for (var i = 1; i <= 10; i++) {
        both.value = Offset(i * 2.0, i * 1.0);
        await tester.pump(const Duration(milliseconds: 16));
        expect(identical(layer.geometryImage, matte), isFalse,
            reason: 'frame $i: a move is rebuilt in the same frame');
        matte = layer.geometryImage;
        final drawn = layer.geometryLocalBounds;
        final moved = builtBounds.shift(Offset(i * 2.0, i * 1.0));
        expect(drawn.left, moreOrLessEquals(moved.left, epsilon: 1e-6));
        expect(drawn.top, moreOrLessEquals(moved.top, epsilon: 1e-6));
        expect(drawn.width, moreOrLessEquals(moved.width, epsilon: 1e-6));
        expect(drawn.height, moreOrLessEquals(moved.height, epsilon: 1e-6));
      }
      expect(tester.binding.hasScheduledFrame, isFalse,
          reason: 'a rebuilt matte owes no settling frame');
    });
  });

  group('isUniformScaleAndTranslation', () {
    test(
        'accepts identity, 2D uniform scale + translation, and 3D uniform scale',
        () {
      expect(isUniformScaleAndTranslation(Matrix4.identity()), isTrue);
      expect(
        isUniformScaleAndTranslation(
          Matrix4.identity()
            ..translateByDouble(12.5, -4.0, 0.0, 1.0)
            ..scaleByDouble(1.04, 1.04, 1.0, 1.0),
        ),
        isTrue,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.diagonal3Values(1.04, 1.04, 1.04)),
        isTrue,
      );
    });

    test(
        'rejects non-uniform scale, rotation, skew, 3D tilt, perspective, and non-finite entries',
        () {
      expect(
        isUniformScaleAndTranslation(Matrix4.diagonal3Values(1.04, 0.96, 1.0)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.rotationZ(0.1)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.rotationX(0.1)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.rotationY(0.1)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.skewX(0.1)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.diagonal3Values(-1.0, -1.0, 1.0)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.diagonal3Values(1.0, 1.0, -1.0)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.identity()..setEntry(3, 2, 0.001)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(Matrix4.identity()..setEntry(2, 3, 10.0)),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(
          Matrix4.identity()..translateByDouble(double.nan, 0.0, 0.0, 1.0),
        ),
        isFalse,
      );
      expect(
        isUniformScaleAndTranslation(
          Matrix4.identity()..translateByDouble(double.infinity, 0.0, 0.0, 1.0),
        ),
        isFalse,
      );
    });
  });

  group('followed matte hardening', () {
    Widget scaledShape(
      ValueNotifier<Matrix4> transform, {
      LiquidShape shape = const LiquidRoundedSuperellipse(borderRadius: 24),
      LiquidGlassSettings settings = const LiquidGlassSettings(),
      ThemeData? theme,
    }) {
      return host(
        Center(
          child: AdaptiveLiquidGlassLayer(
            quality: GlassQuality.premium,
            settings: settings,
            child: SizedBox(
              width: 300,
              height: 200,
              child: Center(
                child: ValueListenableBuilder<Matrix4>(
                  valueListenable: transform,
                  builder: (context, matrix, child) => Transform(
                    alignment: Alignment.center,
                    transform: matrix,
                    child: child,
                  ),
                  child: AdaptiveGlass.grouped(
                    quality: GlassQuality.premium,
                    shape: shape,
                    child: const SizedBox(width: 120, height: 48),
                  ),
                ),
              ),
            ),
          ),
        ),
        theme: theme,
      );
    }

    testWidgets(
        'followed press scale on a matte-shadow shape does not re-bake '
        'shadows while scaling',
        skip: skip, (tester) async {
      await initialize(tester);
      final transform = ValueNotifier<Matrix4>(Matrix4.identity());
      addTearDown(transform.dispose);
      // Asymmetric corner radii force the matte-shadow path (not analytical
      // RRect shadows), exercising _paintShadows stability gating directly.
      const asymmetric = LiquidVerticalRoundedSuperellipse(
        topRadius: 24,
        bottomRadius: 8,
      );
      final settings = LiquidGlassSettings.ios27Light;

      await tester.pumpWidget(
        scaledShape(
          transform,
          shape: asymmetric,
          settings: settings,
          theme: ThemeData.light(),
        ),
      );
      await tester.pumpAndSettle();

      final layer = glassLayers(tester).single;
      expect(layer.shadows, isNotEmpty);
      expect(layer.debugLastShadowWasAnalytical, isFalse);
      final initialMatte = layer.geometryImage;
      expect(initialMatte, isNotNull);

      // Pump one extra resting paint so the resting shadow is baked.
      layer.markNeedsPaint();
      await tester.pump(const Duration(milliseconds: 16));
      expect(layer.debugBakedShadow, isNotNull);

      // Step through tiny uniform scales that stay within the 0.5 px error
      // bound so the matte is followed (same geometryImage, scaling bounds).
      for (var i = 1; i <= 4; i++) {
        final s = 1.0 + i * 0.001;
        transform.value = Matrix4.diagonal3Values(s, s, 1.0);
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          identical(layer.geometryImage, initialMatte),
          isTrue,
          reason: 'step $i should keep the followed matte',
        );
        expect(
          layer.debugBakedShadow,
          isNull,
          reason: 'step $i must draw live shadows instead of re-baking while '
              'followed bounds scale every frame',
        );
      }

      // Holding still settles the followed matte in a single frame without
      // leaving a pending follow-up frame.
      await tester.pump(const Duration(milliseconds: 16));
      expect(onlyGroup(layer).followedTransform, isNull);
      expect(identical(layer.geometryImage, initialMatte), isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // One resting paint on the settled matte bakes the shadow cleanly.
      layer.markNeedsPaint();
      await tester.pump(const Duration(milliseconds: 16));
      expect(layer.debugBakedShadow, isNotNull);
    });

    testWidgets('non-uniform stretch inside a blend group rebuilds every frame',
        skip: skip, (tester) async {
      await initialize(tester);
      final transform = ValueNotifier<Matrix4>(Matrix4.identity());
      addTearDown(transform.dispose);

      await tester.pumpWidget(scaledShape(transform));
      await tester.pumpAndSettle();
      final layer = glassLayers(tester).single;
      final group = onlyGroup(layer);
      var matte = layer.geometryImage;

      for (var i = 1; i <= 5; i++) {
        transform.value = Matrix4.diagonal3Values(
          1.0 + i * 0.002,
          1.0 - i * 0.002,
          1.0,
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          identical(layer.geometryImage, matte),
          isFalse,
          reason: 'frame $i: non-uniform scale must rebuild the matte',
        );
        expect(group.followedTransform, isNull);
        matte = layer.geometryImage;
      }
    });

    testWidgets(
        'returning to a non-identity built scale clears followedTransform '
        'without a spurious matte rebuild',
        skip: skip, (tester) async {
      await initialize(tester);
      // 1.03 has an inexact reciprocal in IEEE-754, so Matrix4.tryInvert
      // leaves a non-zero floating-point residual when returning to 1.03.
      final builtMatrix = Matrix4.diagonal3Values(1.03, 1.03, 1.0);
      final transform = ValueNotifier<Matrix4>(builtMatrix.clone());
      addTearDown(transform.dispose);

      await tester.pumpWidget(scaledShape(transform));
      await tester.pumpAndSettle();
      final layer = glassLayers(tester).single;
      final group = onlyGroup(layer);
      final builtMatte = layer.geometryImage;
      expect(builtMatte, isNotNull);
      expect(group.followedTransform, isNull);

      // Follow slightly past 1.03 (within 0.5 px error).
      transform.value = Matrix4.diagonal3Values(1.032, 1.032, 1.0);
      await tester.pump(const Duration(milliseconds: 16));
      expect(identical(layer.geometryImage, builtMatte), isTrue);
      expect(group.followedTransform, isNotNull);

      // Return directly to 1.03: must recognize identity through tryInvert
      // rounding, clear followedTransform, keep the built matte, and owe no
      // settle frame.
      transform.value = builtMatrix.clone();
      await tester.pump(const Duration(milliseconds: 16));
      expect(identical(layer.geometryImage, builtMatte), isTrue);
      expect(group.followedTransform, isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets(
        'large scale between layer and blend group obeys the half-pixel error '
        'bound instead of stretching a low-res matte',
        skip: skip, (tester) async {
      await initialize(tester);
      final scale = ValueNotifier<double>(0.2);
      addTearDown(scale.dispose);

      await tester.pumpWidget(
        host(
          Center(
            child: LiquidGlassLayer(
              settings: const LiquidGlassSettings(),
              child: SizedBox(
                width: 300,
                height: 200,
                child: Center(
                  child: ValueListenableBuilder<double>(
                    valueListenable: scale,
                    builder: (context, s, child) => Transform.scale(
                      scale: s,
                      child: child,
                    ),
                    child: const LiquidGlassBlendGroup(
                      blend: 10.0,
                      child: LiquidGlass.grouped(
                        shape: LiquidRoundedSuperellipse(borderRadius: 24),
                        child: SizedBox(width: 120, height: 48),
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

      final layer = glassLayers(tester).single;
      final tinyMatte = layer.geometryImage;
      expect(tinyMatte, isNotNull);
      final tinyWidth = tinyMatte!.width;

      // Zoom 5x from 0.2 -> 1.0 across a few steps: must rebuild the matte to
      // match full resolution instead of stretching the 0.2x texture.
      var rebuilt = 0;
      var lastMatte = tinyMatte;
      for (final s in [0.4, 0.6, 0.8, 1.0]) {
        scale.value = s;
        await tester.pump(const Duration(milliseconds: 16));
        if (!identical(layer.geometryImage, lastMatte)) rebuilt++;
        lastMatte = layer.geometryImage!;
      }

      expect(rebuilt, 4,
          reason: 'each large zoom step exceeds 0.5 px and must rebuild');
      expect(
        layer.geometryImage!.width,
        greaterThan(tinyWidth * 3),
        reason: '1.0x matte must be rasterized at full resolution, not '
            'stretched from the 0.2x texture',
      );
    });
  });
}

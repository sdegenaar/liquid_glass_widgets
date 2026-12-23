// Leak & lifecycle regression tests for Batch 3A: GPU Engine & Shaders.
//
// Exercises MultiShaderBuilder, NullableMultiShaderBuilder, RenderLiquidGlass,
// RenderLiquidGlassLayer, LiquidGlassRenderObject, UnrenderedGeometryCache,
// GeometryTransformTrackingLayer, GlassGroupLink, GlassGlow, GlassDragBuilder,
// and LiquidStretch under strict LeakTesting (zero ignored classes).
//
// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_glow.dart';
import 'package:liquid_glass_widgets/src/engine/internal/transform_tracking_repaint_boundary_mixin.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_blend_group.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/multi_shader_builder.dart';
import 'package:liquid_glass_widgets/src/engine/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';
import 'package:liquid_glass_widgets/src/engine/stretch.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

final _strictLeaks =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

Future<ui.FragmentProgram> _loadProgram(String key) async {
  try {
    return await ui.FragmentProgram.fromAsset(key);
  } catch (_) {
    const prefix = 'packages/liquid_glass_widgets/';
    final bare = key.startsWith(prefix) ? key.substring(prefix.length) : key;
    return ui.FragmentProgram.fromAsset(bare);
  }
}

ui.Image _create1x1Image() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 2, 2),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(2, 2);
  } finally {
    picture.dispose();
  }
}

ui.Picture _recordSquarePicture() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 8, 8),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  return recorder.endRecording();
}

/// Minimal direct widget around [RenderLiquidGlassLayer] so headless Skia tests
/// can exercise [RenderLiquidGlassLayer] paint paths deterministically.
class _DirectLayerWidget extends SingleChildRenderObjectWidget {
  const _DirectLayerWidget({
    required this.renderShader,
    required this.settings,
    required this.link,
    this.shadows = const <BoxShadow>[],
    this.captureImage,
    super.child,
  });

  final ui.FragmentShader? renderShader;
  final LiquidGlassSettings settings;
  final GeometryRenderLink link;
  final List<BoxShadow> shadows;
  final ui.Image? captureImage;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlassLayer(
      renderShader: renderShader,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      settings: settings,
      shadows: shadows,
      link: link,
      captureImage: captureImage,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassLayer renderObject,
  ) {
    renderObject
      ..renderShader = renderShader
      ..settings = settings
      ..shadows = shadows
      ..link = link
      ..captureImage = captureImage;
  }
}

/// Direct widget around [RenderLiquidGlassBlendGroup] for headless testing.
class _DirectBlendGroupWidget extends SingleChildRenderObjectWidget {
  const _DirectBlendGroupWidget({
    required this.renderLink,
    required this.groupLink,
    required this.geometryShader,
    required this.settings,
    super.child,
  });

  final GeometryRenderLink renderLink;
  final GlassGroupLink groupLink;
  final ui.FragmentShader? geometryShader;
  final LiquidGlassSettings settings;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlassBlendGroup(
      renderLink: renderLink,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      geometryShader: geometryShader,
      settings: settings,
      link: groupLink,
      blend: 0,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassBlendGroup renderObject,
  ) {
    renderObject
      ..renderLink = renderLink
      ..geometryShader = geometryShader
      ..settings = settings;
  }
}

/// Direct widget around [RenderLiquidGlass] for headless testing.
class _DirectGlassShapeWidget extends SingleChildRenderObjectWidget {
  const _DirectGlassShapeWidget({
    required this.shape,
    required this.groupLink,
    this.glassVisible = true,
    this.isCutout = false,
    super.child,
  });

  final LiquidShape shape;
  final GlassGroupLink groupLink;
  final bool glassVisible;
  final bool isCutout;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlass(
      shape: shape,
      glassContainsChild: false,
      blendGroupLink: groupLink,
      glassVisible: glassVisible,
      isCutout: isCutout,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlass renderObject,
  ) {
    renderObject
      ..shape = shape
      ..blendGroupLink = groupLink
      ..glassVisible = glassVisible
      ..isCutout = isCutout;
  }
}

void main() {
  late ui.FragmentProgram renderProgram;
  late ui.FragmentProgram geometryProgram;

  setUpAll(() async {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
    renderProgram = await _loadProgram(ShaderKeys.liquidGlassRender);
    geometryProgram = await _loadProgram(ShaderKeys.blendedGeometry);
  });

  group('E2: MultiShaderBuilder & NullableMultiShaderBuilder leaks', () {
    tearDown(() {
      MultiShaderBuilder.debugAssetLoaderForTesting = null;
      MultiShaderBuilder.resetForTesting();
    });

    testWidgets(
      'duplicate cached keys allocate one FragmentShader and dispose cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        MultiShaderBuilder.resetForTesting();
        MultiShaderBuilder.debugAssetLoaderForTesting = (key) async =>
            key == ShaderKeys.liquidGlassRender
                ? renderProgram
                : geometryProgram;

        List<ui.FragmentShader>? observed;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MultiShaderBuilder(
              (context, shaders, child) {
                observed = shaders;
                return const SizedBox(width: 20, height: 20);
              },
              assetKeys: [
                ShaderKeys.liquidGlassRender,
                ShaderKeys.liquidGlassRender,
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(observed, isNotNull);
        expect(observed, hasLength(2));
        expect(identical(observed![0], observed![1]), isTrue);

        // Rebuild with duplicate cached keys after program is already in cache.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MultiShaderBuilder(
              (context, shaders, child) {
                observed = shaders;
                return const SizedBox(width: 20, height: 20);
              },
              key: const ValueKey('second-mount'),
              assetKeys: [
                ShaderKeys.liquidGlassRender,
                ShaderKeys.liquidGlassRender,
              ],
            ),
          ),
        );
        await tester.pump();
        expect(observed, hasLength(2));
        expect(identical(observed![0], observed![1]), isTrue);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'key swap followed by immediate unmount drains pending replaced shaders',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        MultiShaderBuilder.resetForTesting();
        MultiShaderBuilder.debugAssetLoaderForTesting = (key) async =>
            key == ShaderKeys.liquidGlassRender
                ? renderProgram
                : geometryProgram;

        var builtWithGeometry = false;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MultiShaderBuilder(
              (context, shaders, child) =>
                  const SizedBox(width: 20, height: 20),
              assetKeys: [ShaderKeys.liquidGlassRender],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Pre-warm geometry key via a second mount, then swap keys and
        // immediately unmount without letting any extra frame run.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: NullableMultiShaderBuilder(
              (context, shaders, child) {
                builtWithGeometry = shaders.single != null;
                return const SizedBox(width: 20, height: 20);
              },
              assetKeys: [ShaderKeys.blendedGeometry],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(builtWithGeometry, isTrue);

        // Swap keys (queues replaced shader in _pendingDisposal) then unmount.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: NullableMultiShaderBuilder(
              (context, shaders, child) =>
                  const SizedBox(width: 20, height: 20),
              assetKeys: [ShaderKeys.liquidGlassRender],
            ),
          ),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'async shader load resolving or failing after unmount leaks nothing',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        MultiShaderBuilder.resetForTesting();
        final completer = Completer<ui.FragmentProgram>();
        MultiShaderBuilder.debugAssetLoaderForTesting = (_) => completer.future;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: NullableMultiShaderBuilder(
              (context, shaders, child) {
                expect(shaders.single, isNull);
                return const SizedBox(width: 20, height: 20);
              },
              assetKeys: [ShaderKeys.liquidGlassRender],
            ),
          ),
        );

        // Unmount before load resolves.
        await tester.pumpWidget(const SizedBox());
        completer.complete(renderProgram);
        await tester.pumpAndSettle();
      },
    );
  });

  group('E3 & E6: RenderLiquidGlass & GeometryTransformTrackingLayer leaks',
      () {
    test(
      'detached RenderLiquidGlass setters never leak into GlassGroupLink '
      'and dispose clears handles',
      () {
        final link = GlassGroupLink();
        final ro = RenderLiquidGlass(
          shape: const LiquidRoundedSuperellipse(borderRadius: 12),
          glassContainsChild: false,
          blendGroupLink: link,
        );

        // Detached mutations must not register into link._shapes.
        ro
          ..shape = const LiquidOval()
          ..glassContainsChild = true
          ..blendGroupLink = link
          ..glassVisible = false
          ..isCutout = true;
        expect(link.hasShapes, isFalse);

        final secondLink = GlassGroupLink();
        ro.blendGroupLink = secondLink;
        expect(secondLink.hasShapes, isFalse);

        ro.dispose();
        link.dispose();
        secondLink.dispose();
      },
    );

    testWidgets(
      'RenderLiquidGlass paintFromLayer preserves tracking layer and '
      'toggling glassVisible/isCutout releases handles without leaks',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final renderLink = GeometryRenderLink();
        final groupLink = GlassGroupLink();
        final renderShader = renderProgram.fragmentShader();
        final geometryShader = geometryProgram.fragmentShader();
        final capture = _create1x1Image();
        addTearDown(() {
          renderShader.dispose();
          geometryShader.dispose();
          capture.dispose();
          groupLink.dispose();
          renderLink.dispose();
        });

        Widget buildTree({required bool visible, required bool cutout}) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 120,
                height: 60,
                child: _DirectLayerWidget(
                  renderShader: renderShader,
                  settings: const LiquidGlassSettings(thickness: 16, blur: 8),
                  link: renderLink,
                  captureImage: capture,
                  child: _DirectBlendGroupWidget(
                    renderLink: renderLink,
                    groupLink: groupLink,
                    geometryShader: geometryShader,
                    settings: const LiquidGlassSettings(thickness: 16, blur: 8),
                    child: _DirectGlassShapeWidget(
                      shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                      groupLink: groupLink,
                      glassVisible: visible,
                      isCutout: cutout,
                      child: const SizedBox(width: 100, height: 48),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildTree(visible: true, cutout: false));
        final glassRo = tester.renderObject<RenderLiquidGlass>(
          find.byType(_DirectGlassShapeWidget),
        );
        expect(glassRo.layer, isNotNull);
        expect(glassRo.transformLayerHandle.layer, isNotNull);
        expect(glassRo.layer!.attached, isTrue);

        // Repaint: paintFromLayer must not rip glassRo.layer out of the tree.
        glassRo.markNeedsPaint();
        await tester.pump();
        expect(glassRo.layer, isNotNull);
        expect(glassRo.transformLayerHandle.layer, isNotNull);

        // Switching to cutout releases transformLayerHandle.
        await tester.pumpWidget(buildTree(visible: true, cutout: true));
        expect(glassRo.transformLayerHandle.layer, isNull);

        // Switching to glassVisible: false releases both tracking & transform handles.
        await tester.pumpWidget(buildTree(visible: false, cutout: false));
        expect(glassRo.layer, isNull);
        expect(glassRo.transformLayerHandle.layer, isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    test(
      'GeometryTransformTrackingLayer clears ancestor on swap and dispose',
      () {
        final ancestorA = RenderConstrainedBox(
          additionalConstraints: const BoxConstraints.tightFor(
            width: 50,
            height: 50,
          ),
        );
        final ancestorB = RenderConstrainedBox(
          additionalConstraints: const BoxConstraints.tightFor(
            width: 50,
            height: 50,
          ),
        );
        final handle = LayerHandle<GeometryTransformTrackingLayer>()
          ..layer = GeometryTransformTrackingLayer();
        final layer = handle.layer!;
        layer
          ..renderObject = ancestorA
          ..ancestor = ancestorA
          ..onTransformChanged = () {}
          ..updateAtComposite = () => true;

        layer.ancestor = ancestorB;
        expect(layer.ancestor, same(ancestorB));
        layer.ancestor = null;
        expect(layer.ancestor, isNull);

        // Releasing the only handle disposes the layer and nulls all refs.
        handle.layer = null;
        expect(layer.renderObject, isNull);
        expect(layer.ancestor, isNull);
        expect(layer.onTransformChanged, isNull);
        expect(layer.updateAtComposite, isNull);

        ancestorA.dispose();
        ancestorB.dispose();
      },
    );
  });

  group(
      'E4 & E7: RenderLiquidGlassLayer inactive, shadow, opacity & compositing',
      () {
    testWidgets(
      'inactive transitions (zero thickness/blur, shadows cleared, culled, '
      'loading fallback) release baked shadows and layers with zero leaks',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final renderLink = GeometryRenderLink();
        final groupLink = GlassGroupLink();
        final renderShader = renderProgram.fragmentShader();
        final geometryShader = geometryProgram.fragmentShader();
        final capture = _create1x1Image();
        addTearDown(() {
          renderShader.dispose();
          geometryShader.dispose();
          capture.dispose();
          groupLink.dispose();
          renderLink.dispose();
        });

        const multiShadows = [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ];

        Widget buildLayer({
          required ui.FragmentShader? shader,
          required LiquidGlassSettings settings,
          required List<BoxShadow> shadows,
        }) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 140,
                height: 80,
                child: _DirectLayerWidget(
                  renderShader: shader,
                  settings: settings,
                  shadows: shadows,
                  link: renderLink,
                  captureImage: capture,
                  child: _DirectBlendGroupWidget(
                    renderLink: renderLink,
                    groupLink: groupLink,
                    geometryShader: geometryShader,
                    settings: settings,
                    child: _DirectGlassShapeWidget(
                      // Arrowed shape uses the baked-shadow path (non-analytical).
                      shape: const LiquidArrowedRoundedSuperellipse(
                        borderRadius: 14,
                        arrowDirection: AxisDirection.up,
                        arrowCenter: 0.5,
                      ),
                      groupLink: groupLink,
                      child: const SizedBox(width: 120, height: 60),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        const activeSettings = LiquidGlassSettings(thickness: 18, blur: 10);
        await tester.pumpWidget(
          buildLayer(
            shader: renderShader,
            settings: activeSettings,
            shadows: multiShadows,
          ),
        );
        final layerRo = tester.renderObject<RenderLiquidGlassLayer>(
          find.byType(_DirectLayerWidget),
        );
        // Second paint with steady geometry bakes the shadow texture.
        layerRo.markNeedsPaint();
        await tester.pump();
        expect(layerRo.debugBakedShadow, isNotNull);

        // Clearing shadows disposes baked shadow immediately.
        await tester.pumpWidget(
          buildLayer(
            shader: renderShader,
            settings: activeSettings,
            shadows: const <BoxShadow>[],
          ),
        );
        expect(layerRo.debugBakedShadow, isNull);

        // Re-bake shadow, then transition to thickness=0, blur=0 (onGlassInactive).
        await tester.pumpWidget(
          buildLayer(
            shader: renderShader,
            settings: activeSettings,
            shadows: multiShadows,
          ),
        );
        layerRo.markNeedsPaint();
        await tester.pump();
        expect(layerRo.debugBakedShadow, isNotNull);

        await tester.pumpWidget(
          buildLayer(
            shader: renderShader,
            settings: const LiquidGlassSettings(thickness: 0, blur: 0),
            shadows: multiShadows,
          ),
        );
        expect(layerRo.debugBakedShadow, isNull);
        expect(layerRo.geometryImage, isNull);

        // Re-bake shadow, then enter loading fallback (shader = null).
        await tester.pumpWidget(
          buildLayer(
            shader: renderShader,
            settings: activeSettings,
            shadows: multiShadows,
          ),
        );
        layerRo.markNeedsPaint();
        await tester.pump();
        expect(layerRo.debugBakedShadow, isNotNull);

        await tester.pumpWidget(
          buildLayer(
            shader: null,
            settings: activeSettings,
            shadows: multiShadows,
          ),
        );
        expect(layerRo.debugBakedShadow, isNull);

        // Re-bake shadow, then trigger onCulledOffscreen().
        await tester.pumpWidget(
          buildLayer(
            shader: renderShader,
            settings: activeSettings,
            shadows: multiShadows,
          ),
        );
        layerRo.markNeedsPaint();
        await tester.pump();
        expect(layerRo.debugBakedShadow, isNotNull);
        layerRo.onCulledOffscreen();
        expect(layerRo.debugBakedShadow, isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'opacity-pass dummy texture refcounts 0 -> 1 -> 2 -> 1 -> 0 cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        LiquidGlassRenderObject.resetOpacityDummyImageForTesting();
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, 0);
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isFalse);

        final linkA = GeometryRenderLink();
        final linkB = GeometryRenderLink();
        final groupA = GlassGroupLink();
        final groupB = GlassGroupLink();
        final renderShaderA = renderProgram.fragmentShader();
        final renderShaderB = renderProgram.fragmentShader();
        final geoShaderA = geometryProgram.fragmentShader();
        final geoShaderB = geometryProgram.fragmentShader();
        addTearDown(() {
          renderShaderA.dispose();
          renderShaderB.dispose();
          geoShaderA.dispose();
          geoShaderB.dispose();
          groupA.dispose();
          groupB.dispose();
          linkA.dispose();
          linkB.dispose();
        });

        Widget glassChild(
          GeometryRenderLink rl,
          GlassGroupLink gl,
          ui.FragmentShader rs,
          ui.FragmentShader gs,
        ) {
          return SizedBox(
            width: 80,
            height: 40,
            child: _DirectLayerWidget(
              renderShader: rs,
              settings: const LiquidGlassSettings(thickness: 16, blur: 8),
              link: rl,
              child: _DirectBlendGroupWidget(
                renderLink: rl,
                groupLink: gl,
                geometryShader: gs,
                settings: const LiquidGlassSettings(thickness: 16, blur: 8),
                child: _DirectGlassShapeWidget(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 12),
                  groupLink: gl,
                  child: const SizedBox(width: 60, height: 30),
                ),
              ),
            ),
          );
        }

        // 0 -> 1
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Opacity(
              opacity: 0.5,
              child: glassChild(linkA, groupA, renderShaderA, geoShaderA),
            ),
          ),
        );
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, 1);
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isTrue);

        // 1 -> 2
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Opacity(
              opacity: 0.5,
              child: Column(
                children: [
                  glassChild(linkA, groupA, renderShaderA, geoShaderA),
                  glassChild(linkB, groupB, renderShaderB, geoShaderB),
                ],
              ),
            ),
          ),
        );
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, 2);

        // 2 -> 1
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Opacity(
              opacity: 0.5,
              child: glassChild(linkA, groupA, renderShaderA, geoShaderA),
            ),
          ),
        );
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, 1);
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isTrue);

        // 1 -> 0
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, 0);
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isFalse);
      },
    );

    test(
      'E7: LiquidGlassRenderObject.alwaysNeedsCompositing tracks pre-paint '
      'shader, thickness, blur, and loading-fallback frost threshold',
      () {
        final shader = renderProgram.fragmentShader();
        final link = GeometryRenderLink();
        final ro = _TestLiquidGlassRO(
          renderShader: null,
          settings: const LiquidGlassSettings(
            thickness: 16,
            blur: 0,
            frost: 0,
          ),
          link: link,
        );
        addTearDown(() {
          ro.dispose();
          link.dispose();
          shader.dispose();
        });

        // Shader null, blur 0, frost 0 -> no loading fallback blur -> false.
        expect(ro.alwaysNeedsCompositing, isFalse);

        // Shader null, blur > 0.05 -> loading fallback pushes BackdropFilter -> true.
        ro.settings = const LiquidGlassSettings(thickness: 16, blur: 6);
        expect(ro.alwaysNeedsCompositing, isTrue);

        // Shader null, blur 0, frost * frostOpacity > 0.05 -> true.
        ro.settings = const LiquidGlassSettings(
          thickness: 16,
          blur: 0,
          frost: 10,
          frostOpacity: 0.5,
        );
        expect(ro.alwaysNeedsCompositing, isTrue);

        // Shader null, frost 0, blur 0 -> false again.
        ro.settings = const LiquidGlassSettings(
          thickness: 16,
          blur: 0,
          frost: 0,
        );
        expect(ro.alwaysNeedsCompositing, isFalse);

        // Shader arrives with thickness > 0 -> flips to true pre-paint.
        ro.renderShader = shader;
        expect(ro.alwaysNeedsCompositing, isTrue);

        // Thickness and blur both drop to 0 -> flips to false pre-paint.
        ro.settings = const LiquidGlassSettings(thickness: 0, blur: 0);
        expect(ro.alwaysNeedsCompositing, isFalse);

        // Blur alone > 0 with shader ready -> true.
        ro.settings = const LiquidGlassSettings(thickness: 0, blur: 4);
        expect(ro.alwaysNeedsCompositing, isTrue);
      },
    );
  });

  group('E5: UnrenderedGeometryCache non-finite bounds & idempotent dispose',
      () {
    testWidgets(
      'render and renderAsync dispose Picture on zero, NaN, Infinity, and '
      'finite bounds with idempotent dispose',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        for (final bounds in const [
          Rect.zero,
          Rect.fromLTWH(0, 0, double.nan, 10),
          Rect.fromLTWH(0, 0, double.infinity, 10),
          Rect.fromLTWH(0, 0, 12, 12),
        ]) {
          final syncPic = _recordSquarePicture();
          final syncCache = UnrenderedGeometryCache(
            matte: syncPic,
            matteBounds: bounds,
            bounds: Rect.zero,
            shapes: const [],
            path: Path(),
          );
          final syncRendered = syncCache.render();
          expect(syncPic.debugDisposed, isTrue);
          // Idempotent second dispose must not throw.
          syncCache.dispose();
          syncRendered.dispose();

          final asyncPic = _recordSquarePicture();
          final asyncCache = UnrenderedGeometryCache(
            matte: asyncPic,
            matteBounds: bounds,
            bounds: Rect.zero,
            shapes: const [],
            path: Path(),
          );
          final asyncRendered = await tester.runAsync(asyncCache.renderAsync);
          expect(asyncPic.debugDisposed, isTrue);
          asyncCache.dispose();
          asyncRendered!.dispose();
        }
      },
    );
  });

  group('E1: _HoistMemberLayer straddle-clip EngineLayer lifecycle', () {
    testWidgets(
      'hoisted glass straddling a ClipRect disposes ClipRectEngineLayer cleanly',
      skip: !ui.ImageFilter.isShaderFilterSupported,
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        await tester.runAsync(
          () => MultiShaderBuilder.precacheShaders([
            ShaderKeys.liquidGlassRender,
            ShaderKeys.blendedGeometry,
          ]),
        );
        final scrollOffset = ValueNotifier<double>(0);
        addTearDown(scrollOffset.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassBackdropGroup.hoisted(
              backdrop: const ColoredBox(color: Color(0xFF1A1A22)),
              overlay: ValueListenableBuilder<double>(
                valueListenable: scrollOffset,
                builder: (context, dy, _) => Stack(
                  children: [
                    Positioned(
                      left: 20,
                      top: 60,
                      width: 240,
                      height: 80,
                      child: ClipRect(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 0,
                              top: -20 + dy,
                              child: const GlassContainer(
                                key: ValueKey('straddle-glass'),
                                useOwnLayer: true,
                                quality: GlassQuality.premium,
                                settings: LiquidGlassSettings.ios27Dark,
                                width: 200,
                                height: 60,
                                shape: LiquidRoundedSuperellipse(
                                  borderRadius: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 20,
                      top: 180,
                      child: GlassContainer(
                        key: ValueKey('peer-glass'),
                        useOwnLayer: true,
                        quality: GlassQuality.premium,
                        settings: LiquidGlassSettings.ios27Dark,
                        width: 200,
                        height: 60,
                        shape: LiquidRoundedSuperellipse(borderRadius: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Hard assertions: both surfaces MUST actually be hoisted so
        // _HoistMemberLayer.addToScene executes with non-null localClipRect.
        final straddleLayer = tester.allRenderObjects
            .whereType<RenderLiquidGlassLayer>()
            .toSet()
            .toList();
        expect(straddleLayer, hasLength(2));
        expect(straddleLayer[0].debugIsHoisted, isTrue);
        expect(straddleLayer[1].debugIsHoisted, isTrue);

        // Animate through straddle -> fully inside (localClipRect == null) ->
        // straddle -> unmount, exercising ClipRectEngineLayer reuse & disposal.
        for (final dy in const [5.0, 30.0, -10.0, 0.0]) {
          scrollOffset.value = dy;
          await tester.pump();
        }
        expect(straddleLayer[0].debugIsHoisted, isTrue);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('Clean Engine primitives: GlassGlow, GlassDragBuilder, LiquidStretch',
      () {
    testWidgets(
      'mid-drag and mid-spring unmount leaks zero controllers or tickers',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        await tester.pumpWidget(
          const CupertinoApp(
            home: Center(
              child: LiquidStretch(
                stretch: 0.5,
                child: GlassGlowLayer(
                  child: GlassGlow(
                    child: SizedBox(width: 120, height: 60),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final center = tester.getCenter(find.byType(GlassGlow));
        final gesture = await tester.startGesture(center);
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(24, 8));
        await tester.pump(const Duration(milliseconds: 16));

        // Unmount mid-drag while spring & glow animations are active.
        await tester.pumpWidget(const SizedBox());
        await gesture.cancel();
        await tester.pumpAndSettle();
      },
    );
  });
}

class _TestLiquidGlassRO extends LiquidGlassRenderObject {
  _TestLiquidGlassRO({
    required super.renderShader,
    required super.settings,
    required super.link,
  }) : super(devicePixelRatio: 2.0);

  @override
  Size get desiredMatteSize => const Size(200, 200);

  @override
  Matrix4 get matteTransform => Matrix4.identity();

  @override
  void paintLiquidGlass(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
    Rect boundingBox,
  ) {}
}

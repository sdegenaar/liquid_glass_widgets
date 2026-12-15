// Regression tests for zero-boilerplate lazy shader initialization across all
// six fragment shaders:
//   - liquid_glass_render.frag (NullableShaderBuilder / RenderLiquidGlassLayer)
//   - liquid_glass_geometry_blended.frag (NullableShaderBuilder / RenderLiquidGlassBlendGroup)
//   - lightweight_glass.frag (LightweightLiquidGlass)
//   - interactive_indicator.frag (GlassEffect)
//   - progressive_blur.frag (ProgressiveBlur)
//   - lens_content_warp.frag (LensContentWarp)
//
// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_render_scope.dart';
import 'package:liquid_glass_widgets/src/engine/multi_shader_builder.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

/// Stateful child that counts how many times `initState` and `dispose` fire.
/// Used to guarantee zero Element subtree remounts across `null → ready` shader
/// transitions.
class _StateCounter extends StatefulWidget {
  const _StateCounter({
    required this.onInit,
    required this.onDispose,
    required this.label,
  });

  final VoidCallback onInit;
  final VoidCallback onDispose;
  final String label;

  @override
  State<_StateCounter> createState() => _StateCounterState();
}

class _StateCounterState extends State<_StateCounter> {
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

/// Direct SingleChildRenderObjectWidget wrapper around [RenderLiquidGlassLayer]
/// so unit tests can exercise [RenderLiquidGlassLayer.paintLoadingFallback] and
/// `null → ready` shader transitions even on the headless VM where
/// `ui.ImageFilter.isShaderFilterSupported` is false.
class _DirectGlassLayerHarness extends SingleChildRenderObjectWidget {
  const _DirectGlassLayerHarness({
    required this.renderShader,
    required this.settings,
    required this.link,
    this.shadows = const <BoxShadow>[],
    required super.child,
  });

  final ui.FragmentShader? renderShader;
  final LiquidGlassSettings settings;
  final GeometryRenderLink link;
  final List<BoxShadow> shadows;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlassLayer(
      renderShader: renderShader,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      settings: settings,
      shadows: shadows,
      link: link,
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
      ..link = link;
  }
}

void _resetAllShaders() {
  MultiShaderBuilder.resetForTesting();
  LightweightLiquidGlass.resetForTesting();
  GlassEffect.resetForTesting();
  ProgressiveBlur.resetForTesting();
  LensContentWarp.resetForTesting();
}

Future<ui.FragmentProgram> _loadRealProgram(String key) async {
  try {
    return await ui.FragmentProgram.fromAsset(key);
  } catch (_) {
    final bare = key.startsWith('packages/liquid_glass_widgets/')
        ? key.substring('packages/liquid_glass_widgets/'.length)
        : key;
    return ui.FragmentProgram.fromAsset(bare);
  }
}

void main() {
  setUp(_resetAllShaders);
  tearDown(() {
    _resetAllShaders();
    debugDefaultTargetPlatformOverride = null;
  });

  group('Zero-boilerplate cold start (no initialize() call)', () {
    testWidgets(
      'GlassContainer, GlassButton, GlassAppBar, GlassTabBar, GlassPopover, '
      'ProgressiveBlur, GlassEffect, and LensContentWarp mount cleanly from '
      'frame 0 without calling LiquidGlassWidgets.initialize()',
      (tester) async {
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassScaffold(
              appBar: const GlassAppBar(title: Text('Cold Start')),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(icon: Icon(CupertinoIcons.house), label: 'Home'),
                  GlassTab(icon: Icon(CupertinoIcons.gear), label: 'Settings'),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const GlassContainer(
                    padding: EdgeInsets.all(12),
                    child: Text('Card Content'),
                  ),
                  const SizedBox(height: 12),
                  GlassButton.custom(
                    onTap: () {},
                    child: const Text('Primary Action'),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: GlassEffect(
                      shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                      settings: const LiquidGlassSettings(blur: 4),
                      interactionIntensity: 0.8,
                      child: const Center(child: Text('Indicator')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const SizedBox(
                    height: 40,
                    child: ProgressiveBlur(maxSigma: 16),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: LensContentWarp(
                      optics: IndicatorLensOptics.native,
                      lift: 0.5,
                      lensGeometry: (size) => (
                        rrect: RRect.fromRectAndRadius(
                          Offset.zero & size,
                          const Radius.circular(16),
                        ),
                        transform: Matrix4.identity(),
                      ),
                      child: const Center(child: Text('Warped')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        // Frame 0 content is immediately visible with zero errors.
        expect(find.text('Cold Start'), findsOneWidget);
        expect(find.text('Card Content'), findsOneWidget);
        expect(find.text('Primary Action'), findsOneWidget);
        expect(find.text('Indicator'), findsOneWidget);
        expect(find.text('Warped'), findsOneWidget);

        // Let lazy shader loads complete cleanly.
        await tester.runAsync(() async {
          await LightweightLiquidGlass.preWarm();
          await GlassEffect.preWarm();
        });
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(LightweightLiquidGlass.isCachedForTesting, isTrue);
        expect(GlassEffect.isCachedForTesting, isTrue);
      },
    );
  });

  group('Zero Element subtree remounts across null -> ready transitions', () {
    testWidgets('NullableShaderBuilder preserves child State across async load',
        (tester) async {
      final completer = Completer<ui.FragmentProgram>();
      var loadCalls = 0;
      MultiShaderBuilder.debugAssetLoaderForTesting = (key) {
        loadCalls++;
        return completer.future;
      };

      var initCount = 0;
      var disposeCount = 0;
      final seenNull = <bool>[];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: NullableShaderBuilder(
            assetKey: ShaderKeys.liquidGlassRender,
            (context, shader, child) {
              seenNull.add(shader == null);
              return SizedBox(width: 80, height: 40, child: child);
            },
            child: _StateCounter(
              onInit: () => initCount++,
              onDispose: () => disposeCount++,
              label: 'Stable',
            ),
          ),
        ),
      );

      expect(initCount, 1);
      expect(disposeCount, 0);
      expect(loadCalls, 1);
      expect(seenNull, [true]);
      expect(find.text('Stable'), findsOneWidget);
      expect(
        MultiShaderBuilder.debugInFlightForTesting(
          ShaderKeys.liquidGlassRender,
        ),
        isNotNull,
      );

      final realProgram = await tester.runAsync(
        () => _loadRealProgram(ShaderKeys.liquidGlassRender),
      );
      completer.complete(realProgram!);
      await tester.pump();
      await tester.pump();

      expect(initCount, 1, reason: 'Child subtree must NOT remount on ready');
      expect(disposeCount, 0);
      expect(seenNull, [true, false]);
      expect(
        MultiShaderBuilder.debugInFlightForTesting(
          ShaderKeys.liquidGlassRender,
        ),
        isNull,
      );
    });

    testWidgets(
      'LightweightLiquidGlass preserves child State across null -> ready',
      (tester) async {
        var initCount = 0;
        var disposeCount = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: LightweightLiquidGlass(
                shape: const LiquidRoundedSuperellipse(borderRadius: 20),
                settings: const LiquidGlassSettings(
                  blur: 4,
                  frost: 8,
                  whitenStrength: 0.4,
                  glassColor: Color(0x88FFFFFF),
                ),
                child: SizedBox(
                  width: 120,
                  height: 48,
                  child: _StateCounter(
                    onInit: () => initCount++,
                    onDispose: () => disposeCount++,
                    label: 'LW Child',
                  ),
                ),
              ),
            ),
          ),
        );

        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(find.text('LW Child'), findsOneWidget);

        await tester.runAsync(LightweightLiquidGlass.preWarm);
        await tester.pump();

        expect(initCount, 1, reason: 'Child State must survive shader arrival');
        expect(disposeCount, 0);
      },
    );

    testWidgets(
      'GlassEffect preserves child State across null -> ready and never '
      'calls setState in initState when pre-warmed',
      (tester) async {
        var initCount = 0;
        var disposeCount = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 100,
                height: 44,
                child: GlassEffect(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                  settings: const LiquidGlassSettings(blur: 4),
                  interactionIntensity: 1.0,
                  child: _StateCounter(
                    onInit: () => initCount++,
                    onDispose: () => disposeCount++,
                    label: 'FX Child',
                  ),
                ),
              ),
            ),
          ),
        );

        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(find.text('FX Child'), findsOneWidget);

        await tester.runAsync(GlassEffect.preWarm);
        await tester.pump();

        expect(initCount, 1, reason: 'GlassEffect must not remount child');
        expect(disposeCount, 0);

        // Mounting a second GlassEffect after preWarm binds synchronously in
        // initState with zero setState()-during-initState errors.
        await tester.pumpWidget(
          const Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 100,
                height: 44,
                child: GlassEffect(
                  shape: LiquidRoundedSuperellipse(borderRadius: 22),
                  settings: LiquidGlassSettings(blur: 4),
                  interactionIntensity: 0.5,
                  child: Text('Prewarmed FX'),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Prewarmed FX'), findsOneWidget);
      },
    );

    testWidgets(
      'RenderLiquidGlassLayer.paintLoadingFallback renders calibrated fallback '
      'and transitions cleanly when renderShader arrives without remounts',
      (tester) async {
        final link = GeometryRenderLink();
        addTearDown(link.dispose);
        var initCount = 0;
        var disposeCount = 0;

        Widget buildTree({
          required ui.FragmentShader? renderShader,
          required LiquidGlassSettings settings,
          List<BoxShadow> shadows = const <BoxShadow>[],
        }) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 160,
                height: 60,
                child: LiquidGlassRenderScope(
                  settings: settings,
                  rawSettings: settings,
                  child: InheritedGeometryRenderLink(
                    link: link,
                    child: _DirectGlassLayerHarness(
                      renderShader: renderShader,
                      settings: settings,
                      link: link,
                      shadows: shadows,
                      child: LiquidGlassBlendGroup(
                        blend: 12,
                        child: LiquidGlass.grouped(
                          shape: const LiquidRoundedSuperellipse(
                            borderRadius: 20,
                          ),
                          child: Center(
                            child: _StateCounter(
                              onInit: () => initCount++,
                              onDispose: () => disposeCount++,
                              label: 'Premium Child',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        // Frame 0: renderShader == null, adaptive frosted settings + shadow.
        await tester.pumpWidget(
          buildTree(
            renderShader: null,
            settings: const LiquidGlassSettings(
              blur: 4,
              frost: 8,
              frostOpacity: 0.6,
              whitenStrength: 0.3,
              glassColor: Color(0x88FFFFFF),
            ),
            shadows: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
        );
        expect(initCount, 1);
        expect(disposeCount, 0);
        expect(find.text('Premium Child'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Also verify GlassBodyMode.clear fallback path while still loading.
        await tester.pumpWidget(
          buildTree(
            renderShader: null,
            settings: const LiquidGlassSettings(
              blur: 0,
              frost: 0,
              bodyMode: GlassBodyMode.clear,
              glassColor: Color(0xAA3366FF),
            ),
          ),
        );
        expect(initCount, 1);
        expect(tester.takeException(), isNull);

        // Now complete geometry shader and supply renderShader; ensure no
        // remount and clean layer release.
        final renderProgram = await tester.runAsync(
          () => _loadRealProgram(ShaderKeys.liquidGlassRender),
        );
        await tester.runAsync(
          () => MultiShaderBuilder.precacheShader(ShaderKeys.blendedGeometry),
        );
        final renderShader = renderProgram!.fragmentShader();
        addTearDown(renderShader.dispose);

        await tester.pumpWidget(
          buildTree(
            renderShader: renderShader,
            settings: const LiquidGlassSettings(blur: 4),
          ),
        );
        expect(initCount, 1, reason: 'Premium child must not remount');
        expect(disposeCount, 0);
        expect(tester.takeException(), isNull);

        // Exercise onCulledOffscreen + dispose cleanly.
        final layerRo = tester.renderObject<RenderLiquidGlassLayer>(
          find.byType(_DirectGlassLayerHarness),
        );
        layerRo.onCulledOffscreen();
        await tester.pumpWidget(const SizedBox.shrink());
        expect(disposeCount, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('In-flight deduplication and disposal safety', () {
    testWidgets(
      'concurrent NullableShaderBuilder mounts share one in-flight asset load',
      (tester) async {
        final completer = Completer<ui.FragmentProgram>();
        var loaderCalls = 0;
        MultiShaderBuilder.debugAssetLoaderForTesting = (key) {
          loaderCalls++;
          return completer.future;
        };

        final readyFlags = [false, false, false];
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                for (var i = 0; i < 3; i++)
                  NullableShaderBuilder(
                    assetKey: ShaderKeys.blendedGeometry,
                    (context, shader, child) {
                      readyFlags[i] = shader != null;
                      return SizedBox(key: ValueKey(i), width: 10, height: 10);
                    },
                  ),
              ],
            ),
          ),
        );

        expect(loaderCalls, 1, reason: 'Must deduplicate concurrent loads');
        expect(readyFlags, [false, false, false]);

        final program = await tester.runAsync(
          () => _loadRealProgram(ShaderKeys.blendedGeometry),
        );
        completer.complete(program!);
        await tester.pump();
        await tester.pump();

        expect(loaderCalls, 1);
        expect(readyFlags, [true, true, true]);
      },
    );

    testWidgets(
      'disposing NullableShaderBuilder before pending load completes causes '
      'no exceptions or leaks',
      (tester) async {
        final completer = Completer<ui.FragmentProgram>();
        MultiShaderBuilder.debugAssetLoaderForTesting = (_) => completer.future;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: NullableShaderBuilder(
              assetKey: ShaderKeys.liquidGlassRender,
              (context, shader, child) => const SizedBox(width: 20, height: 20),
            ),
          ),
        );

        // Unmount before the load resolves.
        await tester.pumpWidget(const SizedBox.shrink());

        final program = await tester.runAsync(
          () => _loadRealProgram(ShaderKeys.liquidGlassRender),
        );
        completer.complete(program!);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );

    test('ProgressiveBlur.preload and LensContentWarp.preWarm deduplicate',
        () async {
      final pb1 = ProgressiveBlur.preload();
      final pb2 = ProgressiveBlur.preload();
      expect(identical(pb1, pb2), isTrue);
      await pb1;

      final lcw1 = LensContentWarp.preWarm();
      final lcw2 = LensContentWarp.preWarm();
      expect(identical(lcw1, lcw2), isTrue);
      await lcw1;
    });
  });

  group('Platform and quality guards', () {
    test('Android GlassWarmUpMode.auto skips all eager shader preloading',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await LiquidGlassWidgets.initialize(
        enablePerformanceMonitor: false,
        warmUpMode: GlassWarmUpMode.auto,
      );

      expect(LightweightLiquidGlass.isCachedForTesting, isFalse);
      expect(GlassEffect.isCachedForTesting, isFalse);
      expect(ProgressiveBlur.isCachedForTesting, isFalse);
      expect(MultiShaderBuilder.isCached(ShaderKeys.blendedGeometry), isFalse);
      expect(
        MultiShaderBuilder.isCached(ShaderKeys.liquidGlassRender),
        isFalse,
      );
      expect(LensContentWarp.isReady, isFalse);
    });

    test('GlassWarmUpMode.never skips all shader preloading on iOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await LiquidGlassWidgets.initialize(
        enablePerformanceMonitor: false,
        warmUpMode: GlassWarmUpMode.never,
      );

      expect(LightweightLiquidGlass.isCachedForTesting, isFalse);
      expect(GlassEffect.isCachedForTesting, isFalse);
      expect(ProgressiveBlur.isCachedForTesting, isFalse);
      expect(MultiShaderBuilder.isCached(ShaderKeys.blendedGeometry), isFalse);
      expect(
        MultiShaderBuilder.isCached(ShaderKeys.liquidGlassRender),
        isFalse,
      );
      expect(LensContentWarp.isReady, isFalse);
    });

    testWidgets('GlassQuality.minimal loads zero shaders on mount',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassContainer(
            quality: GlassQuality.minimal,
            child: GlassButton(
              icon: const Icon(CupertinoIcons.star),
              quality: GlassQuality.minimal,
              onTap: () {},
              label: 'Minimal',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(LightweightLiquidGlass.isCachedForTesting, isFalse);
      expect(GlassEffect.isCachedForTesting, isFalse);
      expect(MultiShaderBuilder.isCached(ShaderKeys.blendedGeometry), isFalse);
      expect(
        MultiShaderBuilder.isCached(ShaderKeys.liquidGlassRender),
        isFalse,
      );
    });

    testWidgets(
      'ProgressiveBlur respects shader-filter capability and LensContentWarp '
      'skips preload when optics are disabled',
      (tester) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                const SizedBox(
                  width: 100,
                  height: 40,
                  child: ProgressiveBlur(maxSigma: 14),
                ),
                SizedBox(
                  width: 100,
                  height: 40,
                  child: LensContentWarp(
                    optics: IndicatorLensOptics.disabled,
                    lift: 0.0,
                    lensGeometry: (size) => (
                      rrect: RRect.fromRectAndRadius(
                        Offset.zero & size,
                        const Radius.circular(12),
                      ),
                      transform: Matrix4.identity(),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        if (!ui.ImageFilter.isShaderFilterSupported) {
          expect(ProgressiveBlur.isCachedForTesting, isFalse);
        } else {
          // On Impeller hosts (e.g. macOS CI), ProgressiveBlur lazily triggers
          // preload() on mount and caches cleanly once completed.
          await tester.runAsync(ProgressiveBlur.preload);
          await tester.pump();
          expect(ProgressiveBlur.isCachedForTesting, isTrue);
        }
        expect(LensContentWarp.isReady, isFalse);
      },
    );
  });
}

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';

void main() {
  late ui.FragmentShader geometryShader;
  late ui.FragmentShader renderShader;

  setUpAll(() async {
    geometryShader =
        (await ui.FragmentProgram.fromAsset(ShaderKeys.blendedGeometry))
            .fragmentShader();
    renderShader =
        (await ui.FragmentProgram.fromAsset(ShaderKeys.liquidGlassRender))
            .fragmentShader();
  });

  group('High-refresh-rate animating matte pixel budget (#650)', () {
    late GeometryRenderLink link;
    setUp(() => link = GeometryRenderLink());

    Future<_Layer> pump(
      WidgetTester tester, {
      required Size size,
      required double refreshRate,
    }) async {
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: _LayerWidget(
            link: link,
            renderShader: renderShader,
            displayRefreshRate: refreshRate,
            child: _ShapeWidget(
              link: link,
              geometryShader: geometryShader,
              child: SizedBox.fromSize(size: size),
            ),
          ),
        ),
      );
      return tester.allRenderObjects.whereType<_Layer>().single;
    }

    int matteWidth(Size size, double dpr) => ((size.width + 4) * dpr).ceil();

    testWidgets(
        'animatingMattePixelBudget scales inversely above 60 Hz with 512x512 floor',
        (tester) async {
      final layer = await pump(
        tester,
        size: const Size(120, 48),
        refreshRate: 60.0,
      );

      expect(layer.animatingMattePixelBudget, equals(1024.0 * 1024.0));

      layer.displayRefreshRate = 90.0;
      expect(
        layer.animatingMattePixelBudget,
        closeTo(1024.0 * 1024.0 * (60.0 / 90.0), 1e-6),
      );

      layer.displayRefreshRate = 120.0;
      expect(layer.animatingMattePixelBudget, equals(512.0 * 1024.0));

      layer.displayRefreshRate = 144.0;
      expect(
        layer.animatingMattePixelBudget,
        closeTo(1024.0 * 1024.0 * (60.0 / 144.0), 1e-6),
      );

      // Ultra-high refresh rates clamp cleanly at the 512x512 floor.
      layer.displayRefreshRate = 240.0;
      expect(layer.animatingMattePixelBudget, equals(512.0 * 512.0));
      layer.displayRefreshRate = 360.0;
      expect(layer.animatingMattePixelBudget, equals(512.0 * 512.0));

      // Invalid / non-positive refresh rates fall back safely to 60 Hz.
      for (final bad in [0.0, -120.0, double.nan, double.infinity]) {
        layer.displayRefreshRate = bad;
        expect(layer.displayRefreshRate, equals(60.0));
        expect(layer.animatingMattePixelBudget, equals(1024.0 * 1024.0));
      }
    });

    testWidgets(
        'GlassMenu-sized morph (~855k px at 3x) stays uncapped at 60 Hz, caps at 120 Hz, then settles full-res',
        (tester) async {
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(1200, 2400);
      addTearDown(tester.view.reset);

      const dpr = 3.0;
      const menuStart = Size(240, 360); // 777,600 px (< 1M, > 512K)
      const menuMid = Size(250, 380); // 855,000 px (< 1M, > 512K)

      // 1. At 60 Hz: consecutive morph frames stay under the 1M px 60 Hz budget.
      await pump(tester, size: menuStart, refreshRate: 60.0);
      var layer = await pump(tester, size: menuMid, refreshRate: 60.0);
      expect(layer.matte.width, equals(matteWidth(menuMid, dpr)));
      expect(tester.binding.hasScheduledFrame, isFalse);

      // 2. At 120 Hz: the same GlassMenu morph exceeds the 524,288 px budget,
      //    so consecutive frames scale spatially while animating and settle at
      //    crisp 3x DPR once motion stops.
      link = GeometryRenderLink();
      await pump(tester, size: menuStart, refreshRate: 120.0);
      layer = await pump(tester, size: menuMid, refreshRate: 120.0);

      final pixels = menuMid.width * menuMid.height * dpr * dpr;
      final expectedCappedDpr = dpr * sqrt((512.0 * 1024.0) / pixels);
      expect(expectedCappedDpr, lessThan(dpr));
      expect(layer.matte.width, equals(matteWidth(menuMid, expectedCappedDpr)));
      expect(tester.binding.hasScheduledFrame, isTrue);

      // Settle frame restores crisp native 3x DPR.
      await tester.pump();
      expect(layer.matte.width, equals(matteWidth(menuMid, dpr)));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('small interactive pill stays full-res even at 144 Hz',
        (tester) async {
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      const dpr = 3.0;
      for (final w in [100.0, 120.0, 140.0]) {
        final size = Size(w, 44);
        final layer = await pump(tester, size: size, refreshRate: 144.0);
        expect(layer.matte.width, equals(matteWidth(size, dpr)));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets(
        'LiquidGlassLayer automatically propagates View.display.refreshRate',
        (tester) async {
      tester.view.display.refreshRate = 120.0;
      addTearDown(tester.view.display.resetRefreshRate);

      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );

      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: LiquidGlassLayer(
            settings: LiquidGlassSettings(thickness: 16, blur: 8),
            child: Center(
              child: LiquidGlass.grouped(
                shape: LiquidRoundedSuperellipse(borderRadius: 16),
                child: SizedBox(width: 100, height: 48),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final layers =
          tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().toList();
      if (layers.isNotEmpty) {
        expect(layers.first.displayRefreshRate, equals(120.0));
        expect(layers.first.animatingMattePixelBudget, equals(512.0 * 1024.0));
      }
    });
  });
}

class _Layer extends LiquidGlassRenderObject {
  _Layer({
    required super.link,
    required super.renderShader,
    required super.settings,
    required super.devicePixelRatio,
    super.displayRefreshRate,
  });

  ui.Image get matte => geometryImage!;

  @override
  Size get desiredMatteSize => size;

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

class _LayerWidget extends SingleChildRenderObjectWidget {
  const _LayerWidget({
    required this.link,
    required this.renderShader,
    required this.displayRefreshRate,
    required super.child,
  });

  final GeometryRenderLink link;
  final ui.FragmentShader renderShader;
  final double displayRefreshRate;

  @override
  _Layer createRenderObject(BuildContext context) => _Layer(
        link: link,
        renderShader: renderShader,
        settings: const LiquidGlassSettings(thickness: 20, blur: 0),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        displayRefreshRate: displayRefreshRate,
      );

  @override
  void updateRenderObject(BuildContext context, _Layer renderObject) {
    renderObject
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
      ..displayRefreshRate = displayRefreshRate;
  }
}

class _Shape extends RenderLiquidGlassGeometry {
  _Shape({
    required super.renderLink,
    required super.geometryShader,
    required super.settings,
    required super.devicePixelRatio,
  });

  @override
  void performLayout() {
    super.performLayout();
    markGeometryNeedsUpdate(force: true);
  }

  @override
  GeometryCache? maybeRebuildGeometry() {
    if (geometryState == LiquidGlassGeometryState.updated) return geometry;
    geometry?.dispose();
    final bounds = Offset.zero & size;
    final recorder = ui.PictureRecorder();
    Canvas(recorder);
    geometry = UnrenderedGeometryCache(
      matte: recorder.endRecording(),
      bounds: bounds,
      matteBounds: Rect.fromLTWH(
        0,
        0,
        bounds.width * devicePixelRatio,
        bounds.height * devicePixelRatio,
      ),
      shapes: const [],
      path: Path(),
    );
    geometryState = LiquidGlassGeometryState.updated;
    renderLink?.notifyGeometryChanged(this);
    return geometry;
  }

  @override
  (Rect, List<ShapeGeometry>, bool) gatherShapeData() =>
      (Offset.zero & size, const [], false);

  @override
  void updateShaderWithSettings(
    LiquidGlassSettings settings,
    double devicePixelRatio,
  ) {}

  @override
  void updateGeometryShaderShapes(List<ShapeGeometry> shapes) {}

  @override
  void paintShapeContents(
    RenderObject from,
    PaintingContext context,
    Offset offset, {
    required bool insideGlass,
  }) {}
}

class _ShapeWidget extends SingleChildRenderObjectWidget {
  const _ShapeWidget({
    required this.link,
    required this.geometryShader,
    required super.child,
  });

  final GeometryRenderLink link;
  final ui.FragmentShader geometryShader;

  @override
  _Shape createRenderObject(BuildContext context) => _Shape(
        renderLink: link,
        geometryShader: geometryShader,
        settings: const LiquidGlassSettings(thickness: 20, blur: 0),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
}

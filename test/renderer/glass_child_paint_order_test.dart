import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';

const _shape = LiquidRoundedSuperellipse(borderRadius: 24);
const _page = Color(0xffed4b23);
const _background = Color(0xff39743b);
const _above = GlassChildPaintOrder.aboveOptics;
const _below = GlassChildPaintOrder.belowOptics;
const _settings = LiquidGlassSettings(
  blur: 0,
  glassColor: Color(0x880037ff),
  bodyMode: GlassBodyMode.clear,
);

void main() {
  final skipPremium = !ui.ImageFilter.isShaderFilterSupported;
  for (final (quality, inLayer) in [
    (GlassQuality.standard, false),
    (GlassQuality.standard, true),
    (GlassQuality.premium, false),
    (GlassQuality.premium, true),
    (GlassQuality.minimal, false),
  ]) {
    testWidgets('${quality.name} paint order (inLayer: $inLayer)',
        skip: quality == GlassQuality.premium && skipPremium, (tester) async {
      await _initialize(tester);
      final order = ValueNotifier(_above);
      addTearDown(order.dispose);
      const key = ValueKey('content');
      var taps = 0;
      final settings = _settings.copyWith(blur: inLayer ? 6 : 0);
      await tester.pumpWidget(_host(_center(ValueListenableBuilder(
        valueListenable: order,
        child: RepaintBoundary(
          key: key,
          child: GestureDetector(
            onTap: () => taps++,
            child: const ColoredBox(color: _page),
          ),
        ),
        builder: (context, order, child) {
          if (!inLayer) {
            return order == _above
                ? AdaptiveGlass(
                    shape: _shape,
                    settings: settings,
                    quality: quality,
                    child: child!,
                  )
                : AdaptiveGlass(
                    shape: _shape,
                    settings: settings,
                    quality: quality,
                    childPaintOrder: order,
                    child: child!,
                  );
          }
          return AdaptiveLiquidGlassLayer(
            settings: settings,
            quality: quality,
            child: quality == GlassQuality.premium
                ? _grouped(order, child!)
                : LightweightLiquidGlass.inLayer(
                    shape: _shape,
                    childPaintOrder: order,
                    child: child!,
                  ),
          );
        },
      ))));
      await tester.pumpAndSettle();
      final above = await _pixel(tester);
      expect(above, _page);
      final content = tester.renderObject(find.byKey(key));
      order.value = _below;
      await tester.pump();
      final below = await _pixel(tester);
      if (quality == GlassQuality.minimal) {
        expect(below, above);
      } else {
        expect(below.b, greaterThan(above.b + .05));
        expect(below.r, greaterThan(.30));
      }
      expect(tester.renderObject(find.byKey(key)), same(content));
      await tester.tap(find.byKey(key));
      expect(taps, 1);
      order.value = _above;
      await tester.pump();
      expect(await _pixel(tester), above);
    });
  }

  testWidgets('nested content resolves the pass it actually paints into',
      skip: skipPremium, (tester) async {
    await _initialize(tester);
    const key = ValueKey('nested');
    final material = ValueNotifier((order: _above, blur: 0.0, frost: 0.0));
    addTearDown(material.dispose);
    await tester.pumpWidget(_host(_center(ValueListenableBuilder(
      valueListenable: material,
      child: const RepaintBoundary(key: key, child: ColoredBox(color: _page)),
      builder: (context, value, child) => AdaptiveGlass(
        shape: _shape,
        settings: _settings.copyWith(blur: value.blur, frost: value.frost),
        quality: GlassQuality.premium,
        childPaintOrder: value.order,
        child: child!,
      ),
    ))));
    await tester.pumpAndSettle();
    final content = tester.renderObject(find.byKey(key));
    final bounds = tester.getRect(find.byKey(key));
    final pass2 = findEnclosingBackdropPassRect(content);
    expect(pass2?.intersect(bounds), bounds);
    for (final (order, blur, frost, expected) in [
      (_below, 0.0, 0.0, null),
      (_below, 0.0, 12.0, null),
      (_below, 6.0, 0.0, bounds),
      (_above, 6.0, 0.0, pass2),
    ]) {
      material.value = (order: order, blur: blur, frost: frost);
      await tester.pump();
      expect(findEnclosingBackdropPassRect(content), expected);
    }
  });

  testWidgets('the nearest grouped shape determines the enclosing pass',
      skip: skipPremium, (tester) async {
    await _initialize(tester);
    await tester.pumpWidget(_host(_center(AdaptiveGlass(
      shape: _shape,
      settings: _settings,
      quality: GlassQuality.premium,
      child: _grouped(
        _below,
        Center(
          child: SizedBox(
            width: 48,
            height: 40,
            child: AdaptiveGlass(
              shape: _shape,
              settings: _settings,
              quality: GlassQuality.premium,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    ))));
    await tester.pumpAndSettle();

    final layers =
        tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().toSet();
    expect(layers, hasLength(2));
    final outer = layers.first;
    final inner = layers.last;
    expect(outer.backdropPassClipRectLocal, isNotNull);
    expect(inner.backdropPassClipRectLocal, isNotNull);
    // Repaint after the outer layer has published its Pass 2 bounds.
    inner.markNeedsPaint();
    await tester.pump();
    // The grouped shape paints below the shared layer's optics, with no blur
    // pass around it. Its outer shape's Pass 2 does not enclose the inner glass.
    expect(
      (
        lookup: findEnclosingBackdropPassRect(inner),
        // ignore: invalid_use_of_protected_member
        paint: inner.lastPaintPassRect,
      ),
      (lookup: null, paint: null),
    );
  });

  testWidgets('a child below optics prevents incompatible Pass 2 sharing',
      skip: skipPremium, (tester) async {
    await _initialize(tester);
    final order = ValueNotifier(_below);
    addTearDown(order.dispose);
    await tester.pumpWidget(_host(GlassBackdropGroup(
      child: Center(
        child: ValueListenableBuilder(
          valueListenable: order,
          builder: (context, order, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final paintOrder in [order, _above])
                SizedBox(
                  width: 64,
                  height: 56,
                  child: AdaptiveGlass(
                    shape: _shape,
                    settings: _settings,
                    quality: GlassQuality.premium,
                    childPaintOrder: paintOrder,
                    child: const ColoredBox(color: _page),
                  ),
                ),
            ],
          ),
        ),
      ),
    )));
    await tester.pumpAndSettle();
    final layers =
        tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().toSet();
    expect(layers, hasLength(2));
    Iterable<BackdropKey?> keys() =>
        layers.map((layer) => layer.debugShaderBackdropKey);
    expect(keys(), [null, null]);
    order.value = _above;
    await tester.pumpAndSettle();
    expect(keys().first, isNotNull);
    expect(keys().last, same(keys().first));
    order.value = _below;
    await tester.pumpAndSettle();
    expect(keys(), [null, null]);
  });

  for (final weight in [1.0, 2.0]) {
    testWidgets(
        'grouped frost reads each child painted below optics (weight: $weight)',
        skip: skipPremium, (tester) async {
      await _initialize(tester);
      final enabled = ValueNotifier(false);
      addTearDown(enabled.dispose);
      final settings = _settings.copyWith(
        frost: 6,
        frostOpacity: 1,
        frostWeight: weight,
      );
      await tester.pumpWidget(_host(ValueListenableBuilder(
        valueListenable: enabled,
        builder: (context, enabled, child) => GlassBackdropGroup(
          enabled: enabled,
          child: child!,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              for (final color in [_page, const Color(0xffecaa24)])
                SizedBox(
                  width: 64,
                  height: 56,
                  child: AdaptiveGlass(
                    shape: _shape,
                    settings: settings,
                    quality: GlassQuality.premium,
                    childPaintOrder: _below,
                    child: ColoredBox(color: color),
                  ),
                ),
            ],
          ),
        ),
      )));
      await tester.pumpAndSettle();
      Future<List<Color>> centers() async => [
            await _pixel(tester, x: 50),
            await _pixel(tester, x: 130),
          ];
      final ungrouped = await centers();
      expect(ungrouped[0], isNot(ungrouped[1]));

      enabled.value = true;
      await tester.pumpAndSettle();
      final layers =
          tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().toSet();
      expect(layers.map((layer) => layer.debugSharesBackdrop), [true, true]);
      // The second frost must see its own child, not the backdrop snapshot
      // taken before that child was painted.
      expect(await centers(), ungrouped);
    });
  }

  testWidgets('capture with blur draws the child once', skip: skipPremium,
      (tester) async {
    await _initialize(tester);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(_background, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(180, 160);
    picture.dispose();
    addTearDown(image.dispose);
    final repaint = ValueNotifier(0);
    addTearDown(repaint.dispose);
    var paints = 0;
    await tester.pumpWidget(_host(_center(LiquidGlassLayer(
      settings: _settings.copyWith(blur: 6),
      captureImage: image,
      child: LiquidGlassBlendGroup(
        child: _grouped(_below,
            CustomPaint(painter: _PaintCounter(repaint, () => paints++))),
      ),
    ))));
    await tester.pumpAndSettle();
    paints = 0;
    repaint.value++;
    await tester.pump();
    expect(paints, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Widget _grouped(GlassChildPaintOrder order, Widget child) =>
    AdaptiveGlass.grouped(
      shape: _shape,
      quality: GlassQuality.premium,
      childPaintOrder: order,
      child: child,
    );

class _PaintCounter extends CustomPainter {
  _PaintCounter(Listenable repaint, this.onPaint) : super(repaint: repaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(covariant _PaintCounter oldDelegate) => false;
}

Widget _center(Widget child) =>
    Center(child: SizedBox(width: 112, height: 104, child: child));

Widget _host(Widget child) => LiquidGlassWidgets.wrap(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(color: _background, child: child),
      ),
    );

Future<void> _initialize(WidgetTester tester) async {
  tester.view.physicalSize = const Size(180, 160);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.runAsync(() => LiquidGlassWidgets.initialize(
        enablePerformanceMonitor: false,
        warmUpMode: GlassWarmUpMode.always,
      ));
}

Future<Color> _pixel(WidgetTester tester, {int x = 90}) async {
  final layer = tester.binding.renderViews.single.debugLayer!;
  return (await tester.runAsync(() async {
    final scene = layer.buildScene(ui.SceneBuilder());
    try {
      final image = await scene.toImage(180, 160);
      try {
        final bytes = (await image.toByteData())!;
        final pixel = bytes.getUint32((80 * 180 + x) * 4);
        return Color((pixel >>> 8) | ((pixel & 0xff) << 24));
      } finally {
        image.dispose();
      }
    } finally {
      scene.dispose();
    }
  }))!;
}

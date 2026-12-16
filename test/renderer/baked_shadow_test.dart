import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_settings.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';

// The light-mode shadow under premium glass is drawn with a saveLayer and a
// blur. While the geometry holds still, the layer draws it once into an image
// and then only draws that image, so a resting surface doesn't pay for the
// blur on every frame the backdrop moves. The image must look the same as the
// shadow drawn live.

const _dpr = 2.0;
const _bounds = Rect.fromLTWH(0, 0, 60, 40);
const _offset = Offset(30, 30);
const _size = Size(120, 110);

RenderLiquidGlassLayer _layer(List<BoxShadow> shadows) =>
    RenderLiquidGlassLayer(
      renderShader: null,
      devicePixelRatio: _dpr,
      settings: const LiquidGlassSettings(),
      shadows: shadows,
      link: GeometryRenderLink(),
    );

/// A stand-in for the geometry matte: an opaque rounded rectangle.
ui.Image _matte() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 120, 80),
      const Radius.circular(40),
    ),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(120, 80);
  picture.dispose();
  return image;
}

Future<Uint8List> _render(void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(_dpr);
  paint(canvas);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(
    (_size.width * _dpr).round(),
    (_size.height * _dpr).round(),
  );
  picture.dispose();
  final bytes = await image.toByteData();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  const shadows = [
    BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 7)),
    BoxShadow(color: Color(0x1A000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  test('draws live while the geometry changes, then bakes it', () {
    final layer = _layer(shadows);
    final first = _matte();
    final second = _matte();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    layer.debugPaintShadows(canvas, _offset, first, _bounds);
    expect(layer.debugBakedShadow, isNull, reason: 'first sight: live');
    layer.debugPaintShadows(canvas, _offset, second, _bounds);
    expect(layer.debugBakedShadow, isNull, reason: 'a new matte: live');
    layer.debugPaintShadows(canvas, _offset, second, _bounds);
    final baked = layer.debugBakedShadow;
    expect(baked, isNotNull, reason: 'the same matte again: baked');

    // The union of the shadows' clips (3 * blurSigma), in whole physical pixels.
    final area = _bounds
        .shift(const Offset(0, 7))
        .inflate((shadows[0].blurSigma * 3).ceil().toDouble())
        .expandToInclude(
          _bounds
              .shift(const Offset(0, 1))
              .inflate((shadows[1].blurSigma * 3).ceil().toDouble()),
        );
    expect(baked!.width, (area.width * _dpr).ceil());
    expect(baked.height, (area.height * _dpr).ceil());

    // Painting again reuses it.
    layer.debugPaintShadows(canvas, _offset, second, _bounds);
    expect(identical(layer.debugBakedShadow, baked), isTrue);

    recorder.endRecording().dispose();
    layer.dispose();
    first.dispose();
    second.dispose();
  });

  test('bakes again when the shadows or the bounds change', () {
    final layer = _layer(shadows);
    final matte = _matte();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    layer
      ..debugPaintShadows(canvas, _offset, matte, _bounds)
      ..debugPaintShadows(canvas, _offset, matte, _bounds);
    final baked = layer.debugBakedShadow;
    expect(baked, isNotNull);

    // Changing bounds drops the stale baked texture and draws live until the
    // new bounds hold still across two frames.
    layer.debugPaintShadows(canvas, _offset, matte, _bounds.inflate(2));
    expect(layer.debugBakedShadow, isNull);

    layer.debugPaintShadows(canvas, _offset, matte, _bounds.inflate(2));
    final rebaked = layer.debugBakedShadow;
    expect(rebaked, isNotNull);
    expect(identical(rebaked, baked), isFalse);

    layer
      ..shadows = const [
        BoxShadow(color: Color(0x40000000), blurRadius: 6),
      ]
      ..debugPaintShadows(canvas, _offset, matte, _bounds.inflate(2));
    expect(layer.debugBakedShadow, isNotNull);
    expect(identical(layer.debugBakedShadow, rebaked), isFalse);

    recorder.endRecording().dispose();
    layer.dispose();
    matte.dispose();
  });

  test(
      'draws live while followed bounds scale every frame, then bakes once still',
      () {
    final layer = _layer(shadows);
    final matte = _matte();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Rest at initial bounds: frame 2 bakes.
    layer
      ..debugPaintShadows(canvas, _offset, matte, _bounds)
      ..debugPaintShadows(canvas, _offset, matte, _bounds);
    expect(layer.debugBakedShadow, isNotNull);

    // Followed press scale keeps the same matte image while scaling bounds
    // every frame: must draw live with zero shadow texture baking.
    late Rect finalBounds;
    for (var step = 1; step <= 10; step++) {
      finalBounds = _bounds.inflate(step * 0.25);
      layer.debugPaintShadows(canvas, _offset, matte, finalBounds);
      expect(
        layer.debugBakedShadow,
        isNull,
        reason: 'step $step: moving followed bounds must not bake a shadow',
      );
    }

    // Holding the final bounds for a second frame bakes once and reuses it.
    layer.debugPaintShadows(canvas, _offset, matte, finalBounds);
    final settled = layer.debugBakedShadow;
    expect(settled, isNotNull);
    layer.debugPaintShadows(canvas, _offset, matte, finalBounds);
    expect(identical(layer.debugBakedShadow, settled), isTrue);

    recorder.endRecording().dispose();
    layer.dispose();
    matte.dispose();
  });

  test('the baked shadow looks like the live one', () async {
    final matte = _matte();
    final live = await _render((canvas) {
      _layer(shadows).debugPaintShadows(canvas, _offset, matte, _bounds);
    });
    // Two paints of the same matte, off screen: the second one bakes.
    final bakedLayer = _layer(shadows);
    final scratch = ui.PictureRecorder();
    final scratchCanvas = Canvas(scratch);
    bakedLayer
      ..debugPaintShadows(scratchCanvas, _offset, matte, _bounds)
      ..debugPaintShadows(scratchCanvas, _offset, matte, _bounds);
    scratch.endRecording().dispose();
    expect(bakedLayer.debugBakedShadow, isNotNull);
    final bakedOnly = await _render((canvas) {
      bakedLayer.debugPaintShadows(canvas, _offset, matte, _bounds);
    });

    var worst = 0;
    var covered = 0;
    for (var i = 0; i < live.length; i++) {
      final d = (live[i] - bakedOnly[i]).abs();
      if (d > worst) worst = d;
      if (i % 4 == 3 && live[i] > 0) covered++;
    }
    expect(covered, greaterThan(1000), reason: 'the shadow drew something');
    expect(worst, lessThanOrEqualTo(1), reason: 'per channel, out of 255');
    matte.dispose();
    bakedLayer.dispose();
  });

  test(
      'analytical RRect shadow matches live matte shadow and keeps interior clear',
      () async {
    final ios27LightShadows = LiquidGlassSettings.ios27Light.shadow!;
    final matte = _matte();
    final rrect = RRect.fromRectAndRadius(_bounds, const Radius.circular(20));
    final shapePath = Path()..addRRect(rrect);

    final live = await _render((canvas) {
      _layer(ios27LightShadows)
          .debugPaintShadows(canvas, _offset, matte, _bounds);
    });
    final analyticalLayer = _layer(ios27LightShadows);
    final analytical = await _render((canvas) {
      analyticalLayer.debugPaintAnalyticalShadows(
        canvas,
        _offset,
        rrect,
        shapePath,
      );
    });

    // Zero baked texture allocated on the analytical path.
    expect(analyticalLayer.debugBakedShadow, isNull);

    // Interior pixels strictly inside the shape must stay completely punched out.
    final widthPx = (_size.width * _dpr).round();
    final cx = ((_offset.dx + _bounds.center.dx) * _dpr).round();
    final cy = ((_offset.dy + _bounds.center.dy) * _dpr).round();
    final centerAlpha = analytical[(cy * widthPx + cx) * 4 + 3];
    expect(centerAlpha, 0, reason: 'interior must remain punched out');

    var worst = 0;
    var covered = 0;
    var totalDiff = 0;
    for (var i = 0; i < live.length; i++) {
      final d = (live[i] - analytical[i]).abs();
      if (d > worst) worst = d;
      if (i % 4 == 3) {
        totalDiff += d;
        if (analytical[i] > 0) covered++;
      }
    }
    final meanAlphaDiff = totalDiff / (live.length / 4);
    expect(covered, greaterThan(1000), reason: 'analytical shadow drew pixels');
    expect(meanAlphaDiff, lessThan(0.25), reason: 'mean alpha diff out of 255');
    // Impeller uses 4x MSAA stencil AA on the 1-px inner cutout edge (covered
    // by the glass rim) vs Skia 256-level AA, giving <= 5/255 worst single px.
    expect(worst, lessThanOrEqualTo(5), reason: 'per channel, out of 255');

    matte.dispose();
    analyticalLayer.dispose();
  });

  test(
      'single-shadow opacity animation reuses one unit-alpha baked texture '
      'and matches live shadow pixels', () async {
    final matte = _matte();
    final layer = _layer(const <BoxShadow>[
      BoxShadow(
        color: Color.fromRGBO(0, 0, 0, 0.05),
        blurRadius: 16,
        offset: Offset(0, 8),
      ),
    ]);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Frame 1: live, Frame 2: bakes unit-alpha shadow texture once.
    layer
      ..debugPaintShadows(canvas, _offset, matte, _bounds)
      ..debugPaintShadows(canvas, _offset, matte, _bounds);
    final baked = layer.debugBakedShadow;
    expect(baked, isNotNull);

    // Simulate a 10-frame GlassMaterializeScope visibility fade (alpha ticks
    // every frame while blurRadius/offset/RGB stay fixed): zero re-bakes.
    for (var step = 1; step <= 10; step++) {
      final alpha = 0.02 * step;
      layer
        ..shadows = <BoxShadow>[
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, alpha),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ]
        ..debugPaintShadows(canvas, _offset, matte, _bounds);
      expect(
        identical(layer.debugBakedShadow, baked),
        isTrue,
        reason: 'step $step must reuse the unit-alpha baked shadow texture',
      );
    }

    // Verify rendered pixels at alpha = 0.14 match live _drawShadows within 1 LSB.
    const testShadow = <BoxShadow>[
      BoxShadow(
        color: Color.fromRGBO(0, 0, 0, 0.14),
        blurRadius: 16,
        offset: Offset(0, 8),
      ),
    ];
    final live = await _render((c) {
      _layer(testShadow).debugPaintShadows(c, _offset, matte, _bounds);
    });
    layer.shadows = testShadow;
    final bakedOut = await _render((c) {
      layer.debugPaintShadows(c, _offset, matte, _bounds);
    });
    expect(identical(layer.debugBakedShadow, baked), isTrue);

    var worst = 0;
    for (var i = 0; i < live.length; i++) {
      final d = (live[i] - bakedOut[i]).abs();
      if (d > worst) worst = d;
    }
    expect(worst, lessThanOrEqualTo(1), reason: 'per channel out of 255');

    recorder.endRecording().dispose();
    matte.dispose();
    layer.dispose();
  });
}

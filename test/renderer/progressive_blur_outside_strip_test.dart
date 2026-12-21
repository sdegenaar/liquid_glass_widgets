import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _size = 300.0;

/// A checkerboard of two-pixel fields, which any blur turns grey.
class _Checkerboard extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    for (var y = 0; y * 2 < size.height; y++) {
      for (var x = y % 2; x * 2 < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * 2, y * 2, 2, 2), black);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The engine runs every blur pass over the whole backdrop, whatever the size
/// of the strip. A strip in the middle of the screen (a composer above the
/// keyboard) has plenty of backdrop past its strong edge, where nothing of the
/// blur is ever shown. The passes must leave it alone instead of blurring it at
/// full strength.
///
/// Needs Impeller (`flutter test --enable-impeller`).
void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  for (final direction in ProgressiveBlurDirection.values) {
    for (final axis in [0, 1]) {
      testWidgets(
        'blurs nothing outside the strip, ${direction.name}, '
        '${axis == 0 ? 'horizontal' : 'vertical'} pass',
        skip: skip,
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(_size, _size);
          addTearDown(tester.view.reset);

          const strip = Rect.fromLTRB(100, 100, 200, 200);
          final program = (await tester.runAsync(
            () => ui.FragmentProgram.fromAsset(
              'shaders/progressive_blur.frag',
            ),
          ))!;
          final shader = program.fragmentShader();
          addTearDown(shader.dispose);
          final uniforms = progressiveBlurUniforms(
            origin: strip.topLeft,
            size: strip.size,
            devicePixelRatio: 1,
            maxSigma: 20,
            falloff: 1.2,
            direction: direction,
            axis: axis.toDouble(),
          );
          for (var i = 0; i < uniforms.length; i++) {
            shader.setFloat(2 + i, uniforms[i]);
          }
          const unbounded = 32768.0;
          for (final (i, value) in const [
            (26, unbounded),
            (27, unbounded),
            (28, 0.0),
            (29, 1.0),
            (30, unbounded),
            (31, unbounded),
            (32, 0.0),
          ]) {
            shader.setFloat(i, value);
          }

          Future<ByteData> capture({required bool filtered}) async {
            final root = GlobalKey();
            Widget page = SizedBox.square(
              dimension: _size,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: CustomPaint(painter: _Checkerboard()),
              ),
            );
            if (filtered) {
              page = ImageFiltered(
                imageFilter: ui.ImageFilter.shader(shader),
                child: page,
              );
            }
            await tester.pumpWidget(RepaintBoundary(key: root, child: page));
            final boundary = root.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = (await tester.runAsync(boundary.toImage))!;
            addTearDown(image.dispose);
            return (await tester.runAsync(
              () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
            ))!;
          }

          final before = await capture(filtered: false);
          final after = await capture(filtered: true);
          // The vertical pass expects the border the engine puts around the
          // result of the horizontal one, and there is none here, so it reads
          // one pixel off at the very edge.
          final outside = strip.inflate(8);
          var changed = 0;
          var blurred = 0;
          for (var y = 2; y < _size - 2; y++) {
            for (var x = 2; x < _size - 2; x++) {
              final i = (y * _size.round() + x) * 4;
              final d = (before.getUint8(i) - after.getUint8(i)).abs();
              final at = Offset(x + 0.5, y + 0.5);
              if (strip.contains(at)) {
                if (d > 64) blurred++;
              } else if (!outside.contains(at) && d > 2) {
                changed++;
              }
            }
          }
          expect(changed, 0, reason: 'pixels changed outside the strip');
          expect(blurred, greaterThan(1000), reason: 'the strip is blurred');
        },
      );
    }
  }
}

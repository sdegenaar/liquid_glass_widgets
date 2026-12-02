import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_blend_group.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final shapeCount in [1, 2]) {
    test('clear lens rim progresses on both axes with $shapeCount shapes',
        () async {
      final program =
          await ui.FragmentProgram.fromAsset(ShaderKeys.blendedGeometry);
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);

      // A 136 × 64 px capsule centered at (80, 48), with 28 px of optical
      // thickness at DPR 3, the native clear indicator's reference scale.
      const width = 160;
      const height = 96;
      const thickness = 28.0;
      final uniforms = <double>[
        160, 96, // geometry size
        1.17, 0, thickness, 0, // optical properties
        shapeCount.toDouble(), 3, // shape count, DPR
        3, 80, 48, 136, 64, 32, 32, // main capsule
        // A separate pill leaves the measured edge unchanged while exercising
        // the blended scene and its non-early-out gradient calculation.
        if (shapeCount == 2) ...[3, 153, 48, 8, 12, 4, 4],
      ];
      for (var i = 0; i < uniforms.length; i++) {
        shader.setFloat(i, uniforms[i]);
      }
      shader.setFloat(8 + LiquidGlassBlendGroup.maxShapesPerLayer * 7, 2);

      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 160, 96),
        ui.Paint()..shader = shader,
      );
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      final image = await picture.toImage(width, height);
      addTearDown(image.dispose);
      final rgba =
          (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;

      // Interior texel centres are offset by 0.5 px; uNativeEdge adds 1 px.
      // Red/green encode the surface normal. Blue must encode the linear distance
      // to the perimeter, saturating only once the full thickness is reached.
      for (final depth in [2, 6, 12, 20, 28]) {
        final expected =
            (255 * ((depth + 1.5) / thickness).clamp(0, 1)).round();
        for (final (x, y) in [(12 + depth, 48), (80, 16 + depth)]) {
          final offset = (y * width + x) * 4;
          expect(rgba.getUint8(offset + 3), 255, reason: 'Interior ($x, $y)');
          expect(
            rgba.getUint8(offset + 2),
            closeTo(expected, 3),
            reason: 'Rim distance at ($x, $y), $depth px in from the edge',
          );
        }
      }
    });
  }
}

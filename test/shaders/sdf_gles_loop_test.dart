// Guards the OpenGL ES bounded SDF loop contract in shaders/sdf.glsl (#616).
//
// PR #590 switched Vulkan's sceneSDF() to a bounded loop calling shapeAt() so
// mobile Vulkan drivers (e.g. Adreno 830) do not inline getShapeSDFGrad() for
// every shape slot across the 5 finite-difference taps. On Flutter 3.50+,
// impellerc compiles kRuntimeStageGLES / kRuntimeStageGLES3 under OpenGL
// semantics (VULKAN is undefined, IMPELLER_TARGET_OPENGLES ->
// LGR_OPENGLES_CAP_SHAPES is defined), so OpenGL ES must share the same
// bounded loop while retaining its 8-shape cap.
//
// Metal (kRuntimeStageMetal) defines neither VULKAN nor
// LGR_OPENGLES_CAP_SHAPES and keeps the unrolled 16-shape fast path.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _body(String source, String signature) {
  final start = source.indexOf(signature);
  expect(start, isNonNegative, reason: '$signature is missing.');
  var depth = 0;
  for (var i = source.indexOf('{', start); i < source.length; i++) {
    if (source[i] == '{') depth++;
    if (source[i] == '}' && --depth == 0) return source.substring(start, i + 1);
  }
  fail('unbalanced braces after $signature');
}

void main() {
  group('sdf.glsl OpenGL ES bounded loop', () {
    final sdf = File('shaders/sdf.glsl').readAsStringSync();

    test(
        'shares shapeAt() bounded loop across VULKAN and LGR_OPENGLES_CAP_SHAPES',
        () {
      expect(
        sdf,
        contains('#if defined(VULKAN) || defined(LGR_OPENGLES_CAP_SHAPES)'),
      );
      expect(sdf, contains('#define LGR_SDF_LOOP_MAX 8'));
      expect(sdf, contains('#define LGR_SDF_LOOP_MAX MAX_SHAPES'));

      final shapeAt = _body(sdf, 'SdfShape shapeAt(');
      expect(shapeAt, contains('#ifdef LGR_OPENGLES_CAP_SHAPES'));
      expect(shapeAt, contains('return SHAPE_AT(49);'));
      expect(shapeAt, contains('return SHAPE_AT(105);'));

      final scene = _body(sdf, 'float sceneSDF(');
      expect(
        scene,
        contains('#if defined(VULKAN) || defined(LGR_OPENGLES_CAP_SHAPES)'),
      );
      expect(scene, contains('for (int i = 1; i < LGR_SDF_LOOP_MAX; ++i)'));
      expect(scene, contains('if (i >= n) break;'));
      expect(scene, contains('SdfShape shape = shapeAt(i);'));
    });

    test('omits unrolled sdfGrad1..sdfGrad15 on loop backends', () {
      final guard = sdf
          .indexOf('#if !defined(VULKAN) && !defined(LGR_OPENGLES_CAP_SHAPES)');
      final grad1 = sdf.indexOf('vec3 sdfGrad1(vec2 p)');
      final grad15 = sdf.indexOf('vec3 sdfGrad15(vec2 p)');
      final end = sdf.indexOf('#endif', grad15);
      expect(guard, isNonNegative);
      expect(grad1, greaterThan(guard));
      expect(grad15, greaterThan(grad1));
      expect(end, greaterThan(grad15));
    });
  });
}

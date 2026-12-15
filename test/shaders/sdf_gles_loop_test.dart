// Guards the unified bounded SDF loop contract in shaders/sdf.glsl and
// 5-tap loop in shaders/liquid_glass_geometry_blended.frag (#616, #650).
//
// PR #590 switched Vulkan's sceneSDF() to a bounded loop calling shapeAt(),
// PR #616 extended it to OpenGL ES (retaining the 8-shape cap), and #650
// unified Metal/SkSL onto the same bounded loop while folding the 5
// finite-difference taps into a single sceneSDF() call site — shrinking the
// compiled Metal geometry shader from 37,107 lines (2.29 MB) to ~1,433 lines
// (~67 KB) without adding separate shader variants.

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
  group('sdf.glsl unified bounded loop (#616, #650)', () {
    final sdf = File('shaders/sdf.glsl').readAsStringSync();
    final geo =
        File('shaders/liquid_glass_geometry_blended.frag').readAsStringSync();

    test(
        'uses shapeAt() bounded loop across all backends while capping OpenGL ES at 8 shapes',
        () {
      expect(sdf, contains('#ifdef LGR_OPENGLES_CAP_SHAPES'));
      expect(sdf, contains('#define LGR_SDF_LOOP_MAX 8'));
      expect(sdf, contains('#define LGR_SDF_LOOP_MAX MAX_SHAPES'));

      final shapeAt = _body(sdf, 'SdfShape shapeAt(');
      expect(shapeAt, contains('#ifdef LGR_OPENGLES_CAP_SHAPES'));
      expect(shapeAt, contains('return SHAPE_AT(49);'));
      expect(shapeAt, contains('return SHAPE_AT(105);'));

      final scene = _body(sdf, 'float sceneSDF(');
      expect(scene, contains('for (int i = 0; i < LGR_SDF_LOOP_MAX; ++i)'));
      expect(scene, contains('if (i >= n) break;'));
      expect(scene, contains('SdfShape shape = shapeAt(i);'));
      expect(
        'getShapeSDFGrad('.allMatches(scene).length,
        1,
        reason: 'sceneSDF must evaluate getShapeSDFGrad at a single call site.',
      );
    });

    test('omits unrolled sdfGrad1..sdfGrad15 on all backends', () {
      expect(sdf, isNot(contains('vec3 sdfGrad1(vec2 p)')));
      expect(sdf, isNot(contains('vec3 sdfGrad15(vec2 p)')));
    });

    test(
        'liquid_glass_geometry_blended.frag folds 5 finite-difference taps into one sceneSDF call',
        () {
      final mainBody =
          _body(geo, 'void main(').replaceAll(RegExp(r'//[^\n]*'), '');
      expect(mainBody, contains('for (int tap = 0; tap < 5; ++tap)'));
      expect(
        'sceneSDF('.allMatches(mainBody).length,
        1,
        reason:
            'main() must call sceneSDF() once inside the 5-tap loop to prevent 5x Metal inlining.',
      );
    });
  });
}

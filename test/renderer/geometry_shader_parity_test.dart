import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';

/// Pixel-level verification of `shaders/liquid_glass_geometry_blended.frag`
/// after unifying the bounded SDF loop, 5-tap gradient loop, and conservative
/// multi-shape `unitGradBound` early-out (#650).
void main() {
  late ui.FragmentProgram geometryProgram;

  setUpAll(() async {
    geometryProgram =
        await ui.FragmentProgram.fromAsset(ShaderKeys.blendedGeometry);
  });

  /// Renders `liquid_glass_geometry_blended.frag` into an RGBA8 buffer of
  /// [width] x [height] physical pixels.
  Future<Uint8List> renderGeometry({
    required int width,
    required int height,
    required double thickness,
    required double blend,
    required double dpr,
    required List<List<double>> shapes,
    double nativeEdge = 1.0,
  }) async {
    final shader = geometryProgram.fragmentShader();
    var idx = 0;
    // location 0: uSize (vec2)
    shader
      ..setFloat(idx++, width.toDouble())
      ..setFloat(idx++, height.toDouble())
      // location 1: uOpticalProps (vec4: unused, unused, thickness, blend)
      ..setFloat(idx++, 0.0)
      ..setFloat(idx++, 0.0)
      ..setFloat(idx++, thickness)
      ..setFloat(idx++, blend)
      // location 2: uShapeSettings (vec2: numShapes, dpr)
      ..setFloat(idx++, shapes.length.toDouble())
      ..setFloat(idx++, dpr);

    // location 3: uShapeData[16 * 7]
    for (var s = 0; s < 16; s++) {
      final slot =
          s < shapes.length ? shapes[s] : const <double>[0, 0, 0, 0, 0, 0, 0];
      for (var k = 0; k < 7; k++) {
        shader.setFloat(idx++, slot[k]);
      }
    }
    // location 115: uNativeEdge
    shader.setFloat(idx++, nativeEdge);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..shader = shader,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    shader.dispose();
    return data!.buffer.asUint8List();
  }

  List<int> px(Uint8List buf, int width, int x, int y) {
    final o = (y * width + x) * 4;
    return [buf[o], buf[o + 1], buf[o + 2], buf[o + 3]];
  }

  group('liquid_glass_geometry_blended.frag parity (#650)', () {
    test(
        'single symmetric squircle encodes flat interior, outward rim normals, and clear exterior',
        () async {
      const w = 240;
      const h = 240;
      final buf = await renderGeometry(
        width: w,
        height: h,
        thickness: 18.0,
        blend: 0.0,
        dpr: 2.0,
        shapes: const [
          // type=1 (squircle), center=(120,120), size=(160,160), rTop=32, rBot=32
          [1.0, 120.0, 120.0, 160.0, 160.0, 32.0, 32.0],
        ],
      );

      // Deep interior (center): normal=(0,0) -> RG≈128, height=1.0 -> B=255, A=255
      final center = px(buf, w, 120, 120);
      expect(center[0], inInclusiveRange(126, 130));
      expect(center[1], inInclusiveRange(126, 130));
      expect(center[2], greaterThanOrEqualTo(253));
      expect(center[3], equals(255));

      // Top rim (x=120, y=44 -> inside top edge y=40): normal points UP (ny < 0 -> G < 120)
      final topRim = px(buf, w, 120, 44);
      expect(topRim[0], inInclusiveRange(124, 132));
      expect(topRim[1], lessThan(110));
      expect(topRim[3], equals(255));

      // Right rim (x=196, y=120 -> inside right edge x=200): normal points RIGHT (nx > 0 -> R > 140)
      final rightRim = px(buf, w, 196, 120);
      expect(rightRim[0], greaterThan(145));
      expect(rightRim[1], inInclusiveRange(124, 132));
      expect(rightRim[3], equals(255));

      // Far exterior (corner): alpha == 0
      final ext = px(buf, w, 4, 4);
      expect(ext[3], equals(0));
    });

    test(
        '2-blob GlassMenu morph blends smoothly with zero seam across multi-shape early-out bounds',
        () async {
      const w = 320;
      const h = 360;
      const thickness = 18.0;
      const blend = 24.0;
      final buf = await renderGeometry(
        width: w,
        height: h,
        thickness: thickness,
        blend: blend,
        dpr: 2.0,
        shapes: const [
          // Blob A (trigger pill at top)
          [1.0, 160.0, 60.0, 72.0, 72.0, 36.0, 36.0],
          // Blob B (large menu body below, overlapping via metaball neck)
          [1.0, 160.0, 210.0, 240.0, 220.0, 32.0, 32.0],
        ],
      );

      // 1. Deep interior of Blob B (past deepBound = max(thickness+pad, 2.25*blend))
      //    must encode exact flat normal (0,0), full height, full alpha.
      final deepCenter = px(buf, w, 160, 230);
      expect(deepCenter[0], inInclusiveRange(126, 130));
      expect(deepCenter[1], inInclusiveRange(126, 130));
      expect(deepCenter[2], greaterThanOrEqualTo(253));
      expect(deepCenter[3], equals(255));

      // 2. Scan horizontally from Blob B's left edge (x=40) into deep interior (x=160)
      //    across the -deepBound boundary (~x=95) and verify zero sudden jump in R/G/B/A.
      for (var x = 44; x < 160; x++) {
        final a = px(buf, w, x, 230);
        final b = px(buf, w, x + 1, 230);
        expect(
          (a[0] - b[0]).abs(),
          lessThanOrEqualTo(18),
          reason:
              'Normal X discontinuity between x=$x ($a) and x=${x + 1} ($b)',
        );
        expect(
          (a[2] - b[2]).abs(),
          lessThanOrEqualTo(20),
          reason: 'Height discontinuity between x=$x ($a) and x=${x + 1} ($b)',
        );
      }

      // 3. Metaball neck between Blob A (bottom y=96) and Blob B (top y=100):
      //    merged interior at (160, 98) must have full foreground alpha.
      final neck = px(buf, w, 160, 98);
      expect(neck[3], equals(255));

      // 4. Far exterior corners (past farBound) must be transparent.
      expect(px(buf, w, 4, 4)[3], equals(0));
      expect(px(buf, w, 315, 4)[3], equals(0));
      expect(px(buf, w, 4, 355)[3], equals(0));
    });

    test(
        '2-slot arrowed popover (squircle + type 4 popoverArrow) renders continuous silhouette',
        () async {
      const w = 260;
      const h = 200;
      final buf = await renderGeometry(
        width: w,
        height: h,
        thickness: 16.0,
        blend: 20.0,
        dpr: 2.0,
        shapes: const [
          // Slot 0: body squircle
          [1.0, 130.0, 118.0, 200.0, 120.0, 32.0, 32.0],
          // Slot 1: top arrow (dir=0=up) protruding above body top (y=58 -> tip y=32)
          [4.0, 130.0, 37.0, 24.0, 28.0, 5.0, 0.0],
        ],
      );

      // Inside body center -> full alpha
      expect(px(buf, w, 130, 118)[3], equals(255));
      // Inside protruding arrow near tip -> non-zero foreground alpha
      expect(px(buf, w, 130, 44)[3], greaterThan(200));
      // Far exterior outside arrow flank -> transparent
      expect(px(buf, w, 30, 20)[3], equals(0));
    });

    test(
        'smooth boolean subtraction (negative type cutouts) carves liquid bridge with continuous normals',
        () async {
      const w = 320;
      const h = 240;
      const blend = 36.0;
      final buf = await renderGeometry(
        width: w,
        height: h,
        thickness: 18.0,
        blend: blend,
        dpr: 2.0,
        shapes: const [
          // Slot 0: positive full-width glass sheet (type=3 roundrect)
          [3.0, 160.0, 120.0, 320.0, 320.0, 0.0, 0.0],
          // Slot 1: left horizontal capsule cutout (type=-3) protruding to x=100
          [-3.0, 10.0, 120.0, 180.0, 44.0, 22.0, 22.0],
          // Slot 2: right horizontal capsule cutout (type=-3) protruding to x=220
          [-3.0, 310.0, 120.0, 180.0, 44.0, 22.0, 22.0],
        ],
      );

      // 1. Center bridge (x=160, y=120) between the two cutouts must be solid glass.
      expect(px(buf, w, 160, 120)[3], equals(255));
      // 2. Top & bottom slabs (x=160, y=30 and y=210) must be solid flat glass.
      expect(px(buf, w, 160, 30)[3], equals(255));
      expect(px(buf, w, 160, 210)[3], equals(255));
      // 3. Inside left & right carved teardrop pockets must be transparent.
      expect(px(buf, w, 40, 120)[3], equals(0));
      expect(px(buf, w, 280, 120)[3], equals(0));
      // 4. Glass rim right past left teardrop apex (x=104, y=120) must have
      //    outward normal pointing LEFT into the void (nx < 0 -> R < 115).
      final leftApexRim = px(buf, w, 104, 120);
      expect(leftApexRim[3], equals(255));
      expect(leftApexRim[0], lessThan(115));
      // 5. Glass rim right past right teardrop apex (x=216, y=120) must have
      //    outward normal pointing RIGHT into the void (nx > 0 -> R > 140).
      final rightApexRim = px(buf, w, 216, 120);
      expect(rightApexRim[3], equals(255));
      expect(rightApexRim[0], greaterThan(140));
      // 6. Smooth fillet corner at (x=10, y=90) — carved away into rounded corner
      //    (above y=98 flat cutout top, near x=0 wall -> alpha < 255).
      expect(px(buf, w, 4, 92)[3], lessThan(128));
    });

    test('solo cutout shape without any positive shape renders transparent',
        () async {
      const w = 120;
      const h = 120;
      final buf = await renderGeometry(
        width: w,
        height: h,
        thickness: 16.0,
        blend: 20.0,
        dpr: 2.0,
        shapes: const [
          [-3.0, 60.0, 60.0, 60.0, 60.0, 16.0, 16.0],
        ],
      );
      expect(px(buf, w, 60, 60)[3], equals(0));
    });
  });
}

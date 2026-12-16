// The iOS 27 hairline outline is thinner than a physical pixel below 3x.
// Thresholded at the pixel centres, it broke into dots along curved edges on
// 1x and 2x displays: some edge pixels landed on the line and their
// neighbours missed it. These tests pin the box-filtered line that replaced
// it, and where geometry mattes are rasterized shape by shape.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_face_optics.dart';
import 'package:liquid_glass_widgets/src/engine/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';

void main() {
  group('standard glass hairline at 1x', () {
    testWidgets('a round button keeps an even outline all the way round',
        (tester) async {
      LightweightLiquidGlass.resetForTesting();
      addTearDown(LightweightLiquidGlass.resetForTesting);
      await tester.runAsync(LightweightLiquidGlass.preWarm);

      const size = 46.0; // the round chrome button of a typical app bar
      const canvas = 64;
      const paper = Color(0xFFF1EDE6);
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: boundaryKey,
            child: Container(
              width: canvas.toDouble(),
              height: canvas.toDouble(),
              color: paper,
              alignment: Alignment.center,
              child: const LightweightLiquidGlass(
                shape: LiquidRoundedSuperellipse(borderRadius: size / 2),
                settings: LiquidGlassSettings.ios27Light,
                child: SizedBox(width: size, height: size),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();

      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final pixels = (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data;
      }))!;
      double luma(int x, int y) {
        final o = (y * canvas + x) * 4;
        return 0.299 * pixels.getUint8(o) +
            0.587 * pixels.getUint8(o + 1) +
            0.114 * pixels.getUint8(o + 2);
      }

      // The darkest grey on each of 360 radial lines across the rim. An even
      // outline changes little from one angle to the next; a dotted one
      // jumps between the line's grey and the glass on every few degrees.
      const centre = canvas / 2;
      const radius = size / 2;
      final darkest = <double>[];
      for (var deg = 0; deg < 360; deg++) {
        final t = deg * math.pi / 180;
        var lowest = 255.0;
        for (var d = radius - 3; d <= radius + 1; d += 0.25) {
          final x = (centre + d * math.cos(t)).floor();
          final y = (centre + d * math.sin(t)).floor();
          lowest = math.min(lowest, luma(x, y));
        }
        darkest.add(lowest);
      }
      var jump = 0.0;
      for (var i = 0; i < 360; i++) {
        jump += (darkest[i] - darkest[(i + 1) % 360]).abs();
      }
      jump /= 360;

      // There is an outline to measure in the first place.
      final mean = darkest.reduce((a, b) => a + b) / 360;
      expect(mean, lessThan(luma(2, 2) - 8), reason: 'no visible outline');
      // Measured: 2.8 with the box-filtered line, 6.0 with the thresholded
      // one it replaced.
      expect(jump, lessThan(4.0), reason: 'outline breaks into dots');
      expect(tester.takeException(), isNull);
    });
  });

  group('premium glass hairline', () {
    Future<ByteData> renderPremiumOverPaper({
      required int width,
      required int height,
      required double dpr,
      required double shapeWidthLogical,
      required double shapeHeightLogical,
      required double radiusLogical,
    }) async {
      const settings = LiquidGlassSettings.ios27Light;
      const paper = Color(0xFFF1EDE6);
      final scale = dpr / 3.0;
      final shortest = math.min(shapeWidthLogical, shapeHeightLogical);
      final face = resolveGlassFaceOptics(settings, shortest);

      final geoProgram =
          await ui.FragmentProgram.fromAsset(ShaderKeys.blendedGeometry);
      final geoShader = geoProgram.fragmentShader();
      final renderProgram =
          await ui.FragmentProgram.fromAsset(ShaderKeys.liquidGlassRender);
      final renderShader = renderProgram.fragmentShader();

      try {
        // 1. Build the geometry matte for a centred squircle.
        final geoUniforms = <double>[
          width.toDouble(),
          height.toDouble(),
          settings.effectiveRefractiveIndex,
          settings.effectiveChromaticAberration,
          face.effectiveThickness * scale,
          0.0, // blend
          1.0, // numShapes
          dpr,
          1.0, // RawShapeType.squircle
          width / 2.0,
          height / 2.0,
          shapeWidthLogical * dpr,
          shapeHeightLogical * dpr,
          radiusLogical * dpr,
          radiusLogical * dpr,
        ];
        for (var i = 0; i < geoUniforms.length; i++) {
          geoShader.setFloat(i, geoUniforms[i]);
        }
        geoShader.setFloat(
          8 + LiquidGlassBlendGroup.maxShapesPerLayer * 7,
          1.0, // uNativeEdge = frosted native platter
        );

        final geoRec = ui.PictureRecorder();
        Canvas(geoRec).drawRect(
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          Paint()..shader = geoShader,
        );
        final geoPic = geoRec.endRecording();
        final matte = await geoPic.toImage(width, height);
        geoPic.dispose();

        // 2. Solid light paper backdrop image.
        final bgRec = ui.PictureRecorder();
        Canvas(bgRec).drawRect(
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          Paint()..color = paper,
        );
        final bgPic = bgRec.endRecording();
        final backdrop = await bgPic.toImage(width, height);
        bgPic.dispose();

        try {
          // 3. Evaluate liquid_glass_render.frag and composite over paper.
          final gc = settings.effectiveGlassColor;
          final renderUniforms = <double>[
            width.toDouble(), height.toDouble(), // 0..1 uSize
            0.0, 0.0, // 2..3 uGeometryOffset
            width.toDouble(), height.toDouble(), // 4..5 uGeometrySize
            gc.r, gc.g, gc.b, gc.a, // 6..9 uGlassColor
            settings.effectiveRefractiveIndex, // 10
            settings.effectiveChromaticAberration, // 11
            face.effectiveThickness * scale, // 12
            1.0, // 13 uRefractScale
            settings.effectiveLightIntensity, // 14
            settings.effectiveAmbientStrength, // 15
            settings.effectiveSaturation, // 16
            math.cos(settings.lightAngle), // 17 uLightDirection.x
            -math.sin(settings.lightAngle), // 18 uLightDirection.y
            settings.effectiveWhitenStrength, // 19
            settings.whitenGated ? 1.0 : 0.0, // 20
            settings.pinchStrength, // 21
            0.0, 0.0, 0.0, 0.0, // 22..25 uBackgroundFallback
            0.0, 0.0, // 26..27 uCaptureOffset
            settings.effectiveAmbientRim * scale, // 28
            settings.effectiveFresnelStrength, // 29
            scale, // 30 dprScale
            settings.effectiveEdgeAbsorption, // 31
            0.0, // 32 uPlatformViewMode
            0.0, // 33 uBodyMode (adaptive)
            0.0, 0.0, 0.0, // 34..36 touch
            settings.effectiveRimShade, // 37
            settings.effectiveRimLight, // 38
            settings.rimShadeEnds, // 39
            1.0, // 40 uLensModel (paraxial)
            0.0, 0.0, 0.0, 1.0, // 41..44 uFrost (no-op over uniform backdrop)
            0.0, // 45 uBodyShade
            0.0, 0.0, 0.0, 0.0, // 46..49 uNativeLens
            0.0, 0.0, 1.0, 0.0, // 50..53 uNativeAberration (hwBilinear=1)
            face.faceBlack, face.faceWhite, face.faceMaxLuma,
            face.faceFillAlpha, // 54..57 uFace
            face.faceChroma, face.bleedStrength, face.bleedSign,
            face.lumaBracketTint, // 58..61 uFaceExtra
          ];
          for (var i = 0; i < renderUniforms.length; i++) {
            renderShader.setFloat(i, renderUniforms[i]);
          }
          renderShader
            ..setImageSampler(0, backdrop)
            ..setImageSampler(1, matte);

          final outRec = ui.PictureRecorder();
          final outCanvas = Canvas(outRec);
          final rect = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
          outCanvas
            ..drawRect(rect, Paint()..color = paper)
            ..drawRect(rect, Paint()..shader = renderShader);
          final outPic = outRec.endRecording();
          final outImage = await outPic.toImage(width, height);
          outPic.dispose();
          final bytes =
              (await outImage.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          outImage.dispose();
          return bytes;
        } finally {
          backdrop.dispose();
          matte.dispose();
        }
      } finally {
        geoShader.dispose();
        renderShader.dispose();
      }
    }

    test('1x round button keeps an even outline all the way round', () async {
      const size = 46.0;
      const canvas = 64;
      final pixels = await renderPremiumOverPaper(
        width: canvas,
        height: canvas,
        dpr: 1.0,
        shapeWidthLogical: size,
        shapeHeightLogical: size,
        radiusLogical: size / 2,
      );
      double luma(int x, int y) {
        final o = (y * canvas + x) * 4;
        return 0.299 * pixels.getUint8(o) +
            0.587 * pixels.getUint8(o + 1) +
            0.114 * pixels.getUint8(o + 2);
      }

      const centre = canvas / 2;
      const radius = size / 2;
      final darkest = <double>[];
      for (var deg = 0; deg < 360; deg++) {
        final t = deg * math.pi / 180;
        var lowest = 255.0;
        for (var d = radius - 3; d <= radius + 2; d += 0.25) {
          final x = (centre + d * math.cos(t)).floor();
          final y = (centre + d * math.sin(t)).floor();
          lowest = math.min(lowest, luma(x, y));
        }
        darkest.add(lowest);
      }
      var jump = 0.0;
      for (var i = 0; i < 360; i++) {
        jump += (darkest[i] - darkest[(i + 1) % 360]).abs();
      }
      jump /= 360;

      final mean = darkest.reduce((a, b) => a + b) / 360;
      expect(mean, lessThan(luma(2, 2) - 8), reason: 'no visible outline');
      expect(jump, lessThan(6.5), reason: 'premium outline breaks into dots');
    });

    test(
        '3x hairline keeps its position and ~1.4 px width without bleeding inward',
        () async {
      // 40 x 40 pt pill at 3x (120 x 120 px) centred in a 160 x 160 px canvas.
      // Left straight edge sits at x = 20 px; uNativeEdge expands 1 px outward
      // so the silhouette starts at x = 19 px and interior progresses rightward.
      const canvas = 160;
      final pixels = await renderPremiumOverPaper(
        width: canvas,
        height: canvas,
        dpr: 3.0,
        shapeWidthLogical: 40.0,
        shapeHeightLogical: 40.0,
        radiusLogical: 10.0,
      );
      double luma(int x, int y) {
        final o = (y * canvas + x) * 4;
        return 0.299 * pixels.getUint8(o) +
            0.587 * pixels.getUint8(o + 1) +
            0.114 * pixels.getUint8(o + 2);
      }

      const midY = canvas ~/ 2;
      final paperLuma = luma(2, midY);
      // Sample across the left edge (across the vertical light axis where
      // rimShade is at full strength: ~80/255 below paper).
      final edgeLum = <int, double>{
        for (var x = 17; x <= 26; x++) x: luma(x, midY),
      };
      // The hairline darkens the rim pixel sharply relative to paper...
      final minRimLuma = edgeLum.values.reduce(math.min);
      expect(
        minRimLuma,
        lessThan(paperLuma - 45),
        reason: 'expected full-strength 3x hairline across the light axis',
      );
      // ...and clears within ~2 px inward (x = 22 is >= 2.5 px inside edgePad)
      // so the glass body stays brighter than paper instead of bleeding grey.
      expect(
        luma(23, midY),
        greaterThan(paperLuma - 5),
        reason: '3x hairline bled too far into the glass face',
      );
    });
  });

  group('separately rasterized geometry mattes', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    for (final platform in TargetPlatform.values) {
      // Only on macOS, and there only where the engine runs Impeller.
      final expected = platform == TargetPlatform.macOS &&
          ui.ImageFilter.isShaderFilterSupported;
      test('${platform.name}: ${expected ? 'on' : 'off'}', () {
        debugDefaultTargetPlatformOverride = platform;
        expect(rasterizeGeometryMattesSeparately, expected);
      });
    }
  });
}

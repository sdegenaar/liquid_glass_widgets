// Pixel-level regression tests for iOS 27 CoreAnimation glassBackground rim
// refraction (inner dome profile, refracted bevel cloud, and outer rim color
// pickup) evaluated directly through liquid_glass_geometry_blended.frag +
// liquid_glass_render.frag.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_face_optics.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';

Future<ByteData> _renderPlatter({
  required LiquidGlassSettings settings,
  required int width,
  required int height,
  required double dpr,
  required double shapeWidthLogical,
  required double shapeHeightLogical,
  required void Function(Canvas canvas, Size size) paintBackdrop,
  bool hardwareBilinear = true,
}) async {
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
    final radiusLogical = shortest / 2.0;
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
    // - **iOS 26:** Single-pass full-shape low-blur (`effectiveFrostOpacity = 1.0`,
    //   `frostWeight = 1.0`, zero `FrostRows` and zero `_weightLayerHandle`).
    final isFrosted = settings.frost > 0.0;
    final isFullShapeFrost = isFrosted && face.effectiveFrostOpacity >= 0.999;
    geoShader.setFloat(
      8 + LiquidGlassBlendGroup.maxShapesPerLayer * 7,
      isFrosted ? 1.0 : 2.0, // uNativeEdge = 1 frosted platter, 2 clear lens
    );

    final geoRec = ui.PictureRecorder();
    Canvas(geoRec).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..shader = geoShader,
    );
    final geoPic = geoRec.endRecording();
    final matte = await geoPic.toImage(width, height);
    geoPic.dispose();

    // Synthesize Pass-1 backdrop texture:
    // - Frosted platters: interleaved even (sharp) + odd (Pass-1b cloud blur)
    // - Clear glass (frost == 0): Pass-1a blur directly (settings.effectiveBlur)
    final sharpRec = ui.PictureRecorder();
    final sharpCanvas = Canvas(sharpRec)..scale(dpr);
    paintBackdrop(sharpCanvas, Size(width / dpr, height / dpr));
    final sharpPic = sharpRec.endRecording();
    final sharpImage = await sharpPic.toImage(width, height);
    sharpPic.dispose();

    final ui.Image backdrop;
    if (isFullShapeFrost) {
      // Full-shape single-pass frost (iOS 26 / large iOS 27 cards): Pass 1b
      // blurs only inside the shape clip path (no FrostRows odd-row stripes).
      final blurRec = ui.PictureRecorder();
      Canvas(blurRec).drawImage(
        sharpImage,
        Offset.zero,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: face.effectiveFrostSigma * dpr,
            sigmaY: face.effectiveFrostSigma * dpr,
          ),
      );
      final blurPic = blurRec.endRecording();
      final blurImage = await blurPic.toImage(width, height);
      blurPic.dispose();

      final shapeRect = Rect.fromCenter(
        center: Offset(width / 2.0, height / 2.0),
        width: shapeWidthLogical * dpr,
        height: shapeHeightLogical * dpr,
      );
      final shapeRRect = RRect.fromRectAndRadius(
        shapeRect,
        Radius.circular(radiusLogical * dpr),
      );
      final compRec = ui.PictureRecorder();
      Canvas(compRec)
        ..drawImage(sharpImage, Offset.zero, Paint())
        ..save()
        ..clipRRect(shapeRRect)
        ..drawImage(blurImage, Offset.zero, Paint())
        ..restore();
      final compPic = compRec.endRecording();
      backdrop = await compPic.toImage(width, height);
      compPic.dispose();
      sharpImage.dispose();
      blurImage.dispose();
    } else if (isFrosted) {
      final blurRec = ui.PictureRecorder();
      Canvas(blurRec).drawImage(
        sharpImage,
        Offset.zero,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: face.effectiveFrostSigma * dpr,
            sigmaY: face.effectiveFrostSigma * dpr,
          ),
      );
      final blurPic = blurRec.endRecording();
      final blurImage = await blurPic.toImage(width, height);
      blurPic.dispose();

      final interleavedRec = ui.PictureRecorder();
      final ic = Canvas(interleavedRec)
        ..drawImage(sharpImage, Offset.zero, Paint());
      final oddPath = Path();
      for (var y = 1; y < height; y += 2) {
        oddPath.addRect(Rect.fromLTWH(0, y.toDouble(), width.toDouble(), 1));
      }
      ic
        ..save()
        ..clipPath(oddPath)
        ..drawImage(blurImage, Offset.zero, Paint())
        ..restore();
      final interleavedPic = interleavedRec.endRecording();
      backdrop = await interleavedPic.toImage(width, height);
      interleavedPic.dispose();
      sharpImage.dispose();
      blurImage.dispose();
    } else {
      final blurSigma = settings.effectiveBlur * dpr;
      final blurRec = ui.PictureRecorder();
      Canvas(blurRec).drawImage(
        sharpImage,
        Offset.zero,
        blurSigma > 0.0
            ? (Paint()
              ..imageFilter = ui.ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
              ))
            : Paint(),
      );
      final blurPic = blurRec.endRecording();
      backdrop = await blurPic.toImage(width, height);
      blurPic.dispose();
      sharpImage.dispose();
    }

    try {
      final gc = settings.effectiveGlassColor;
      final ghostSigma = settings.effectiveBlur * dpr;
      final renderUniforms = <double>[
        width.toDouble(), height.toDouble(), // 0..1 uSize
        0.0, 0.0, // 2..3 uGeometryOffset
        width.toDouble(), height.toDouble(), // 4..5 uGeometrySize
        gc.r, gc.g, gc.b, gc.a, // 6..9 uGlassColor
        settings.effectiveRefractiveIndex, // 10
        settings.effectiveChromaticAberration, // 11
        face.effectiveThickness * scale, // 12
        face.effectiveRefractScale, // 13 uRefractScale
        settings.effectiveLightIntensity, // 14
        settings.effectiveAmbientStrength, // 15
        settings.effectiveSaturation, // 16
        math.cos(settings.lightAngle), // 17
        -math.sin(settings.lightAngle), // 18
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
        settings.bodyMode == GlassBodyMode.clear ? 1.0 : 0.0, // 33 uBodyMode
        0.0, 0.0, 0.0, // 34..36 touch
        settings.effectiveRimShade, // 37
        settings.effectiveRimLight, // 38
        settings.rimShadeEnds, // 39
        1.0, // 40 uLensModel (paraxial)
        isFrosted ? face.effectiveFrostOpacity : 0.0, // 41 uFrost.x
        settings.frostClamp, // 42 uFrost.y
        ghostSigma, // 43 uFrost.z
        settings.blurWeight, // 44 uFrost.w
        settings.effectiveBodyShade, // 45 uBodyShade
        0.0, 0.0, 0.0, 0.0, // 46..49 uNativeLens
        0.0, 0.0, hardwareBilinear ? 1.0 : 0.0, 0.0, // 50..53 uNativeAberration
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
      Canvas(outRec).drawRect(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..shader = renderShader,
      );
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      '62 pt iOS 27 tab-bar platter refracts s=16 pt interior step into a ~2.9 pt inverted rim band',
      () async {
    // 140 x 100 pt canvas at 3x (420 x 300 px) with a centred 120 x 62 pt
    // capsule (top = 19 pt, bottom = 81 pt). A white block sits inside the
    // right half at d in [16, 40] pt from the bottom edge; the left half stays
    // pure black as the clean baseline reference.
    const dpr = 3.0;
    const wPt = 140.0;
    const wPx = 420;
    const hPx = 300;
    const bottomPt = 81.0;

    final pixels = await _renderPlatter(
      settings: LiquidGlassSettings.ios27Dark,
      width: wPx,
      height: hPx,
      dpr: dpr,
      shapeWidthLogical: 120.0,
      shapeHeightLogical: 62.0,
      paintBackdrop: (canvas, size) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFF000000),
        );
        // White step on right half starting 16 pt above the bottom rim.
        canvas.drawRect(
          const Rect.fromLTRB(wPt / 2, bottomPt - 40.0, wPt, bottomPt - 16.0),
          Paint()..color = const Color(0xFFFFFFFF),
        );
      },
    );

    double luma(int x, int y) {
      final o = (y * wPx + x) * 4;
      return 0.2126 * pixels.getUint8(o) +
          0.7152 * pixels.getUint8(o + 1) +
          0.0722 * pixels.getUint8(o + 2);
    }

    // Sample straight-edge interior columns away from the split and end caps.
    const xRef = 50 * 3; // pure black reference column
    const xStep = 90 * 3; // s = 16 pt column
    const bottomPx = 81 * 3;

    // Inside the inverted rim band (d = 2.0 pt, well past the old ~1.0 pt
    // paraxial t^2 limit), the refracted white block must read brightly.
    final bandDiff = luma(xStep, bottomPx - 6) - luma(xRef, bottomPx - 6);
    expect(bandDiff, greaterThan(30.0));

    // Locate the inverted rim edge (steepest drop in diff going inward from
    // the rim) and verify it tracks native iOS 27's measured d = 2.94 pt
    // within 0.6 pt (old t^2 model landed at ~1.0 pt).
    var bestGrad = 0.0;
    var bestIdx = -1;
    final diffs = List<double>.generate(36, (dPx) {
      final y = bottomPx - 1 - dPx;
      return luma(xStep, y) - luma(xRef, y);
    });
    for (var k = 2; k < 30; k++) {
      final g = diffs[k - 1] - diffs[k + 1];
      if (g > bestGrad) {
        bestGrad = g;
        bestIdx = k;
      }
    }
    final dRimPt = (bestIdx + 0.5) / dpr;
    expect(dRimPt, inInclusiveRange(2.3, 3.6));
  });

  for (final dpr in [2.0, 3.0]) {
    test(
        'iOS 27 outer refraction at ${dpr.toInt()}x DPR picks up vivid color at 4 pt / 8 pt gaps and stays zero at 16 pt',
        () async {
      // 200 x 110 pt canvas with a centred 180 x 62 pt capsule
      // (top = 24 pt, bottom = 86 pt) and 3 vivid blue blocks above the top
      // edge at gaps 4 pt, 8 pt, and 16 pt.
      final wPx = (200 * dpr).round();
      final hPx = (110 * dpr).round();
      const topPt = 24.0;

      final pixels = await _renderPlatter(
        settings: LiquidGlassSettings.ios27Dark,
        width: wPx,
        height: hPx,
        dpr: dpr,
        shapeWidthLogical: 180.0,
        shapeHeightLogical: 62.0,
        paintBackdrop: (canvas, size) {
          canvas.drawRect(
            Offset.zero & size,
            Paint()..color = const Color(0xFF000000),
          );
          final blue = Paint()..color = const Color(0xFF0094FF);
          // Block 1 (x = 40..80): gap = 4 pt
          canvas.drawRect(const Rect.fromLTRB(40, 0, 80, topPt - 4.0), blue);
          // Block 2 (x = 85..125): gap = 8 pt
          canvas.drawRect(const Rect.fromLTRB(85, 0, 125, topPt - 8.0), blue);
          // Block 3 (x = 130..170): gap = 16 pt
          canvas.drawRect(const Rect.fromLTRB(130, 0, 170, topPt - 16.0), blue);
        },
      );

      int blueMinusRed(int xPt, int dPx) {
        final x = (xPt * dpr).round();
        final y = (topPt * dpr).round() + dPx;
        final o = (y * wPx + x) * 4;
        return pixels.getUint8(o + 2) - pixels.getUint8(o);
      }

      // At d = 0 px inside the logical top edge:
      //   gap 4 pt & gap 8 pt pick up vivid cyan-blue outer refraction
      //   gap 16 pt stays completely neutral (<= 2 LSB) at both d = 0 and d = -1.
      expect(blueMinusRed(60, 0), greaterThan(110));
      expect(blueMinusRed(105, 0), greaterThan(110));
      expect(blueMinusRed(150, 0), lessThanOrEqualTo(2));
      expect(blueMinusRed(150, -1), lessThanOrEqualTo(2));
    });
  }

  for (final dpr in [2.0, 3.0]) {
    test(
        'ios27Clear matches CoreAnimation dome law across heights (44/62/120 pt) at ${dpr.toInt()}x DPR with zero outer-rim pickup',
        () async {
      // Live iOS 27.0 CoreAnimation .clear measurements:
      //   h = 44 pt, s = 16 pt -> d_edge = 2.33 pt
      //   h = 62 pt, s = 22 pt -> d_edge = 3.02 pt
      //   h = 120 pt, s = 22 pt -> d_edge = 6.63 pt
      const cases = <(double hPt, double stepPt, double minPt, double maxPt)>[
        (44.0, 16.0, 1.9, 2.7),
        (62.0, 22.0, 2.6, 3.4),
        (120.0, 22.0, 6.0, 7.2),
      ];

      for (final (hPt, stepPt, minPt, maxPt) in cases) {
        final wPt = math.max(180.0, hPt + 120.0);
        final canvasHPt = hPt + 36.0;
        final wPx = (wPt * dpr).round();
        final hPx = (canvasHPt * dpr).round();
        final bottomPt = (canvasHPt + hPt) / 2.0;
        final topPt = (canvasHPt - hPt) / 2.0;

        final pixels = await _renderPlatter(
          settings: LiquidGlassSettings.ios27Clear,
          width: wPx,
          height: hPx,
          dpr: dpr,
          shapeWidthLogical: wPt - 20.0,
          shapeHeightLogical: hPt,
          paintBackdrop: (canvas, size) {
            canvas.drawRect(
              Offset.zero & size,
              Paint()..color = const Color(0xFF000000),
            );
            // White step on right half starting stepPt above bottom rim.
            canvas.drawRect(
              Rect.fromLTRB(
                wPt / 2,
                bottomPt - math.min(hPt * 0.75, 48.0),
                wPt,
                bottomPt - stepPt,
              ),
              Paint()..color = const Color(0xFFFFFFFF),
            );
            // Vivid blue block 4 pt above top rim to assert inputRefractionOpacity == 0.
            canvas.drawRect(
              Rect.fromLTRB(wPt * 0.35, 0, wPt * 0.65, topPt - 4.0),
              Paint()..color = const Color(0xFF0094FF),
            );
          },
        );

        double luma(int x, int y) {
          final o = (y * wPx + x) * 4;
          return (0.2126 * pixels.getUint8(o) +
                  0.7152 * pixels.getUint8(o + 1) +
                  0.0722 * pixels.getUint8(o + 2)) /
              255.0;
        }

        // Sample straight-edge interior columns well inside the capsule body.
        final xStep = ((wPt * 0.5 + 16.0) * dpr).round();
        final bottomPx = (bottomPt * dpr).round();
        final maxScanPx = ((stepPt - 2.0) * dpr).round();
        double? dEdgePt;
        for (var dp = 1; dp < maxScanPx - 1; dp++) {
          final l0 = luma(xStep, bottomPx - 1 - dp);
          final l1 = luma(xStep, bottomPx - 2 - dp);
          if (l0 >= 0.585 && l1 < 0.585) {
            final frac = (l0 - 0.585) / math.max(l0 - l1, 1e-6);
            dEdgePt = (dp + 0.5 + frac) / dpr;
            break;
          }
        }
        expect(
          dEdgePt,
          isNotNull,
          reason: 'h=$hPt s=$stepPt @ ${dpr}x should invert into rim band',
        );
        expect(
          dEdgePt!,
          inInclusiveRange(minPt, maxPt),
          reason: 'h=$hPt s=$stepPt @ ${dpr}x',
        );

        // Native .clear sets inputRefractionOpacity = 0.0: zero exterior blue
        // pickup at 4 pt gap above top rim.
        final xMid = (wPt * 0.5 * dpr).round();
        final yTop = (topPt * dpr).round();
        final oTop = (yTop * wPx + xMid) * 4;
        final bMinusR = pixels.getUint8(oTop + 2) - pixels.getUint8(oTop);
        expect(bMinusR, lessThanOrEqualTo(2), reason: 'h=$hPt @ ${dpr}x');
      }
    });
  }

  test(
      '62 pt ios26Dark matches live iOS 26.0 dome refraction (-0.80h) and outer pickup (0 at 16 pt)',
      () async {
    const dpr = 3.0;
    const wPx = 600;
    const hPx = 330;
    const topPt = 24.0;
    const bottomPt = 86.0;

    final pixels = await _renderPlatter(
      settings: LiquidGlassSettings.ios26Dark,
      width: wPx,
      height: hPx,
      dpr: dpr,
      shapeWidthLogical: 180.0,
      shapeHeightLogical: 62.0,
      paintBackdrop: (canvas, size) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFF000000),
        );
        // White step on right half starting 22 pt above bottom rim.
        // Live iOS 26.0 (B=15.5, A=49.6) inverts s=22 pt to d_edge ~3.3 pt.
        canvas.drawRect(
          const Rect.fromLTRB(100, bottomPt - 46.0, 200, bottomPt - 22.0),
          Paint()..color = const Color(0xFFFFFFFF),
        );
        final blue = Paint()..color = const Color(0xFF0094FF);
        // Vivid blue blocks at gap 4 pt & gap 16 pt above top rim.
        canvas.drawRect(const Rect.fromLTRB(40, 0, 80, topPt - 4.0), blue);
        canvas.drawRect(const Rect.fromLTRB(130, 0, 170, topPt - 16.0), blue);
      },
    );

    double luma(int x, int y) {
      final o = (y * wPx + x) * 4;
      return 0.2126 * pixels.getUint8(o) +
          0.7152 * pixels.getUint8(o + 1) +
          0.0722 * pixels.getUint8(o + 2);
    }

    const xRef = 55 * 3;
    const xStep = 140 * 3;
    const bottomPx = 86 * 3;
    var bestGrad = 0.0;
    var bestIdx = -1;
    final diffs = List<double>.generate(36, (dPx) {
      final y = bottomPx - 1 - dPx;
      return luma(xStep, y) - luma(xRef, y);
    });
    for (var k = 2; k < 30; k++) {
      final g = diffs[k - 1] - diffs[k + 1];
      if (g > bestGrad) {
        bestGrad = g;
        bestIdx = k;
      }
    }
    final dRimPt = (bestIdx + 0.5) / dpr;
    expect(dRimPt, inInclusiveRange(2.8, 4.1));

    int blueMinusRed(int xPt, int dPx) {
      final x = xPt * 3;
      final y = (topPt * 3).round() + dPx;
      final o = (y * wPx + x) * 4;
      return pixels.getUint8(o + 2) - pixels.getUint8(o);
    }

    expect(blueMinusRed(60, 0), greaterThan(70));
    expect(blueMinusRed(150, 0), lessThanOrEqualTo(2));
  });

  for (final dpr in [2.0, 3.0]) {
    for (final hwBilinear in [true, false]) {
      test(
          'iOS 27 Dark curved rim over white-on-black text stays smooth without speckling (#718) '
          'at ${dpr.toInt()}x DPR (hwBilinear=$hwBilinear)', () async {
        // 160 x 100 pt canvas with a centred 110 x 48 pt capsule (curved
        // end caps) floating over dense high-contrast white-on-black text-like
        // strokes (#FFFFFF on #000000) placed 2..16 pt outside the silhouette.
        const wPt = 160.0;
        const hPt = 100.0;
        const capWPt = 110.0;
        const capHPt = 48.0;
        final wPx = (wPt * dpr).round();
        final hPx = (hPt * dpr).round();

        final pixels = await _renderPlatter(
          settings: LiquidGlassSettings.ios27Dark,
          width: wPx,
          height: hPx,
          dpr: dpr,
          shapeWidthLogical: capWPt,
          shapeHeightLogical: capHPt,
          hardwareBilinear: hwBilinear,
          paintBackdrop: (canvas, size) {
            canvas.drawRect(
              Offset.zero & size,
              Paint()..color = const Color(0xFF000000),
            );
            final white = Paint()..color = const Color(0xFFFFFFFF);
            for (var row = 6.0; row < hPt - 6.0; row += 10.0) {
              for (var col = 6.0; col < wPt - 6.0; col += 5.0) {
                canvas.drawRect(Rect.fromLTWH(col, row, 1.5, 6.0), white);
              }
            }
            // Keep a 2 pt black moat around the capsule so only outer rim
            // refraction (no direct hairline stroke overlap) acts on the rim.
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: const Offset(wPt / 2.0, hPt / 2.0),
                  width: capWPt + 4.0,
                  height: capHPt + 4.0,
                ),
                const Radius.circular((capHPt + 4.0) / 2.0),
              ),
              Paint()..color = const Color(0xFF000000),
            );
          },
        );

        double luma(int x, int y) {
          final o = (y * wPx + x) * 4;
          return 0.2126 * pixels.getUint8(o) +
              0.7152 * pixels.getUint8(o + 1) +
              0.0722 * pixels.getUint8(o + 2);
        }

        // Measure radial rim-peak continuity along the top-right curved
        // shoulder: for each scanline row, find the outermost opaque pill
        // pixel (alpha >= 245) and take the peak luma inside the outer 1 pt
        // rim band [xEdge - dpr .. xEdge].
        final topPy = ((hPt - capHPt) / 2.0 * dpr).round();
        final midPy = (hPt / 2.0 * dpr).round();
        final bandPx = dpr.round();
        final rimPeaks = <double>[];
        for (var y = topPy + bandPx; y <= midPy - (6 * dpr).round(); y++) {
          var xEdge = wPx - 1;
          while (xEdge > wPx ~/ 2 &&
              pixels.getUint8((y * wPx + xEdge) * 4 + 3) < 245) {
            xEdge--;
          }
          if (xEdge > wPx ~/ 2) {
            var rowPeak = 0.0;
            for (var dx = 0; dx <= bandPx; dx++) {
              rowPeak = math.max(rowPeak, luma(xEdge - dx, y));
            }
            rimPeaks.add(rowPeak);
          }
        }
        expect(rimPeaks.length, greaterThan(15));

        var sumJump = 0.0;
        var maxJump = 0.0;
        var maxPeak = 0.0;
        for (var i = 0; i < rimPeaks.length; i++) {
          maxPeak = math.max(maxPeak, rimPeaks[i]);
          if (i > 0) {
            final d = (rimPeaks[i] - rimPeaks[i - 1]).abs();
            sumJump += d;
            maxJump = math.max(maxJump, d);
          }
        }
        final meanJump = sumJump / (rimPeaks.length - 1);

        // Pre-filtered outerColor suppresses white-on-black stroke speckling
        // (1-tap floor(x) jumped >115 LSB between adjacent curved rows with
        // >20 LSB mean jump and >170 LSB raw white spikes).
        expect(
          meanJump,
          lessThan(13.0),
          reason:
              'curved rim mean jump too high (mean=$meanJump, max=$maxJump, '
              'peak=$maxPeak @ ${dpr.toInt()}x hw=$hwBilinear)',
        );
        expect(
          maxJump,
          lessThan(58.0),
          reason: 'curved rim max jump too high (mean=$meanJump, max=$maxJump, '
              'peak=$maxPeak @ ${dpr.toInt()}x hw=$hwBilinear)',
        );
        expect(
          maxPeak,
          lessThan(135.0),
          reason: 'unfiltered white stroke speckle on curved rim '
              '(peak=$maxPeak @ ${dpr.toInt()}x hw=$hwBilinear)',
        );
      });
    }
  }

  test(
      'iOS 27 Dark curved rim keeps outer SDF AA fringe cleanly anti-aliased over pure black (#718)',
      () async {
    // Pure black background isolates the dark-mode lit-lobe rimLight along the
    // curved shoulders (where isDarkLobeRim previously shifted rimOffsetPx to
    // 0.5 px directly onto the outer SDF anti-aliasing fringe).
    const dpr = 3.0;
    const wPt = 140.0;
    const hPt = 90.0;
    const capWPt = 100.0;
    const capHPt = 44.0;
    final wPx = (wPt * dpr).round();
    final hPx = (hPt * dpr).round();

    final pixels = await _renderPlatter(
      settings: LiquidGlassSettings.ios27Dark,
      width: wPx,
      height: hPx,
      dpr: dpr,
      shapeWidthLogical: capWPt,
      shapeHeightLogical: capHPt,
      paintBackdrop: (canvas, size) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFF000000),
        );
      },
    );

    double luma(int x, int y) {
      final o = (y * wPx + x) * 4;
      return 0.2126 * pixels.getUint8(o) +
          0.7152 * pixels.getUint8(o + 1) +
          0.0722 * pixels.getUint8(o + 2);
    }

    int alphaAt(int x, int y) => pixels.getUint8((y * wPx + x) * 4 + 3);

    // Exterior SDF AA fringe pixels (20 <= alpha < 150, excluding tiny alphas
    // subject to 8-bit integer rounding noise) must stay close to the 32/255
    // dark glass body without bright rimLight core spikes.
    var maxFringeLuma = 0.0;
    for (var y = 0; y < hPx; y++) {
      for (var x = 0; x < wPx; x++) {
        final a = alphaAt(x, y);
        if (a >= 20 && a < 150) {
          final unpremulLuma = luma(x, y) * (255.0 / a);
          maxFringeLuma = math.max(maxFringeLuma, unpremulLuma);
        }
      }
    }
    // Without darkRimAaGate, exterior fringe pixels received full core=1.0
    // rimLight (~75+ unpremultiplied luma) on top of the 32/255 dark body.
    expect(
      maxFringeLuma,
      lessThan(42.0),
      reason: 'rimLight bled onto exterior SDF AA fringe (max=$maxFringeLuma)',
    );

    // Confirm the lit top lobe inside the capsule still reaches its native
    // highlight brightness (> 54/255 over the ~32/255 dark body).
    final topY = ((hPt - capHPt) / 2.0 * dpr).round();
    final midX = (wPt / 2.0 * dpr).round();
    final bodyLuma = luma(midX, (hPt / 2.0 * dpr).round());
    var peakLobeLuma = 0.0;
    for (var dPx = 0; dPx <= 3; dPx++) {
      peakLobeLuma = math.max(peakLobeLuma, luma(midX, topY + dPx));
    }
    expect(peakLobeLuma, greaterThan(bodyLuma + 22.0));
  });

  test(
      'iOS 27 Dark curved rim stays smooth when white-on-black text crosses directly behind the capsule (no moat, #718)',
      () async {
    // Mirrors a real dark-mode scrolling text list where crisp white text
    // strokes pass right underneath and across the curved top/bottom capsule
    // shoulders with zero protective moat.
    const dpr = 3.0;
    const wPt = 160.0;
    const hPt = 100.0;
    const capWPt = 110.0;
    const capHPt = 48.0;
    final wPx = (wPt * dpr).round();
    final hPx = (hPt * dpr).round();

    final pixels = await _renderPlatter(
      settings: LiquidGlassSettings.ios27Dark,
      width: wPx,
      height: hPx,
      dpr: dpr,
      shapeWidthLogical: capWPt,
      shapeHeightLogical: capHPt,
      paintBackdrop: (canvas, size) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFF000000),
        );
        final white = Paint()..color = const Color(0xFFFFFFFF);
        for (var y = 6.0; y < hPt - 6.0; y += 12.0) {
          for (var x = 6.0; x < wPt - 6.0; x += 6.0) {
            if ((x ~/ 6) % 5 == 4) continue;
            canvas.drawRect(Rect.fromLTWH(x, y, 1.5, 7.0), white);
            if (((x ~/ 6) + (y ~/ 12)).isEven) {
              canvas.drawRect(Rect.fromLTWH(x, y + 3.0, 3.5, 1.5), white);
            }
          }
        }
      },
    );

    double luma(int x, int y) {
      final o = (y * wPx + x) * 4;
      return 0.2126 * pixels.getUint8(o) +
          0.7152 * pixels.getUint8(o + 1) +
          0.0722 * pixels.getUint8(o + 2);
    }

    // Measure curved top-right and bottom-right lit shoulders (-85..-35 deg
    // and +35..+85 deg) at 0.5 pt inside the logical end-cap arc.
    final cx = (wPt / 2.0 + (capWPt - capHPt) / 2.0) * dpr;
    final cy = (hPt / 2.0) * dpr;
    final rArc = (capHPt / 2.0 - 0.5) * dpr;
    var sumJump = 0.0;
    var maxJump = 0.0;
    var peak = 0.0;
    var steps = 0;
    for (final range in [(-85, -35), (35, 85)]) {
      double? prev;
      for (var deg = range.$1; deg <= range.$2; deg++) {
        final rad = deg * math.pi / 180.0;
        final x = (cx + rArc * math.cos(rad)).round();
        final y = (cy + rArc * math.sin(rad)).round();
        final lv = luma(x, y);
        peak = math.max(peak, lv);
        if (prev != null) {
          final d = (lv - prev).abs();
          sumJump += d;
          maxJump = math.max(maxJump, d);
          steps++;
        }
        prev = lv;
      }
    }
    final meanJump = sumJump / steps;

    // Pre-#718 jumped >115 LSB (mean ~15.3, peak ~173) on the exact same
    // no-moat curved shoulder; pre-filtered outerColor + AA-gated rim drops
    // this to mean ~9.2, max ~47, peak ~127.
    expect(meanJump, lessThan(11.5));
    expect(maxJump, lessThan(60.0));
    expect(peak, lessThan(140.0));
  });
}

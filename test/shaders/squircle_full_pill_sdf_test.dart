// Executes the compiled GLSL fragment shaders (`liquid_glass_geometry_blended`,
// `lens_content_warp`, `lightweight_glass`, and `interactive_indicator`) into
// real `ui.Image` pixel buffers and compares their rendered wide full-pill
// boundaries and rim normals directly against Flutter's rasterized
// `RoundedSuperellipseBorder` (and contrasts against circular `RRect`).

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ByteData> _rasterizePicture(
  int width,
  int height,
  void Function(ui.Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    image.dispose();
  }
}

/// Sub-pixel y-coordinate (measured from top = 0 downward) where the alpha
/// channel crosses 0.5 along column `px` in the top half (`0 .. centerY`).
double _topEdgeHalfAlphaY(
  ByteData rgba,
  int width,
  int px,
  int maxSearchY,
) {
  double alphaAt(int y) => rgba.getUint8((y * width + px) * 4 + 3) / 255.0;

  for (var y = 0; y < maxSearchY; y++) {
    final a0 = alphaAt(y);
    final a1 = alphaAt(y + 1);
    if (a0 < 0.5 && a1 >= 0.5) {
      final frac = (0.5 - a0) / (a1 - a0);
      return (y + 0.5) + frac;
    }
  }
  fail('No 0.5 alpha crossing found in column x=$px (0..$maxSearchY)');
}

/// Sub-pixel x-coordinate in the right half (`minSearchX .. width-1`) where
/// alpha crosses 0.5 along row `py`.
double _rightEdgeHalfAlphaX(
  ByteData rgba,
  int width,
  int py,
  int minSearchX,
) {
  double alphaAt(int x) => rgba.getUint8((py * width + x) * 4 + 3) / 255.0;

  for (var x = minSearchX; x < width - 1; x++) {
    final a0 = alphaAt(x);
    final a1 = alphaAt(x + 1);
    if (a0 >= 0.5 && a1 < 0.5) {
      final frac = (a0 - 0.5) / (a0 - a1);
      return (x + 0.5) + frac;
    }
  }
  fail('No 0.5 alpha crossing found in row y=$py ($minSearchX..$width)');
}

Future<ByteData> _renderFlutterSuperellipse(
  int canvasW,
  int canvasH,
  ui.Rect rect,
  double radius,
) {
  final border = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(ui.Radius.circular(radius)),
  );
  return _rasterizePicture(canvasW, canvasH, (canvas) {
    canvas.drawPath(
      border.getOuterPath(rect),
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..isAntiAlias = true,
    );
  });
}

Future<ByteData> _renderGeometryMatte({
  required ui.FragmentProgram program,
  required int canvasW,
  required int canvasH,
  required ui.Rect rect,
  required double radius,
  required double shapeType,
  double thickness = 12.0,
}) {
  return _rasterizePicture(canvasW, canvasH, (canvas) {
    final shader = program.fragmentShader()
      ..setFloat(0, canvasW.toDouble())
      ..setFloat(1, canvasH.toDouble())
      // uOpticalProps: (0, 0, thickness, blend)
      ..setFloat(2, 0.0)
      ..setFloat(3, 0.0)
      ..setFloat(4, thickness)
      ..setFloat(5, 0.0)
      // uShapeSettings: (numShapes = 1, dpr = 1)
      ..setFloat(6, 1.0)
      ..setFloat(7, 1.0)
      // Shape 0: [type, cx, cy, w, h, rTop, rBottom]
      ..setFloat(8, shapeType)
      ..setFloat(9, rect.center.dx)
      ..setFloat(10, rect.center.dy)
      ..setFloat(11, rect.width)
      ..setFloat(12, rect.height)
      ..setFloat(13, radius)
      ..setFloat(14, radius);
    for (var i = 15; i < 8 + 16 * 7; i++) {
      shader.setFloat(i, 0.0);
    }
    // uNativeEdge = 0 (exact zero-offset boundary)
    shader.setFloat(8 + 16 * 7, 0.0);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, canvasW.toDouble(), canvasH.toDouble()),
      ui.Paint()..shader = shader,
    );
  });
}

Future<ui.Image> _createSolidBackdrop(int w, int h, ui.Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas =
      ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = color,
  );
  final pic = recorder.endRecording();
  final img = await pic.toImage(w, h);
  pic.dispose();
  return img;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
      'Compiled GLSL shaders match Flutter RoundedSuperellipseBorder on pills',
      () {
    test(
        'liquid_glass_geometry_blended.frag matches Flutter RSuperellipse '
        'contour and rim normals on 340x60 and 90x60 full pills', () async {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/liquid_glass_geometry_blended.frag',
      );

      // 1. 340x60 bottom nav bar full pill (at 3x scale -> 1020x180 px for
      //    sub-0.1 logical-px boundary resolution!) inside 1060x220 canvas.
      const scale = 3.0;
      const canvasW = 1060;
      const canvasH = 220;
      const rect = ui.Rect.fromLTWH(20.0, 20.0, 340.0 * scale, 60.0 * scale);
      const radius = 75.0 * scale;

      final flutterRgba = await _renderFlutterSuperellipse(
        canvasW,
        canvasH,
        rect,
        radius,
      );
      final squircleRgba = await _renderGeometryMatte(
        program: program,
        canvasW: canvasW,
        canvasH: canvasH,
        rect: rect,
        radius: radius,
        shapeType: 1.0, // RawShapeType.squircle
        thickness: 12.0 * scale,
      );
      final rrectRgba = await _renderGeometryMatte(
        program: program,
        canvasW: canvasW,
        canvasH: canvasH,
        rect: rect,
        radius: radius,
        shapeType: 3.0, // RawShapeType.roundedRectangle
        thickness: 12.0 * scale,
      );

      final cx = rect.center.dx;
      final cy = rect.center.dy;

      // Full capsule width & center height are preserved identically.
      final flutterRightLogical =
          (_rightEdgeHalfAlphaX(flutterRgba, canvasW, cy.round(), cx.round()) -
                  cx) /
              scale;
      final squircleRightLogical =
          (_rightEdgeHalfAlphaX(squircleRgba, canvasW, cy.round(), cx.round()) -
                  cx) /
              scale;
      expect(squircleRightLogical, closeTo(170.0, 0.08));
      expect(squircleRightLogical, closeTo(flutterRightLogical, 0.08));

      final squircleCenterTopLogical = (cy -
              _topEdgeHalfAlphaY(
                  squircleRgba, canvasW, cx.round(), cy.round())) /
          scale;
      expect(squircleCenterTopLogical, closeTo(30.0, 0.08));

      // Across the entire horizontal shoulder (center-relative x = 130..165),
      // squircle matte matches Flutter's RSuperellipse within < 0.08 logical px,
      // while circular RRect diverges by > 0.40 logical px at x = 140..150!
      for (final logicalX in [130.0, 140.0, 150.0, 160.0, 165.0]) {
        final colPx = (cx + logicalX * scale).round();
        final yFlutter =
            (cy - _topEdgeHalfAlphaY(flutterRgba, canvasW, colPx, cy.round())) /
                scale;
        final ySquircle = (cy -
                _topEdgeHalfAlphaY(squircleRgba, canvasW, colPx, cy.round())) /
            scale;
        expect(
          ySquircle,
          closeTo(yFlutter, 0.08),
          reason: 'Mismatch vs Flutter RSuperellipse at logical x=$logicalX',
        );
      }

      // Specifically at x = 140 (circle-to-line tangent, theoretical gap 0.45)
      // and x = 150 (theoretical gap 0.28), verify circular RRect sits higher
      // than squircle & Flutter RSuperellipse.
      for (final shoulderX in [140.0, 150.0]) {
        final colPx = (cx + shoulderX * scale).round();
        final ySquircle = (cy -
                _topEdgeHalfAlphaY(squircleRgba, canvasW, colPx, cy.round())) /
            scale;
        final yRRect =
            (cy - _topEdgeHalfAlphaY(rrectRgba, canvasW, colPx, cy.round())) /
                scale;
        final minGap = shoulderX == 140.0 ? 0.35 : 0.22;
        expect(yRRect - ySquircle, greaterThan(minGap));

        // Verify 3D rim lighting normal on the shoulder (1 logical px inside
        // the squircle boundary): normal.x > 0 (tilted smoothly toward +X even
        // at x = 140 where circular RRect's normal.x is strictly 0.0!).
        if (shoulderX == 140.0) {
          final sampleY = (cy - (ySquircle - 1.0) * scale).round();
          final sqOff = (sampleY * canvasW + colPx) * 4;
          final rrOff = (sampleY * canvasW + colPx) * 4;
          final sqNormalX = (squircleRgba.getUint8(sqOff) / 255.0) * 2.0 - 1.0;
          final rrNormalX = (rrectRgba.getUint8(rrOff) / 255.0) * 2.0 - 1.0;
          expect(sqNormalX, greaterThan(0.03));
          expect(rrNormalX.abs(), lessThan(0.01));
        }
      }

      // 2. 90x60 compact indicator pill (curve junction x = 22.306, y = 28.693).
      const indW = 320;
      const indH = 220;
      const indRect = ui.Rect.fromLTWH(25.0, 20.0, 90.0 * scale, 60.0 * scale);
      final indFlutter = await _renderFlutterSuperellipse(
        indW,
        indH,
        indRect,
        30.0 * scale,
      );
      final indSquircle = await _renderGeometryMatte(
        program: program,
        canvasW: indW,
        canvasH: indH,
        rect: indRect,
        radius: 30.0 * scale,
        shapeType: 1.0,
      );
      final jCol = (indRect.center.dx + 22.306 * scale).round();
      final yIndFlutter = (indRect.center.dy -
              _topEdgeHalfAlphaY(
                  indFlutter, indW, jCol, indRect.center.dy.round())) /
          scale;
      final yIndSquircle = (indRect.center.dy -
              _topEdgeHalfAlphaY(
                  indSquircle, indW, jCol, indRect.center.dy.round())) /
          scale;
      expect(yIndFlutter, closeTo(28.693, 0.08));
      expect(yIndSquircle, closeTo(yIndFlutter, 0.08));
    });

    test(
        'lens_content_warp.frag, lightweight_glass.frag, and '
        'interactive_indicator.frag mask wide full pills to Flutter '
        'RSuperellipse shoulders when uIsSuperellipse == 1', () async {
      const scale = 3.0;
      const canvasW = 1060;
      const canvasH = 220;
      const logicalW = 340.0;
      const logicalH = 60.0;
      const padLogical = 10.0;
      const rect = ui.Rect.fromLTWH(
        padLogical * scale,
        padLogical * scale,
        logicalW * scale,
        logicalH * scale,
      );

      final flutterRgba = await _renderFlutterSuperellipse(
        canvasW,
        canvasH,
        rect,
        30.0 * scale,
      );
      final shoulderCol = (rect.center.dx + 145.0 * scale).round();
      final expectedShoulderY = (rect.center.dy -
              _topEdgeHalfAlphaY(
                flutterRgba,
                canvasW,
                shoulderCol,
                rect.center.dy.round(),
              )) /
          scale;

      // 1. lens_content_warp.frag (active lifted lens shader)
      final warpProg = await ui.FragmentProgram.fromAsset(
        'shaders/lens_content_warp.frag',
      );
      final whiteTex = await _createSolidBackdrop(
          canvasW, canvasH, const ui.Color(0xFFFFFFFF));
      try {
        Future<ByteData> renderWarp(
          double isSuperellipse, {
          double displacement = 0.0,
        }) =>
            _rasterizePicture(canvasW, canvasH, (canvas) {
              final shader = warpProg.fragmentShader()
                ..setFloat(0, canvasW.toDouble())
                ..setFloat(1, canvasH.toDouble())
                ..setFloat(2, canvasW / scale)
                ..setFloat(3, canvasH / scale)
                ..setFloat(4, padLogical + logicalW / 2)
                ..setFloat(5, padLogical + logicalH / 2)
                ..setFloat(6, logicalW / 2)
                ..setFloat(7, logicalH / 2)
                ..setFloat(8, 30.0)
                ..setFloat(9, displacement)
                ..setFloat(10, 11.2)
                ..setFloat(11, 0.5)
                ..setFloat(12, 0.0)
                ..setFloat(13, 14.0)
                ..setFloat(14, 1.0)
                ..setFloat(15, 0.0)
                ..setFloat(16, 0.0)
                ..setFloat(17, 1.0)
                ..setFloat(18, 0.0)
                ..setFloat(19, 0.0)
                ..setFloat(20, 1.0)
                ..setFloat(21, 1.0)
                ..setFloat(22, 1.0)
                ..setFloat(23, isSuperellipse)
                ..setImageSampler(0, whiteTex);
              canvas.drawRect(
                ui.Rect.fromLTWH(0, 0, canvasW.toDouble(), canvasH.toDouble()),
                ui.Paint()..shader = shader,
              );
            });

        // Unlifted (displacement = 0): pure sd = 0 silhouette matches Flutter
        // RSuperellipse within 0.08 logical px.
        final warpSeZero = await renderWarp(1.0);
        final warpRrZero = await renderWarp(0.0);
        final yWarpSeZero = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    warpSeZero, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        final yWarpRrZero = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    warpRrZero, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        expect(yWarpSeZero, closeTo(expectedShoulderY, 0.08));
        expect(yWarpRrZero - yWarpSeZero, greaterThan(0.35));

        // Lifted (displacement = -17.5): rimReveal = smoothstep(0.65, 2.0, d)
        // insets the 50% alpha edge by 1.325 logical px while preserving the
        // exact RSuperellipse shoulder retraction vs circular RRect.
        final warpSeLift = await renderWarp(1.0, displacement: -17.5);
        final warpRrLift = await renderWarp(0.0, displacement: -17.5);
        final yWarpSeLift = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    warpSeLift, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        final yWarpRrLift = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    warpRrLift, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        expect(yWarpSeLift, closeTo(expectedShoulderY - 1.325, 0.12));
        expect(yWarpRrLift - yWarpSeLift, greaterThan(0.35));

        // 2. lightweight_glass.frag (Standard shell shader)
        final lwProg = await ui.FragmentProgram.fromAsset(
          'shaders/lightweight_glass.frag',
        );
        Future<ByteData> renderLightweight(double isSuperellipse) =>
            _rasterizePicture(canvasW, canvasH, (canvas) {
              final shader = lwProg.fragmentShader();
              final vals = <double>[
                logicalW, logicalH, rect.left, rect.top, // uData0
                1.0, 1.0, 1.0, 0.5, // uData1 (glassColor)
                10.0, 0.0, -1.0, 0.8, // uData2
                0.5, 1.0, 1.2, 0.0, // uData3
                30.0, scale, scale, 0.0, // uData4 (cornerRadius, scale, glow)
                0.0, 0.0, 1.0, 0.85, // uData5
                0.0, 0.0, 0.0, 0.0, // uData6
                0.0, 0.0, canvasW / scale, canvasH / scale, // uData7
                0.15, // 32: uEdgeAbsorption
                1.0, // 33: uFresnelStrength
                0.0, // 34: uBodyMode
                0.3, 0.3, 0.3, 1.0, // 35..38: uRimConfig (visibility = 1)
                0.0, 0.0, 1.0, 0.0, // 39..42: uFace
                isSuperellipse, // 43: uIsSuperellipse
              ];
              for (var i = 0; i < vals.length; i++) {
                shader.setFloat(i, vals[i]);
              }
              shader.setImageSampler(0, whiteTex);
              canvas.drawRect(
                ui.Rect.fromLTWH(0, 0, canvasW.toDouble(), canvasH.toDouble()),
                ui.Paint()..shader = shader,
              );
            });

        final lwSe = await renderLightweight(1.0);
        final lwRr = await renderLightweight(0.0);
        final yLwSe = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    lwSe, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        final yLwRr = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    lwRr, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        expect(yLwSe, closeTo(expectedShoulderY, 0.12));
        expect(yLwRr - yLwSe, greaterThan(0.35));

        // 3. interactive_indicator.frag (Standard indicator shader)
        final indProg = await ui.FragmentProgram.fromAsset(
          'shaders/interactive_indicator.frag',
        );
        Future<ByteData> renderIndicator(double isSuperellipse) =>
            _rasterizePicture(canvasW, canvasH, (canvas) {
              final shader = indProg.fragmentShader();
              final vals = <double>[
                logicalW, logicalH, rect.left, rect.top, // uData0
                1.0, 1.0, 1.0, 0.5, // uData1
                20.0, 0.0, -1.0, 0.8, // uData2
                0.5, 1.0, 1.2, 0.0, // uData3
                30.0, scale, scale, 0.0, // uData4
                0.0, 1.0, 0.0, 0.0, // uData5
                canvasW / scale, canvasH / scale, 1.0, 0.4, // uData6
                0.5, 0.8, 1.0, 1.0, // uData7 (high alpha for boundary check)
                scale, // 32: uDpr
                0.15, // 33: uEdgeAbsorption
                0.3, 0.3, 0.3, 0.85, // 34..37: uRimConfig
                1.0, // 38: uFresnelStrength
                isSuperellipse, // 39: uIsSuperellipse
              ];
              for (var i = 0; i < vals.length; i++) {
                shader.setFloat(i, vals[i]);
              }
              shader.setImageSampler(0, whiteTex);
              canvas.drawRect(
                ui.Rect.fromLTWH(0, 0, canvasW.toDouble(), canvasH.toDouble()),
                ui.Paint()..shader = shader,
              );
            });

        final indSe = await renderIndicator(1.0);
        final indRr = await renderIndicator(0.0);
        final yIndSe = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    indSe, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        final yIndRr = (rect.center.dy -
                _topEdgeHalfAlphaY(
                    indRr, canvasW, shoulderCol, rect.center.dy.round())) /
            scale;
        expect(yIndSe, closeTo(expectedShoulderY, 0.15));
        expect(yIndRr - yIndSe, greaterThan(0.30));
      } finally {
        whiteTex.dispose();
      }
    });
  });
}

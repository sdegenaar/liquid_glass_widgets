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
import 'package:liquid_glass_widgets/src/engine/render_liquid_glass_geometry.dart';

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

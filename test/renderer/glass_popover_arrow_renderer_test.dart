import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  group('Impeller arrowed GlassPopover SDF geometry & shadow parity', () {
    testWidgets(
      'renders integral filleted arrow SDF and baked drop shadow across all 4 cardinal directions',
      skip: !ui.ImageFilter.isShaderFilterSupported,
      (tester) async {
        tester.view.devicePixelRatio = 2.0;
        tester.view.physicalSize = const Size(700, 700);
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        for (final dir in AxisDirection.values) {
          final isVertical =
              dir == AxisDirection.up || dir == AxisDirection.down;
          final w = isVertical ? 200.0 : 213.0;
          final h = isVertical ? 133.0 : 120.0;
          final center = isVertical ? 100.0 : 60.0;
          final boundaryKey = GlobalKey();

          await tester.pumpWidget(
            CupertinoApp(
              theme: const CupertinoThemeData(brightness: Brightness.light),
              home: GlassTheme(
                data: const GlassThemeData(brightness: Brightness.light),
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: ColoredBox(
                    color: const Color(0xFFFFFFFF),
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Bright coloured crosshair stripe directly behind
                          // the popover center and arrow tip (kept clear of the
                          // bottom-left shadow probe over pure white).
                          Container(
                            width: isVertical ? 40 : 220,
                            height: isVertical ? 140 : 40,
                            color: const Color(0xFF007AFF),
                          ),
                          GlassContainer(
                            useOwnLayer: true,
                            width: w,
                            height: h,
                            quality: GlassQuality.premium,
                            settings: LiquidGlassSettings.ios27Light.copyWith(
                              shadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color.fromRGBO(0, 0, 0, 0.14),
                                  blurRadius: 27.0,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            shape: LiquidArrowedRoundedSuperellipse(
                              borderRadius: 32.0,
                              arrowDirection: dir,
                              arrowCenter: center,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 32));

          final image = await tester.runAsync(() async {
            final boundary = boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            return boundary.toImage(pixelRatio: 2.0);
          });
          final byteData = await tester.runAsync(
            () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
          );
          final bytes = byteData!.buffer.asUint8List();
          final imgW = image!.width;
          final imgH = image.height;
          image.dispose();

          (int r, int g, int b) rgbAtLogical(double lx, double ly) {
            final px = (lx * 2.0).round().clamp(0, imgW - 1);
            final py = (ly * 2.0).round().clamp(0, imgH - 1);
            final i = (py * imgW + px) * 4;
            return (bytes[i], bytes[i + 1], bytes[i + 2]);
          }

          // Popover outer rect sits centered inside 350x350 logical canvas.
          final left = (350.0 - w) * 0.5;
          final top = (350.0 - h) * 0.5;

          // 1. Exterior corner far from popover must stay pure white.
          final farCorner = rgbAtLogical(10, 10);
          expect(farCorner.$1, 255, reason: '$dir far corner R');
          expect(farCorner.$2, 255, reason: '$dir far corner G');
          expect(farCorner.$3, 255, reason: '$dir far corner B');

          // 2. Interior point inside the protruding arrow (6 pt inward from tip)
          // must be glazed over the blue stripe (non-white).
          final (arrowX, arrowY) = switch (dir) {
            AxisDirection.up => (left + center, top + 6.0),
            AxisDirection.down => (left + center, top + h - 6.0),
            AxisDirection.left => (left + 6.0, top + center),
            AxisDirection.right => (left + w - 6.0, top + center),
          };
          final arrowRgb = rgbAtLogical(arrowX, arrowY);
          expect(
            arrowRgb.$1 < 248 || arrowRgb.$2 < 248 || arrowRgb.$3 < 248,
            isTrue,
            reason:
                '$dir arrow interior at ($arrowX,$arrowY) should render glass, got $arrowRgb',
          );

          // 3. Soft wide drop shadow below the popover must darken pure white
          // canvas smoothly without hitting hard black.
          final shadowProbe = rgbAtLogical(left + 40.0, top + h + 8.0);
          expect(
            shadowProbe.$1,
            inInclusiveRange(220, 253),
            reason:
                '$dir drop shadow at bottom should softly darken white: $shadowProbe',
          );
        }
      },
    );
  });
}

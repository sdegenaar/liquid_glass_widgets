import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Black 4pt bars with nothing painted between them.
class _BarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, size.height), black);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A clip with [Clip.antiAliasWithSaveLayer] (the default surface of some
/// modal sheets) gives its children a layer that starts out transparent. The
/// blurred copy of sparse content such as text is translucent there, so it has
/// to replace the sharp content, not be drawn over it.
///
/// The shader path needs Impeller (`flutter test --enable-impeller`); without
/// it the same expectations run against the uniform blur fallback.
void main() {
  for (final direction in [
    ProgressiveBlurDirection.topToBottom,
    ProgressiveBlurDirection.bottomToTop,
  ]) {
    testWidgets(
        'replaces the content of a transparent layer, ${direction.name}',
        (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await tester.runAsync(ProgressiveBlur.preload);

      final root = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: root,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: ClipRect(
                clipBehavior: Clip.antiAliasWithSaveLayer,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _BarPainter()),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 100,
                      height: 120,
                      child: ProgressiveBlur(direction: direction),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final boundary =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image =
          (await tester.runAsync(() => boundary.toImage(pixelRatio: 2)))!;
      addTearDown(image.dispose);
      final bytes = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;

      // Darkest and brightest red value over the middle half of a row.
      (int, int) row(double y) {
        var lo = 255, hi = 0;
        for (var x = 200; x < 600; x++) {
          final v = bytes.getUint8(((y * 2).round() * 800 + x) * 4);
          if (v < lo) lo = v;
          if (v > hi) hi = v;
        }
        return (lo, hi);
      }

      final strong = direction == ProgressiveBlurDirection.topToBottom
          ? row(110)
          : row(210);
      expect(strong.$1, greaterThan(90), reason: 'sharp bars show through');
      expect(strong.$2, lessThan(165), reason: 'the gaps stayed sharp');
      // Outside the strip nothing changes.
      expect(row(60), (0, 255));
      expect(row(260), (0, 255));
    });
  }
}

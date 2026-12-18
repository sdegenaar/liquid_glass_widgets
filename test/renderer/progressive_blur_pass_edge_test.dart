import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Black and white bands, two device pixels each.
class _RowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    for (double y = 0; y < size.height; y += 4) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), black);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The engine hands the second blur pass the result of the first with a
/// transparent border of one pixel around it. A strip that touches the edge of
/// the backdrop must not count that border as content: the blur turns
/// translucent towards the edge, and the sharp rows show through it.
///
/// Needs Impeller (`flutter test --enable-impeller`).
void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  for (final direction in ProgressiveBlurDirection.values) {
    testWidgets(
      'rows are blurred away up to the edge of the backdrop, '
      '${direction.name}',
      skip: skip,
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(300, 300);
        addTearDown(tester.view.reset);
        await tester.runAsync(ProgressiveBlur.preload);

        final root = GlobalKey();
        final vertical = direction == ProgressiveBlurDirection.topToBottom ||
            direction == ProgressiveBlurDirection.bottomToTop;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: root,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _RowPainter()),
                    ),
                    Align(
                      alignment: switch (direction) {
                        ProgressiveBlurDirection.topToBottom =>
                          Alignment.topCenter,
                        ProgressiveBlurDirection.bottomToTop =>
                          Alignment.bottomCenter,
                        ProgressiveBlurDirection.leftToRight =>
                          Alignment.centerLeft,
                        ProgressiveBlurDirection.rightToLeft =>
                          Alignment.centerRight,
                      },
                      child: SizedBox(
                        width: vertical ? 300 : 100,
                        height: vertical ? 100 : 300,
                        child: ProgressiveBlur(direction: direction),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final boundary =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image =
            (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
        addTearDown(image.dispose);
        final bytes = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        int red(int x, int y) => bytes.getUint8((y * 300 + x) * 4);

        // Where the blur is strongest and the strip meets the top or bottom
        // edge of the backdrop, neighbouring rows have to come out alike.
        final (x, rows) = switch (direction) {
          ProgressiveBlurDirection.topToBottom => (150, [0, 1, 2, 3, 4, 5]),
          ProgressiveBlurDirection.bottomToTop => (
              150,
              [294, 295, 296, 297, 298, 299]
            ),
          ProgressiveBlurDirection.leftToRight => (
              3,
              [0, 1, 2, 3, 296, 297, 298, 299]
            ),
          ProgressiveBlurDirection.rightToLeft => (
              296,
              [0, 1, 2, 3, 296, 297, 298, 299]
            ),
        };
        var ripple = 0;
        for (final y in rows) {
          final other = y < 150 ? y + 1 : y - 1;
          ripple = math.max(ripple, (red(x, y) - red(x, other)).abs());
        }
        expect(
          ripple,
          lessThanOrEqualTo(2),
          reason: 'rows at the edge: ${[for (final y in rows) red(x, y)]}',
        );
      },
    );
  }
}

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Paints high-contrast 4pt vertical black/white stripes so a horizontal
/// scanline's luma range cleanly distinguishes blurred regions (low contrast)
/// from sharp regions (high contrast).
class _StripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final white = Paint()..color = const Color(0xFFFFFFFF);
    final black = Paint()..color = const Color(0xFF000000);
    canvas.drawRect(Offset.zero & size, white);
    const stripeW = 4.0;
    for (double x = 0; x < size.width; x += stripeW * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, stripeW, size.height), black);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Measures horizontal luma range across the middle 50% of [rect] at [logicalY].
double _rowContrast(
  ui.Image image,
  ByteData rgba,
  double dpr,
  Rect rect,
  double logicalY,
) {
  final y = (logicalY * dpr).round().clamp(0, image.height - 1);
  final x0 =
      ((rect.left + rect.width * 0.25) * dpr).round().clamp(0, image.width - 1);
  final x1 =
      ((rect.left + rect.width * 0.75) * dpr).round().clamp(0, image.width);
  final data = rgba.buffer.asUint8List();
  var minL = 255.0;
  var maxL = 0.0;
  for (var x = x0; x < x1; x++) {
    final i = (y * image.width + x) * 4;
    final l = 0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
    if (l < minL) minL = l;
    if (l > maxL) maxL = l;
  }
  return maxL - minL;
}

void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  testWidgets(
    'ProgressiveBlur tapers smoothly inside an offset BackdropFilter pass (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 500 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final boundaryKey = GlobalKey();
      final blurKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 180,
                    width: 400,
                    height: 260,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(painter: _StripePainter()),
                            ),
                            Positioned(
                              left: 0,
                              top: 0,
                              right: 0,
                              height: 120,
                              child: ProgressiveBlur(
                                key: blurKey,
                                direction: ProgressiveBlurDirection.topToBottom,
                                maxSigma: 18,
                                falloff: 2.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final blurRect = tester.getRect(find.byKey(blurKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final topContrast =
          _rowContrast(image!, bytes!, dpr, blurRect, blurRect.top + 10);
      final bottomContrast =
          _rowContrast(image, bytes, dpr, blurRect, blurRect.bottom - 8);
      expect(
        topContrast,
        lessThan(60.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
      expect(
        bottomContrast,
        greaterThan(180.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
    },
  );

  testWidgets(
    'ProgressiveBlur tapers smoothly inside an offset ShaderMask pass (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 500 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final boundaryKey = GlobalKey();
      final blurKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 180,
                    width: 400,
                    height: 260,
                    child: ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
                      ).createShader(bounds),
                      blendMode: BlendMode.dstIn,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _StripePainter()),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            right: 0,
                            height: 120,
                            child: ProgressiveBlur(
                              key: blurKey,
                              direction: ProgressiveBlurDirection.topToBottom,
                              maxSigma: 18,
                              falloff: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final blurRect = tester.getRect(find.byKey(blurKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final topContrast =
          _rowContrast(image!, bytes!, dpr, blurRect, blurRect.top + 10);
      final bottomContrast =
          _rowContrast(image, bytes, dpr, blurRect, blurRect.bottom - 8);
      expect(
        topContrast,
        lessThan(60.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
      expect(
        bottomContrast,
        greaterThan(180.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
    },
  );

  testWidgets(
    'ProgressiveBlur tapers smoothly inside an offset Opacity (< 1.0) pass (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 500 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final boundaryKey = GlobalKey();
      final blurKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 180,
                    width: 400,
                    height: 260,
                    child: Opacity(
                      opacity: 0.9,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _StripePainter()),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            right: 0,
                            height: 120,
                            child: ProgressiveBlur(
                              key: blurKey,
                              direction: ProgressiveBlurDirection.topToBottom,
                              maxSigma: 18,
                              falloff: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final blurRect = tester.getRect(find.byKey(blurKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final topContrast =
          _rowContrast(image!, bytes!, dpr, blurRect, blurRect.top + 10);
      final bottomContrast =
          _rowContrast(image, bytes, dpr, blurRect, blurRect.bottom - 8);
      expect(
        topContrast,
        lessThan(60.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
      expect(
        bottomContrast,
        greaterThan(150.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
    },
  );

  testWidgets(
    'GlassModalSheet (glass surface, half detent) -> GlassScaffold(edgeStyle: .blur) tapers cleanly at top & bottom (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 800 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final boundaryKey = GlobalKey();
      final topBlurKey = GlobalKey();
      final bottomBlurKey = GlobalKey();
      late BuildContext homeContext;

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: CupertinoApp(
            home: Builder(
              builder: (context) {
                homeContext = context;
                return const ColoredBox(
                  color: Color(0xFFFFFFFF),
                  child: SizedBox.expand(),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      GlassModalSheet.show<void>(
        context: homeContext,
        halfSize: 0.6,
        initialState: GlassSheetState.half,
        quality: GlassQuality.premium,
        surfaceStyle: GlassSurfaceStyle.glass,
        builder: (_) => Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _StripePainter()),
            ),
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              height: 120,
              child: ProgressiveBlur(
                key: topBlurKey,
                direction: ProgressiveBlurDirection.topToBottom,
                maxSigma: 18,
                falloff: 2.0,
              ),
            ),
            Positioned(
              left: 0,
              bottom: 0,
              right: 0,
              height: 120,
              child: ProgressiveBlur(
                key: bottomBlurKey,
                direction: ProgressiveBlurDirection.bottomToTop,
                maxSigma: 18,
                falloff: 2.0,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final topRect = tester.getRect(find.byKey(topBlurKey));
      final bottomRect = tester.getRect(find.byKey(bottomBlurKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      // Top strip: heavily blurred at top, sharp at bottom.
      final topStrong =
          _rowContrast(image!, bytes!, dpr, topRect, topRect.top + 10);
      final topSharp =
          _rowContrast(image, bytes, dpr, topRect, topRect.bottom - 8);
      expect(
        topStrong,
        lessThan(60.0),
        reason: 'topStrong=$topStrong topSharp=$topSharp topRect=$topRect',
      );
      expect(
        topSharp,
        greaterThan(180.0),
        reason: 'topStrong=$topStrong topSharp=$topSharp topRect=$topRect',
      );

      // Bottom strip: sharp at top, heavily blurred at bottom.
      final bottomSharp =
          _rowContrast(image, bytes, dpr, bottomRect, bottomRect.top + 8);
      final bottomStrong =
          _rowContrast(image, bytes, dpr, bottomRect, bottomRect.bottom - 10);
      expect(
        bottomSharp,
        greaterThan(180.0),
        reason:
            'bottomSharp=$bottomSharp bottomStrong=$bottomStrong bottomRect=$bottomRect',
      );
      expect(
        bottomStrong,
        lessThan(60.0),
        reason:
            'bottomSharp=$bottomSharp bottomStrong=$bottomStrong bottomRect=$bottomRect',
      );
    },
  );

  testWidgets(
    'GlassModalSheet (glass & solid, half & full with ShaderMask) -> GlassScaffold(edgeStyle: .blur) with pinned GlassAppBar.bottom tapers cleanly (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 800 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final configs = [
        (GlassSurfaceStyle.glass, GlassSheetState.half),
        (GlassSurfaceStyle.glass, GlassSheetState.full),
        (GlassSurfaceStyle.solid, GlassSheetState.half),
        (GlassSurfaceStyle.solid, GlassSheetState.full),
      ];
      for (final (surfaceStyle, initialState) in configs) {
        final boundaryKey = GlobalKey();
        final sheetContentKey = GlobalKey();
        late BuildContext homeContext;

        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: CupertinoApp(
              home: Builder(
                builder: (context) {
                  homeContext = context;
                  return const ColoredBox(
                    color: Color(0xFFFFFFFF),
                    child: SizedBox.expand(),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        GlassModalSheet.show<void>(
          context: homeContext,
          halfSize: 0.65,
          initialState: initialState,
          quality: GlassQuality.premium,
          surfaceStyle: surfaceStyle,
          builder: (_) => GlassScaffold(
            key: sheetContentKey,
            edgeStyle: GlassScrollEdgeStyle.blur,
            appBar: GlassAppBar.pinned(
              title: const Text('Departments'),
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(80),
                child: SizedBox(height: 80),
              ),
            ),
            body: CustomPaint(
              painter: _StripePainter(),
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scaffoldRect = tester.getRect(find.byKey(sheetContentKey));
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final bytes = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        try {
          // Inside the transparent appBar.bottom area (~58pt from sheet top,
          // below the 44pt title text): strongly blurred (~6.5pt sigma).
          final inBarContrast = _rowContrast(
            image!,
            bytes!,
            dpr,
            scaffoldRect,
            scaffoldRect.top + 58,
          );
          // Below appBar (44 + 80 = 124pt) near the bottom of the 144pt
          // progressive blur tail (136pt): nearly sharp (sigma < 0.5px).
          final belowBarContrast = _rowContrast(
            image,
            bytes,
            dpr,
            scaffoldRect,
            scaffoldRect.top + 136,
          );
          expect(
            inBarContrast,
            lessThan(60.0),
            reason:
                'style=$surfaceStyle state=$initialState inBarContrast=$inBarContrast belowBarContrast=$belowBarContrast',
          );
          expect(
            belowBarContrast,
            greaterThan(180.0),
            reason:
                'style=$surfaceStyle state=$initialState inBarContrast=$inBarContrast belowBarContrast=$belowBarContrast',
          );
          // Once settled, idle frames must not schedule redundant repaints.
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(
              tester.binding.hasScheduledFrame,
              isFalse,
              reason:
                  'style=$surfaceStyle state=$initialState frame $i scheduled an idle repaint',
            );
          }
        } finally {
          image?.dispose();
        }
      }
    },
  );

  testWidgets(
    'Opacity(1.0) does NOT shift ProgressiveBlur origin (no offscreen pass) (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 500 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final boundaryKey = GlobalKey();
      final blurKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 180,
                    width: 400,
                    height: 260,
                    child: Opacity(
                      opacity: 1.0,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _StripePainter()),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            right: 0,
                            height: 120,
                            child: ProgressiveBlur(
                              key: blurKey,
                              direction: ProgressiveBlurDirection.topToBottom,
                              maxSigma: 18,
                              falloff: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final blurRect = tester.getRect(find.byKey(blurKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final topContrast =
          _rowContrast(image!, bytes!, dpr, blurRect, blurRect.top + 10);
      final bottomContrast =
          _rowContrast(image, bytes, dpr, blurRect, blurRect.bottom - 8);
      expect(
        topContrast,
        lessThan(60.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
      expect(
        bottomContrast,
        greaterThan(180.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
    },
  );

  testWidgets(
    'ClipRRect(Clip.antiAliasWithSaveLayer) shifts ProgressiveBlur origin cleanly (#594)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 500 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      final boundaryKey = GlobalKey();
      final blurKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 180,
                    width: 400,
                    height: 260,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAliasWithSaveLayer,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _StripePainter()),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            right: 0,
                            height: 120,
                            child: ProgressiveBlur(
                              key: blurKey,
                              direction: ProgressiveBlurDirection.topToBottom,
                              maxSigma: 18,
                              falloff: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final blurRect = tester.getRect(find.byKey(blurKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final topContrast =
          _rowContrast(image!, bytes!, dpr, blurRect, blurRect.top + 10);
      final bottomContrast =
          _rowContrast(image, bytes, dpr, blurRect, blurRect.bottom - 8);
      expect(
        topContrast,
        lessThan(60.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
      expect(
        bottomContrast,
        greaterThan(180.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
    },
  );
}

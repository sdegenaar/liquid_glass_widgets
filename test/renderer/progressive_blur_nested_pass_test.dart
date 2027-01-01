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
        (GlassSurfaceStyle.glass, GlassSheetState.half, GlassQuality.premium),
        (GlassSurfaceStyle.glass, GlassSheetState.full, GlassQuality.premium),
        (GlassSurfaceStyle.solid, GlassSheetState.half, GlassQuality.premium),
        (GlassSurfaceStyle.solid, GlassSheetState.full, GlassQuality.premium),
        (GlassSurfaceStyle.glass, GlassSheetState.half, GlassQuality.standard),
        (GlassSurfaceStyle.solid, GlassSheetState.half, GlassQuality.standard),
      ];
      for (final (surfaceStyle, initialState, quality) in configs) {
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
          quality: quality,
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

  testWidgets(
    'GlassModalSheet -> GlassScaffold(edgeStyle: .blur) does not bleed dark modal barrier into top edge or corners (#619)',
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

      Future<({Rect rect, Uint8List rgba, int width, int height})> renderSheet({
        required GlassSurfaceStyle surfaceStyle,
        required GlassSheetState initialState,
        required GlassQuality quality,
        required GlassScrollEdgeStyle edgeStyle,
        required Color outsideColor,
        required Color sheetColor,
        required Brightness brightness,
        bool platformViewBackdrop = false,
      }) async {
        final boundaryKey = GlobalKey();
        final sheetContentKey = GlobalKey();
        late BuildContext homeContext;

        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: CupertinoApp(
              theme: CupertinoThemeData(brightness: brightness),
              home: Builder(
                builder: (context) {
                  homeContext = context;
                  return ColoredBox(
                    color: outsideColor,
                    child: const SizedBox.expand(),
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
          quality: quality,
          surfaceStyle: surfaceStyle,
          platformViewBackdrop: platformViewBackdrop,
          showDragIndicator: false,
          barrierColor: outsideColor == const Color(0xFF000000)
              ? const Color(0xCC000000)
              : const Color(0x00000000),
          builder: (_) => GlassScaffold(
            key: sheetContentKey,
            backgroundColor: sheetColor,
            edgeStyle: edgeStyle,
            topEdgeFadeExtent: 10,
            bottomEdgeFade: true,
            bottomEdgeFadeExtent: 44,
            appBar: GlassAppBar.pinned(
              backButton: false,
              title: const SizedBox.shrink(),
            ),
            body: ColoredBox(
              color: sheetColor,
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byKey(sheetContentKey));
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        try {
          final bytes = await tester.runAsync(
            () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
          );
          // Once settled, idle frames must not schedule redundant repaints.
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(
              tester.binding.hasScheduledFrame,
              isFalse,
              reason:
                  'style=$surfaceStyle state=$initialState quality=$quality '
                  'edge=$edgeStyle scheduled an idle repaint on frame $i',
            );
          }
          return (
            rect: rect,
            rgba: Uint8List.fromList(bytes!.buffer.asUint8List()),
            width: image!.width,
            height: image.height,
          );
        } finally {
          image?.dispose();
        }
      }

      double luma(Uint8List rgba, int idx) =>
          0.2126 * rgba[idx] + 0.7152 * rgba[idx + 1] + 0.0722 * rgba[idx + 2];

      final configs = [
        (
          GlassSurfaceStyle.solid,
          GlassSheetState.half,
          GlassQuality.premium,
          false
        ),
        (
          GlassSurfaceStyle.solid,
          GlassSheetState.full,
          GlassQuality.premium,
          false
        ),
        (
          GlassSurfaceStyle.glass,
          GlassSheetState.half,
          GlassQuality.premium,
          false
        ),
        (
          GlassSurfaceStyle.glass,
          GlassSheetState.full,
          GlassQuality.premium,
          false
        ),
        (
          GlassSurfaceStyle.solid,
          GlassSheetState.half,
          GlassQuality.standard,
          false
        ),
        (
          GlassSurfaceStyle.solid,
          GlassSheetState.full,
          GlassQuality.standard,
          false
        ),
        (
          GlassSurfaceStyle.glass,
          GlassSheetState.half,
          GlassQuality.standard,
          false
        ),
        (
          GlassSurfaceStyle.glass,
          GlassSheetState.full,
          GlassQuality.standard,
          false
        ),
        // platformViewBackdrop switches the sheet contour to ClipRRect.
        (
          GlassSurfaceStyle.solid,
          GlassSheetState.half,
          GlassQuality.premium,
          true
        ),
      ];

      for (final (surfaceStyle, initialState, quality, pvBackdrop) in configs) {
        final soft = await renderSheet(
          surfaceStyle: surfaceStyle,
          initialState: initialState,
          quality: quality,
          edgeStyle: GlassScrollEdgeStyle.soft,
          outsideColor: const Color(0xFF000000),
          sheetColor: const Color(0xFFFFFFFF),
          brightness: Brightness.light,
          platformViewBackdrop: pvBackdrop,
        );
        final blur = await renderSheet(
          surfaceStyle: surfaceStyle,
          initialState: initialState,
          quality: quality,
          edgeStyle: GlassScrollEdgeStyle.blur,
          outsideColor: const Color(0xFF000000),
          sheetColor: const Color(0xFFFFFFFF),
          brightness: Brightness.light,
          platformViewBackdrop: pvBackdrop,
        );

        // Scan every pixel across the top 56pt AND bottom 46pt strips that is
        // cleanly inside the sheet (where the .soft baseline is lit white,
        // luma >= 240, skipping the 1px outer AA fringe).
        double maxDrop = 0.0;
        var worstCoord = '';
        for (final band in [
          (blur.rect.top, blur.rect.top + 56),
          (blur.rect.bottom - 46, blur.rect.bottom),
        ]) {
          final y0 = (band.$1 * dpr).ceil().clamp(0, blur.height - 1);
          final y1 = (band.$2 * dpr).floor().clamp(0, blur.height);
          final x0 = (blur.rect.left * dpr).ceil().clamp(0, blur.width - 1);
          final x1 = (blur.rect.right * dpr).floor().clamp(0, blur.width);
          for (var py = y0; py < y1; py++) {
            for (var px = x0; px < x1; px++) {
              final i = (py * blur.width + px) * 4;
              final softL = luma(soft.rgba, i);
              if (softL < 240.0) continue; // Outside or outer AA fringe.
              final blurL = luma(blur.rgba, i);
              final drop = softL - blurL;
              if (drop > maxDrop) {
                maxDrop = drop;
                worstCoord =
                    '(${(px / dpr - blur.rect.left).toStringAsFixed(1)}, '
                    '${(py / dpr - blur.rect.top).toStringAsFixed(1)}) '
                    'soft=${softL.toStringAsFixed(1)} blur=${blurL.toStringAsFixed(1)}';
              }
            }
          }
        }
        expect(
          maxDrop,
          lessThanOrEqualTo(3.0),
          reason: 'style=$surfaceStyle state=$initialState quality=$quality '
              'pv=$pvBackdrop maxDrop=${maxDrop.toStringAsFixed(1)} at $worstCoord',
        );
      }

      // Dark solid sheet over pure white background must not pull a bright halo
      // across the rounded top edge either.
      final darkSoft = await renderSheet(
        surfaceStyle: GlassSurfaceStyle.solid,
        initialState: GlassSheetState.half,
        quality: GlassQuality.premium,
        edgeStyle: GlassScrollEdgeStyle.soft,
        outsideColor: const Color(0xFFFFFFFF),
        sheetColor: const Color(0xFF1C1C1E),
        brightness: Brightness.dark,
      );
      final darkBlur = await renderSheet(
        surfaceStyle: GlassSurfaceStyle.solid,
        initialState: GlassSheetState.half,
        quality: GlassQuality.premium,
        edgeStyle: GlassScrollEdgeStyle.blur,
        outsideColor: const Color(0xFFFFFFFF),
        sheetColor: const Color(0xFF1C1C1E),
        brightness: Brightness.dark,
      );
      double maxBrighten = 0.0;
      var worstDark = '';
      final dy0 = (darkBlur.rect.top * dpr).ceil();
      final dy1 = ((darkBlur.rect.top + 56) * dpr).floor();
      final dx0 = (darkBlur.rect.left * dpr).ceil();
      final dx1 = (darkBlur.rect.right * dpr).floor();
      for (var py = dy0; py < dy1; py++) {
        for (var px = dx0; px < dx1; px++) {
          final i = (py * darkBlur.width + px) * 4;
          final softL = luma(darkSoft.rgba, i);
          if (softL > 35.0) continue; // Outside white background or AA fringe.
          final blurL = luma(darkBlur.rgba, i);
          final lift = blurL - softL;
          if (lift > maxBrighten) {
            maxBrighten = lift;
            worstDark =
                '(${(px / dpr - darkBlur.rect.left).toStringAsFixed(1)}, '
                '${(py / dpr - darkBlur.rect.top).toStringAsFixed(1)}) '
                'soft=${softL.toStringAsFixed(1)} blur=${blurL.toStringAsFixed(1)}';
          }
        }
      }
      expect(
        maxBrighten,
        lessThanOrEqualTo(3.0),
        reason: 'dark sheet halo maxBrighten=$maxBrighten at $worstDark',
      );
    },
  );

  testWidgets(
    'ProgressiveBlur clamps large RSuperellipse corners at 3x and fractional DPR and keeps sharp edge open (#619)',
    skip: skip,
    (tester) async {
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      for (final (dpr, radius) in [(3.0, 62.0), (2.625, 38.0)]) {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(400 * dpr, 600 * dpr);
        addTearDown(tester.view.reset);

        Future<({Uint8List rgba, int w, int h})> pumpCard(bool withBlur) async {
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ColoredBox(
                  color: const Color(0xFF000000),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 10.3,
                        top: 120.4,
                        width: 379.4,
                        height: 400,
                        child: ClipRSuperellipse(
                          borderRadius: BorderRadius.circular(radius),
                          child: Stack(
                            children: [
                              const Positioned.fill(
                                child: ColoredBox(color: Color(0xFFFFFFFF)),
                              ),
                              if (withBlur)
                                const Positioned(
                                  left: 0,
                                  top: 0,
                                  right: 0,
                                  height: 60,
                                  child: ProgressiveBlur(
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
          await tester.pump();
          final img = await tester.runAsync(
            () => (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: dpr),
          );
          try {
            final bytes = await tester.runAsync(
              () => img!.toByteData(format: ui.ImageByteFormat.rawRgba),
            );
            return (
              rgba: Uint8List.fromList(bytes!.buffer.asUint8List()),
              w: img!.width,
              h: img.height,
            );
          } finally {
            img?.dispose();
          }
        }

        final ref = await pumpCard(false);
        final blurred = await pumpCard(true);
        double maxDrop = 0.0;
        var worst = '';
        for (var py = (120 * dpr).floor(); py < (185 * dpr).ceil(); py++) {
          for (var px = (10 * dpr).floor(); px < (390 * dpr).ceil(); px++) {
            final i = (py * ref.w + px) * 4;
            // Only strictly opaque white interior: the pixel and the eight
            // around it. A pixel on the anti-aliased outline can be fully
            // white itself and still sit next to half-covered ones, and the
            // blur is right to mix those in along the outline.
            var interior = true;
            for (var dy = -1; dy <= 1 && interior; dy++) {
              for (var dx = -1; dx <= 1; dx++) {
                if (ref.rgba[((py + dy) * ref.w + px + dx) * 4] < 254) {
                  interior = false;
                  break;
                }
              }
            }
            if (!interior) {
              continue;
            }
            final drop = (ref.rgba[i] - blurred.rgba[i]).toDouble();
            if (drop > maxDrop) {
              maxDrop = drop;
              worst = 'px=($px,$py) ref=${ref.rgba[i]} blur=${blurred.rgba[i]}';
            }
          }
        }
        expect(
          maxDrop,
          lessThanOrEqualTo(2.0),
          reason: 'dpr=$dpr radius=$radius maxDrop=$maxDrop at $worst',
        );
      }

      // Sharp opposite edge must stay open so content right below a short strip
      // still contributes to the strong-edge Gaussian kernel.
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(300 * dpr, 300 * dpr);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 30,
                    right: 0,
                    height: 120,
                    child: ColoredBox(color: Color(0xFF000000)),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    right: 0,
                    height: 30,
                    child: ProgressiveBlur(maxSigma: 18, falloff: 1.0),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final img = await tester.runAsync(
        () => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: dpr),
      );
      final bytes = await tester.runAsync(
        () => img!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => img?.dispose());
      final d = bytes!.buffer.asUint8List();
      // At y=15 in a 30pt strip (falloff=1, maxSigma=18), sigma=9pt so the
      // black band at y=30 begins at +1.67*sigma; exact 1-D Gaussian tail is
      // 255 * (1 - Phi(-15/9)) ≈ 243 (vs 255 if clamped at y=30).
      final midIdx =
          ((15 * dpr).round() * img!.width + (150 * dpr).round()) * 4;
      expect(
        d[midIdx],
        lessThan(248),
        reason:
            'Vertical taps past the sharp edge (y=30) must sample the black band below; got ${d[midIdx]}',
      );
    },
  );

  testWidgets(
    'ProgressiveBlur resolves nested rounded clips without losing larger outer superellipse corners (#619)',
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

      // (label, innerPadding, innerRadius)
      final cases = [
        ('flush r=8 in squircle r=38', EdgeInsets.zero, 8.0),
        ('flush RRect(38) in squircle r=38', EdgeInsets.zero, 38.0),
        (
          '4pt inset r=8 in squircle r=38',
          const EdgeInsets.symmetric(horizontal: 4),
          8.0,
        ),
        (
          '60pt inset r=16 in squircle r=38',
          const EdgeInsets.symmetric(horizontal: 60),
          16.0,
        ),
        (
          'half-width left r=12 in squircle r=38',
          const EdgeInsets.only(right: 192),
          12.0,
        ),
      ];

      for (final (label, inset, innerR) in cases) {
        Future<({Uint8List rgba, int w, int h})> pump(bool withBlur) async {
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ColoredBox(
                  color: const Color(0xFF000000),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 8,
                        top: 100,
                        width: 384,
                        height: 360,
                        child: ClipRSuperellipse(
                          borderRadius: BorderRadius.circular(38),
                          child: Padding(
                            padding: inset,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(innerR),
                              child: Stack(
                                children: [
                                  const Positioned.fill(
                                    child: ColoredBox(color: Color(0xFFFFFFFF)),
                                  ),
                                  if (withBlur)
                                    const Positioned(
                                      left: 0,
                                      top: 0,
                                      right: 0,
                                      height: 60,
                                      child: ProgressiveBlur(
                                        maxSigma: 18,
                                        falloff: 2.0,
                                      ),
                                    ),
                                ],
                              ),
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
          await tester.pump();
          final img = await tester.runAsync(
            () => (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: dpr),
          );
          try {
            final bytes = await tester.runAsync(
              () => img!.toByteData(format: ui.ImageByteFormat.rawRgba),
            );
            return (
              rgba: Uint8List.fromList(bytes!.buffer.asUint8List()),
              w: img!.width,
              h: img.height,
            );
          } finally {
            img?.dispose();
          }
        }

        final ref = await pump(false);
        final blurred = await pump(true);
        double maxDrop = 0.0;
        var worst = '';
        for (var py = (100 * dpr).floor(); py < (164 * dpr).ceil(); py++) {
          for (var px = (8 * dpr).floor(); px < (392 * dpr).ceil(); px++) {
            final i = (py * ref.w + px) * 4;
            if (ref.rgba[i] < 254) {
              continue;
            }
            final drop = (ref.rgba[i] - blurred.rgba[i]).toDouble();
            if (drop > maxDrop) {
              maxDrop = drop;
              worst = '(${px / dpr}, ${py / dpr}) '
                  'ref=${ref.rgba[i]} blur=${blurred.rgba[i]}';
            }
          }
        }
        expect(
          maxDrop,
          lessThanOrEqualTo(2.0),
          reason: '$label maxDrop=$maxDrop at $worst',
        );
      }
    },
  );

  testWidgets(
    'ProgressiveBlur clamps leftToRight and rightToLeft strips inside ClipRSuperellipse and keeps sharp edges open (#619)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      for (final dir in [
        ProgressiveBlurDirection.leftToRight,
        ProgressiveBlurDirection.rightToLeft,
      ]) {
        final isLeft = dir == ProgressiveBlurDirection.leftToRight;
        Future<({Uint8List rgba, int w, int h})> pump(bool withBlur) async {
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ColoredBox(
                  color: const Color(0xFF000000),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 40,
                        top: 40,
                        width: 320,
                        height: 320,
                        child: ClipRSuperellipse(
                          borderRadius: BorderRadius.circular(38),
                          child: Stack(
                            children: [
                              const Positioned.fill(
                                child: ColoredBox(color: Color(0xFFFFFFFF)),
                              ),
                              if (withBlur)
                                Positioned(
                                  top: 0,
                                  bottom: 0,
                                  left: isLeft ? 0 : null,
                                  right: isLeft ? null : 0,
                                  width: 60,
                                  child: ProgressiveBlur(
                                    direction: dir,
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
          await tester.pump();
          final img = await tester.runAsync(
            () => (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: dpr),
          );
          try {
            final bytes = await tester.runAsync(
              () => img!.toByteData(format: ui.ImageByteFormat.rawRgba),
            );
            return (
              rgba: Uint8List.fromList(bytes!.buffer.asUint8List()),
              w: img!.width,
              h: img.height,
            );
          } finally {
            img?.dispose();
          }
        }

        final ref = await pump(false);
        final blurred = await pump(true);
        double maxDrop = 0.0;
        var worst = '';
        for (var py = (40 * dpr).floor(); py < (360 * dpr).ceil(); py++) {
          for (var px = (40 * dpr).floor(); px < (360 * dpr).ceil(); px++) {
            final i = (py * ref.w + px) * 4;
            if (ref.rgba[i] < 254) {
              continue;
            }
            final drop = (ref.rgba[i] - blurred.rgba[i]).toDouble();
            if (drop > maxDrop) {
              maxDrop = drop;
              worst = '(${px / dpr}, ${py / dpr}) '
                  'ref=${ref.rgba[i]} blur=${blurred.rgba[i]}';
            }
          }
        }
        expect(
          maxDrop,
          lessThanOrEqualTo(2.0),
          reason: '$dir maxDrop=$maxDrop at $worst',
        );

        // Verify opposite sharp edge remains open horizontally.
        final openKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: openKey,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: isLeft ? 30 : 0,
                      right: isLeft ? 0 : 30,
                      child: const ColoredBox(color: Color(0xFF000000)),
                    ),
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: isLeft ? 0 : null,
                      right: isLeft ? null : 0,
                      width: 30,
                      child: ProgressiveBlur(
                        direction: dir,
                        maxSigma: 18,
                        falloff: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final openImg = await tester.runAsync(
          () => (openKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: dpr),
        );
        final openBytes = await tester.runAsync(
          () => openImg!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        final d = openBytes!.buffer.asUint8List();
        final sampleX = isLeft ? 15.0 : 385.0;
        final idx =
            ((200 * dpr).round() * openImg!.width + (sampleX * dpr).round()) *
                4;
        openImg.dispose();
        expect(
          d[idx],
          lessThan(248),
          reason: '$dir sharp edge must sample black band past width=30; '
              'got ${d[idx]}',
        );
      }
    },
  );

  testWidgets(
    'GlassScaffold with custom background and edgeStyle: .blur preserves rounded top-left corner during CupertinoPageRoute push (#741)',
    skip: skip,
    (tester) async {
      const dpr = 1.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(393, 852);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);

      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      await tester.runAsync(() => ProgressiveBlur.preload());

      Future<
          ({
            ({int r, int g, int b, int a}) corner1,
            ({int r, int g, int b, int a}) corner2,
            ({int r, int g, int b, int a}) corner3,
            ({int r, int g, int b, int a}) interior,
          })> sampleCorner({
        required GlassScrollEdgeStyle edgeStyle,
        required double maxSigma,
      }) async {
        final rootKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: rootKey,
            child: LiquidGlassWidgets.wrap(
              child: CupertinoApp(
                theme: const CupertinoThemeData(brightness: Brightness.dark),
                home: Builder(
                  builder: (context) => CupertinoPageScaffold(
                    backgroundColor: const Color(0xFFFBEFBD),
                    child: Center(
                      child: CupertinoButton(
                        onPressed: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => GlassScaffold(
                              edgeFade: true,
                              bottomEdgeFade: null,
                              edgeStyle: edgeStyle,
                              maxSigma: maxSigma,
                              edgeToEdge: true,
                              extendBody: true,
                              enableBackgroundSampling: false,
                              appBar: const GlassAppBar(
                                title: Text('Details'),
                                surfaceStyle:
                                    GlassAppBarSurfaceStyle.transparent,
                              ),
                              background: Stack(
                                fit: StackFit.expand,
                                children: [
                                  const ColoredBox(color: Color(0xFF151524)),
                                  Positioned(
                                    top: -280,
                                    left: -80,
                                    child: SizedBox.square(
                                      dimension: 560,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            colors: const [
                                              Color(0xFF5847A0),
                                              Color(0xFF151524),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              body: const SizedBox.expand(),
                            ),
                          ),
                        ),
                        child: const Text('Push'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Push'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        final img = await tester.runAsync(
          () => (rootKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: dpr),
        );
        try {
          final bytes = await tester.runAsync(
            () => img!.toByteData(format: ui.ImageByteFormat.rawRgba),
          );
          final data = bytes!.buffer.asUint8List();
          ({int r, int g, int b, int a}) pixelAt(int x, int y) {
            final px = (x * dpr).round();
            final py = (y * dpr).round();
            final idx = (py * img!.width + px) * 4;
            return (
              r: data[idx],
              g: data[idx + 1],
              b: data[idx + 2],
              a: data[idx + 3],
            );
          }

          return (
            corner1: pixelAt(142, 2),
            corner2: pixelAt(150, 5),
            corner3: pixelAt(145, 18),
            interior: pixelAt(240, 20),
          );
        } finally {
          img?.dispose();
          await tester.pumpAndSettle();
        }
      }

      final ref = await sampleCorner(
        edgeStyle: GlassScrollEdgeStyle.soft,
        maxSigma: 18,
      );
      final blurred = await sampleCorner(
        edgeStyle: GlassScrollEdgeStyle.blur,
        maxSigma: 18,
      );

      for (final (label, r, b) in [
        ('(142, 2)', ref.corner1, blurred.corner1),
        ('(150, 5)', ref.corner2, blurred.corner2),
        ('(145, 18)', ref.corner3, blurred.corner3),
      ]) {
        expect(
          (b.r - r.r).abs(),
          lessThanOrEqualTo(3),
          reason: 'Exterior corner $label must preserve underlying yellow page '
              'ref=$r, got blurred=$b',
        );
        expect(
          (b.g - r.g).abs(),
          lessThanOrEqualTo(3),
          reason: 'Exterior corner $label ref=$r, got blurred=$b',
        );
        expect(
          (b.b - r.b).abs(),
          lessThanOrEqualTo(3),
          reason: 'Exterior corner $label ref=$r, got blurred=$b',
        );
      }

      // Interior pixels inside the incoming page stay dark purple (not replaced
      // by the exterior yellow backdrop).
      expect(
        blurred.interior.r,
        lessThan(100),
        reason: 'Interior pixel (240, 20) must remain dark purple; '
            'got ${blurred.interior}',
      );
      expect(
        blurred.interior.b,
        greaterThan(blurred.interior.r),
        reason: 'Interior pixel (240, 20) must retain purple hue; '
            'got ${blurred.interior}',
      );
    },
  );
}

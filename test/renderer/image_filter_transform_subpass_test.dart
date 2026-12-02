import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Measures the bounding box of non-white pixels (the dark glass pill) in a
/// captured RGBA image, in logical pixels.
Rect _findGlassPixelBounds(
  ui.Image image,
  ByteData rgba,
  double dpr, {
  int lumaThreshold = 230,
  Rect? searchRect,
}) {
  final data = rgba.buffer.asUint8List();
  final w = image.width;
  final h = image.height;
  final startX =
      searchRect == null ? 0 : (searchRect.left * dpr).floor().clamp(0, w);
  final startY =
      searchRect == null ? 0 : (searchRect.top * dpr).floor().clamp(0, h);
  final endX =
      searchRect == null ? w : (searchRect.right * dpr).ceil().clamp(0, w);
  final endY =
      searchRect == null ? h : (searchRect.bottom * dpr).ceil().clamp(0, h);
  var minX = w;
  var minY = h;
  var maxX = -1;
  var maxY = -1;
  for (var y = startY; y < endY; y++) {
    for (var x = startX; x < endX; x++) {
      final i = (y * w + x) * 4;
      final luma =
          0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
      if (luma < lumaThreshold) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) return Rect.zero;
  return Rect.fromLTRB(
      minX / dpr, minY / dpr, (maxX + 1) / dpr, (maxY + 1) / dpr);
}

void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  testWidgets(
    'GlassButton stays aligned with its content under full-screen '
    'ScaleTransition with filterQuality (CupertinoSheetRoute, #591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final boundaryKey = GlobalKey();
      final buttonKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: ScaleTransition(
                scale: const AlwaysStoppedAnimation<double>(0.85),
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 20,
                        top: 40,
                        child: GlassContainer(
                          key: buttonKey,
                          width: 80,
                          height: 48,
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          settings: LiquidGlassSettings.ios27Dark,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 24),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expected = tester.getRect(find.byKey(buttonKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final actual = _findGlassPixelBounds(image!, bytes!, dpr);
      expect(actual.isEmpty, isFalse, reason: 'Glass pill was not rendered');
      expect(
        actual.center.dx,
        moreOrLessEquals(expected.center.dx, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.center.dy,
        moreOrLessEquals(expected.center.dy, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.width,
        moreOrLessEquals(expected.width, epsilon: 4.0),
        reason: 'actual=$actual vs expected=$expected',
      );
    },
  );

  testWidgets(
    'GlassButton stays aligned under an offset Transform with filterQuality (#591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final boundaryKey = GlobalKey();
      final buttonKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 80,
                    top: 60,
                    width: 240,
                    height: 200,
                    child: Transform.scale(
                      scale: 0.80,
                      alignment: Alignment.topLeft,
                      filterQuality: FilterQuality.medium,
                      child: ColoredBox(
                        color: const Color(0xFFFFFFFF),
                        child: Stack(
                          children: [
                            Positioned(
                              left: 30,
                              top: 40,
                              child: GlassContainer(
                                key: buttonKey,
                                width: 80,
                                height: 48,
                                useOwnLayer: true,
                                quality: GlassQuality.premium,
                                settings: LiquidGlassSettings.ios27Dark,
                                shape: const LiquidRoundedSuperellipse(
                                    borderRadius: 24),
                                child: const SizedBox.expand(),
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

      final expected = tester.getRect(find.byKey(buttonKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final actual = _findGlassPixelBounds(image!, bytes!, dpr);
      expect(actual.isEmpty, isFalse, reason: 'Glass pill was not rendered');
      expect(
        actual.center.dx,
        moreOrLessEquals(expected.center.dx, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.center.dy,
        moreOrLessEquals(expected.center.dy, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.width,
        moreOrLessEquals(expected.width, epsilon: 4.0),
        reason: 'actual=$actual vs expected=$expected',
      );
    },
  );

  testWidgets(
    'Direct-wrapped Transform.scale with filterQuality (no ColoredBox) (#591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final boundaryKey = GlobalKey();
      final buttonKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  Positioned(
                    left: 80,
                    top: 60,
                    child: Transform.scale(
                      scale: 0.80,
                      alignment: Alignment.center,
                      filterQuality: FilterQuality.medium,
                      child: GlassContainer(
                        key: buttonKey,
                        width: 80,
                        height: 48,
                        useOwnLayer: true,
                        quality: GlassQuality.premium,
                        settings: LiquidGlassSettings.ios27Dark,
                        shape:
                            const LiquidRoundedSuperellipse(borderRadius: 24),
                        child: const SizedBox.expand(),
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

      final expected = tester.getRect(find.byKey(buttonKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final actual = _findGlassPixelBounds(image!, bytes!, dpr);
      expect(actual.isEmpty, isFalse, reason: 'Glass pill was not rendered');
      expect(
        actual.center.dx,
        moreOrLessEquals(expected.center.dx, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.center.dy,
        moreOrLessEquals(expected.center.dy, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.width,
        moreOrLessEquals(expected.width, epsilon: 4.0),
        reason: 'actual=$actual vs expected=$expected',
      );
    },
  );

  testWidgets(
    'Grouped glass (useOwnLayer: false) stays aligned under ScaleTransition with filterQuality (#591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final boundaryKey = GlobalKey();
      final buttonKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: ScaleTransition(
                scale: const AlwaysStoppedAnimation<double>(0.85),
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF),
                  child: AdaptiveLiquidGlassLayer(
                    quality: GlassQuality.premium,
                    settings: LiquidGlassSettings.ios27Dark,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 20,
                          top: 40,
                          child: GlassContainer(
                            key: buttonKey,
                            width: 80,
                            height: 48,
                            useOwnLayer: false,
                            quality: GlassQuality.premium,
                            shape: const LiquidRoundedSuperellipse(
                                borderRadius: 24),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expected = tester.getRect(find.byKey(buttonKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final actual = _findGlassPixelBounds(image!, bytes!, dpr);
      expect(actual.isEmpty, isFalse, reason: 'Glass pill was not rendered');
      expect(
        actual.center.dx,
        moreOrLessEquals(expected.center.dx, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.center.dy,
        moreOrLessEquals(expected.center.dy, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.width,
        moreOrLessEquals(expected.width, epsilon: 4.0),
        reason: 'actual=$actual vs expected=$expected',
      );
    },
  );

  testWidgets(
    'Glass stays aligned across animated ScaleTransition frames (1.0 -> 0.85 -> 0.92 -> 1.0) (#591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final scale = ValueNotifier<double>(1.0);
      addTearDown(scale.dispose);
      final boundaryKey = GlobalKey();
      final buttonKey = GlobalKey();

      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: ValueListenableBuilder<double>(
                valueListenable: scale,
                builder: (context, value, child) => ScaleTransition(
                  scale: AlwaysStoppedAnimation<double>(value),
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.medium,
                  child: child,
                ),
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 20,
                        top: 40,
                        child: GlassContainer(
                          key: buttonKey,
                          width: 80,
                          height: 48,
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          settings: LiquidGlassSettings.ios27Dark,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 24),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      for (final targetScale in <double>[1.0, 0.85, 0.92, 1.0]) {
        scale.value = targetScale;
        await tester.pumpAndSettle();

        final expected = tester.getRect(find.byKey(buttonKey));
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final bytes = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        try {
          final actual = _findGlassPixelBounds(image!, bytes!, dpr);
          expect(
            actual.isEmpty,
            isFalse,
            reason: 'scale=$targetScale: glass pill was not rendered',
          );
          expect(
            actual.center.dx,
            moreOrLessEquals(expected.center.dx, epsilon: 2.0),
            reason: 'scale=$targetScale: actual=$actual vs expected=$expected',
          );
          expect(
            actual.center.dy,
            moreOrLessEquals(expected.center.dy, epsilon: 2.0),
            reason: 'scale=$targetScale: actual=$actual vs expected=$expected',
          );
          expect(
            actual.width,
            moreOrLessEquals(expected.width, epsilon: 4.0),
            reason: 'scale=$targetScale: actual=$actual vs expected=$expected',
          );
        } finally {
          image?.dispose();
        }
      }
    },
  );

  testWidgets(
    'Double-nested ScaleTransition with filterQuality (stacked CupertinoSheetRoute) (#591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 400 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final boundaryKey = GlobalKey();
      final buttonKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: ScaleTransition(
                scale: const AlwaysStoppedAnimation<double>(0.85),
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF),
                  child: ScaleTransition(
                    scale: const AlwaysStoppedAnimation<double>(0.90),
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                    child: ColoredBox(
                      color: const Color(0xFFFFFFFF),
                      child: Stack(
                        children: [
                          Positioned(
                            left: 20,
                            top: 40,
                            child: GlassContainer(
                              key: buttonKey,
                              width: 80,
                              height: 48,
                              useOwnLayer: true,
                              quality: GlassQuality.premium,
                              settings: LiquidGlassSettings.ios27Dark,
                              shape: const LiquidRoundedSuperellipse(
                                  borderRadius: 24),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expected = tester.getRect(find.byKey(buttonKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final actual = _findGlassPixelBounds(image!, bytes!, dpr);
      expect(actual.isEmpty, isFalse, reason: 'Glass pill was not rendered');
      expect(
        actual.center.dx,
        moreOrLessEquals(expected.center.dx, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.center.dy,
        moreOrLessEquals(expected.center.dy, epsilon: 2.0),
        reason: 'actual=$actual vs expected=$expected',
      );
      expect(
        actual.width,
        moreOrLessEquals(expected.width, epsilon: 4.0),
        reason: 'actual=$actual vs expected=$expected',
      );
    },
  );

  testWidgets(
    'Real showCupertinoSheet keeps glass aligned on parent page AND sheet page (resting and mid-transition) (#591)',
    skip: skip,
    (tester) async {
      const dpr = 2.0;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(400 * dpr, 800 * dpr);
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
      );

      final boundaryKey = GlobalKey();
      final parentScaffoldKey = GlobalKey();
      final sheetScaffoldKey = GlobalKey();
      final sheetButtonKey = GlobalKey();
      final parentButtonKey = GlobalKey();
      late BuildContext homeContext;

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            home: Builder(
              builder: (context) {
                homeContext = context;
                return CupertinoPageScaffold(
                  key: parentScaffoldKey,
                  backgroundColor: const Color(0xFFFFFFFF),
                  child: Stack(
                    children: [
                      // Visible near the top of the pushed-back parent page
                      // while the sheet is mid-slide.
                      Positioned(
                        left: 40,
                        top: 40,
                        child: GlassContainer(
                          key: parentButtonKey,
                          width: 80,
                          height: 48,
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          settings: LiquidGlassSettings.ios27Dark,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 24),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      showCupertinoSheet<void>(
        context: homeContext,
        builder: (context) => CupertinoPageScaffold(
          key: sheetScaffoldKey,
          backgroundColor: const Color(0xFFFFFFFF),
          child: Stack(
            children: [
              Positioned(
                left: 40,
                top: 60,
                child: GlassContainer(
                  key: sheetButtonKey,
                  width: 80,
                  height: 48,
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: LiquidGlassSettings.ios27Dark,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      );

      // 1) Mid-transition (~150ms into the slide-up animation).
      // Both the pushed-back parent page (scaled via delegated ScaleTransition
      // with filterQuality: .medium) and the sliding sheet page are visible.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      {
        final parentRect = tester.getRect(find.byKey(parentScaffoldKey));
        final sheetRect = tester.getRect(find.byKey(sheetScaffoldKey));
        final expectedSheet = tester.getRect(find.byKey(sheetButtonKey));
        final expectedParent = tester.getRect(find.byKey(parentButtonKey));
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final bytes = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        try {
          // Verify parent page button (visible above the rising sheet,
          // under the delegated ScaleTransition with filterQuality: .medium).
          final parentVisibleRect = Rect.fromLTRB(
            parentRect.left + 12,
            parentRect.top + 12,
            parentRect.right - 12,
            (sheetRect.top - 10).clamp(parentRect.top + 12, 800.0),
          );
          final actualParent = _findGlassPixelBounds(
            image!,
            bytes!,
            dpr,
            lumaThreshold: 170,
            searchRect: parentVisibleRect,
          );
          expect(
            actualParent.isEmpty,
            isFalse,
            reason: 'mid-transition parent: not rendered',
          );
          expect(
            actualParent.center.dx,
            moreOrLessEquals(expectedParent.center.dx, epsilon: 3.0),
            reason:
                'mid-transition parent: actual=$actualParent vs expected=$expectedParent',
          );
          expect(
            actualParent.center.dy,
            moreOrLessEquals(expectedParent.center.dy, epsilon: 3.0),
            reason:
                'mid-transition parent: actual=$actualParent vs expected=$expectedParent',
          );
          expect(
            actualParent.width,
            moreOrLessEquals(expectedParent.width, epsilon: 4.0),
            reason:
                'mid-transition parent: actual=$actualParent vs expected=$expectedParent',
          );

          // Verify sheet page button.
          final actual = _findGlassPixelBounds(
            image,
            bytes,
            dpr,
            searchRect: sheetRect.deflate(20),
          );
          expect(actual.isEmpty, isFalse,
              reason: 'mid-transition: not rendered');
          expect(
            actual.center.dx,
            moreOrLessEquals(expectedSheet.center.dx, epsilon: 3.0),
            reason: 'mid-transition: actual=$actual vs expected=$expectedSheet',
          );
          expect(
            actual.center.dy,
            moreOrLessEquals(expectedSheet.center.dy, epsilon: 3.0),
            reason: 'mid-transition: actual=$actual vs expected=$expectedSheet',
          );
          expect(
            actual.width,
            moreOrLessEquals(expectedSheet.width, epsilon: 4.0),
            reason: 'mid-transition: actual=$actual vs expected=$expectedSheet',
          );
        } finally {
          image?.dispose();
        }
      }

      // 2) Fully settled sheet.
      await tester.pumpAndSettle();
      {
        final sheetRect = tester.getRect(find.byKey(sheetScaffoldKey));
        final expected = tester.getRect(find.byKey(sheetButtonKey));
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final bytes = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        try {
          final actual = _findGlassPixelBounds(
            image!,
            bytes!,
            dpr,
            searchRect: sheetRect.deflate(20),
          );
          expect(actual.isEmpty, isFalse, reason: 'settled: not rendered');
          expect(
            actual.center.dx,
            moreOrLessEquals(expected.center.dx, epsilon: 2.0),
            reason: 'settled: actual=$actual vs expected=$expected',
          );
          expect(
            actual.center.dy,
            moreOrLessEquals(expected.center.dy, epsilon: 2.0),
            reason: 'settled: actual=$actual vs expected=$expected',
          );
          expect(
            actual.width,
            moreOrLessEquals(expected.width, epsilon: 4.0),
            reason: 'settled: actual=$actual vs expected=$expected',
          );
        } finally {
          image?.dispose();
        }
      }
    },
  );
}

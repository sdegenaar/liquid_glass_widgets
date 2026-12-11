import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_glow.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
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
          // iOS 27 dark 48 pt glass over white renders at ~185/255 (dimmed
          // slightly by the sheet barrier), while the dimmed white scaffold
          // stays well above 200/255.
          final actualParent = _findGlassPixelBounds(
            image!,
            bytes!,
            dpr,
            lumaThreshold: 200,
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

  testWidgets(
    'GlassEffect captureImage path stays aligned under offset Transform with filterQuality (#591)',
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

      final boundaryKey = GlobalKey();
      final bgKey = GlobalKey();
      final pillKey = GlobalKey();

      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.light),
          home: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Stack(
                children: [
                  // Offset by (0, 80) just like CupertinoSheetRoute's topGap,
                  // and scaled via ImageFilterLayer (filterQuality: .medium).
                  Positioned(
                    left: 0,
                    top: 80,
                    width: 400,
                    height: 240,
                    child: Transform.scale(
                      scale: 0.85,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                      child: Stack(
                        children: [
                          // Captured background: bright BLUE on top half
                          // (y = 0..120), bright RED on bottom half (y = 120..240).
                          RepaintBoundary(
                            key: bgKey,
                            child: const Column(
                              children: [
                                Expanded(
                                  child: ColoredBox(
                                    color: Color(0xFF0000FF),
                                    child: SizedBox.expand(),
                                  ),
                                ),
                                Expanded(
                                  child: ColoredBox(
                                    color: Color(0xFFFF0000),
                                    child: SizedBox.expand(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // GlassEffect pill sitting squarely inside the RED
                          // bottom half (y = 140..188). If captureOrigin were
                          // shifted by the +80 top offset, it would sample BLUE
                          // from the top half instead of RED.
                          Positioned(
                            left: 140,
                            top: 140,
                            width: 120,
                            height: 48,
                            child: GlassEffect(
                              key: pillKey,
                              backgroundKey: bgKey,
                              quality: GlassQuality.premium,
                              interactionIntensity: 1.0,
                              settings: const LiquidGlassSettings(
                                blur: 0,
                                thickness: 12,
                                refractiveIndex: 1.08,
                                glassColor: Color(0x10FFFFFF),
                              ),
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 24,
                              ),
                              child: const SizedBox.expand(),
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
      // Let GlassEffect's capture ticker fire and populate _backgroundImage.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      final pillRect = tester.getRect(find.byKey(pillKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      // Sample the center pixel of the GlassEffect pill on screen.
      final cx = (pillRect.center.dx * dpr).round().clamp(0, image!.width - 1);
      final cy = (pillRect.center.dy * dpr).round().clamp(0, image.height - 1);
      final idx = (cy * image.width + cx) * 4;
      final data = bytes!.buffer.asUint8List();
      final r = data[idx];
      final b = data[idx + 2];
      // Must sample RED (not BLUE shifted down by 80pt!).
      expect(
        r,
        greaterThan(180),
        reason:
            'center RGB=($r,${data[idx + 1]},$b) at ($cx,$cy) for pillRect=$pillRect',
      );
      expect(
        b,
        lessThan(100),
        reason:
            'center RGB=($r,${data[idx + 1]},$b) at ($cx,$cy) for pillRect=$pillRect',
      );
    },
  );

  testWidgets(
    'Touch specular glow coordinates stay in pre-filter subpass space under offset Transform with filterQuality (#591)',
    skip: skip,
    (tester) async {
      await tester.runAsync(
        () => LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.always,
        ),
      );
      final glowLayerKey = GlobalKey<GlassGlowLayerState>();
      final glassKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: Stack(
              children: [
                Positioned(
                  left: 50,
                  top: 80,
                  width: 300,
                  height: 300,
                  child: Transform.scale(
                    scale: 0.80,
                    alignment: Alignment.topLeft,
                    filterQuality: FilterQuality.medium,
                    child: GlassGlowLayer(
                      key: glowLayerKey,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 20,
                            top: 30,
                            width: 80,
                            height: 48,
                            child: LiquidGlassLayer(
                              key: glassKey,
                              settings: LiquidGlassSettings.ios27Dark,
                              child: const LiquidGlass.grouped(
                                shape: LiquidRoundedSuperellipse(
                                  borderRadius: 24,
                                ),
                                child: SizedBox.expand(),
                              ),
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
      );
      await tester.pumpAndSettle();

      // Trigger touch at (60, 54) in GlassGlowLayer-local (= Transform.child)
      // space. In root screen space this would be (50 + 60*0.8, 80 + 54*0.8) =
      // (98, 123.2); in Transform.child pre-filter subpass space it must stay
      // (60, 54).
      glowLayerKey.currentState!.updateTouch(
        const Offset(60, 54),
        radius: 60,
        color: const Color(0xFFFFFFFF),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // Find the RenderLiquidGlassLayer inside LiquidGlassLayer.
      RenderLiquidGlassLayer? layerRo;
      void visit(RenderObject node) {
        if (node is RenderLiquidGlassLayer) {
          layerRo = node;
          return;
        }
        node.visitChildren(visit);
      }

      visit(tester.renderObject(find.byKey(glassKey)));
      expect(layerRo, isNotNull);
      expect(layerRo!.touchPosition.dx, moreOrLessEquals(60.0, epsilon: 1.0));
      expect(layerRo!.touchPosition.dy, moreOrLessEquals(54.0, epsilon: 1.0));

      glowLayerKey.currentState!.removeTouch();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ProgressiveBlur gradient aligns with its box under offset Transform with filterQuality (#591)',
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
                  // Offset by top: 100 and scaled via ImageFilterLayer.
                  Positioned(
                    left: 0,
                    top: 100,
                    width: 400,
                    height: 240,
                    child: Transform.scale(
                      scale: 0.85,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                      child: Stack(
                        children: [
                          // Alternating 4pt vertical black/white stripes.
                          Positioned.fill(
                            child: CustomPaint(painter: _StripePainter()),
                          ),
                          // Top-to-bottom ProgressiveBlur over y = 0..100 in
                          // Transform.child space: strong blur at top, sharp at bottom.
                          Positioned(
                            left: 0,
                            top: 0,
                            right: 0,
                            height: 100,
                            child: ProgressiveBlur(
                              key: blurKey,
                              direction: ProgressiveBlurDirection.topToBottom,
                              maxSigma: 14,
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

      // Measure horizontal luma range across the middle 50% of a scanline.
      // Blurred stripes have small contrast; sharp stripes have ~255 contrast.
      double rowContrast(double logicalY) {
        final y = (logicalY * dpr).round().clamp(0, image!.height - 1);
        final x0 = ((blurRect.left + blurRect.width * 0.25) * dpr).round();
        final x1 = ((blurRect.left + blurRect.width * 0.75) * dpr).round();
        final data = bytes!.buffer.asUint8List();
        var minL = 255.0;
        var maxL = 0.0;
        for (var x = x0; x < x1; x++) {
          final i = (y * image.width + x) * 4;
          final l =
              0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
          if (l < minL) minL = l;
          if (l > maxL) maxL = l;
        }
        return maxL - minL;
      }

      final topContrast = rowContrast(blurRect.top + blurRect.height * 0.12);
      final bottomContrast = rowContrast(blurRect.top + blurRect.height * 0.92);
      // Top must be heavily blurred (low contrast), bottom must be sharp.
      expect(
        topContrast,
        lessThan(60.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
      expect(
        bottomContrast,
        greaterThan(160.0),
        reason: 'topContrast=$topContrast bottomContrast=$bottomContrast',
      );
    },
  );

  testWidgets(
    'GlassScaffold (hoisted GlassBackdropGroup) transitions cleanly when pushed back by showCupertinoSheet (#591)',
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

      final boundaryKey = GlobalKey();
      final sheetScaffoldKey = GlobalKey();
      final sheetButtonKey = GlobalKey();
      late BuildContext homeContext;

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            home: Builder(
              builder: (context) {
                homeContext = context;
                return GlassScaffold(
                  backgroundColor: const Color(0xFFFFFFFF),
                  appBar: GlassAppBar(
                    title: const Text('Home'),
                    actions: [
                      GlassButton(
                        icon: const Icon(CupertinoIcons.add),
                        label: 'Add',
                        onTap: () {},
                      ),
                    ],
                  ),
                  body: const SizedBox.expand(),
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

      // Mid-transition and settled must render with zero exceptions and
      // accurate pill bounds.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      final sheetRect = tester.getRect(find.byKey(sheetScaffoldKey));
      final expected = tester.getRect(find.byKey(sheetButtonKey));
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      addTearDown(() => image?.dispose());

      final actual = _findGlassPixelBounds(
        image!,
        bytes!,
        dpr,
        searchRect: sheetRect.deflate(20),
      );
      expect(actual.isEmpty, isFalse);
      expect(
          actual.center.dx, moreOrLessEquals(expected.center.dx, epsilon: 2.0));
      expect(
          actual.center.dy, moreOrLessEquals(expected.center.dy, epsilon: 2.0));
      expect(actual.width, moreOrLessEquals(expected.width, epsilon: 4.0));
    },
  );
}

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

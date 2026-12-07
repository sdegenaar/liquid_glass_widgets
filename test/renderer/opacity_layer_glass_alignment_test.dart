import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';

RenderLiquidGlassLayer? _findGlassLayer(WidgetTester tester, Finder root) {
  RenderLiquidGlassLayer? found;
  void walk(Element el) {
    if (found != null) return;
    if (el.renderObject is RenderLiquidGlassLayer) {
      found = el.renderObject as RenderLiquidGlassLayer;
      return;
    }
    el.visitChildren(walk);
  }

  tester.element(root).visitChildren(walk);
  return found;
}

/// Counts pixels within [logicalRect] whose RGB differs from [bg] by more than
/// [threshold] in any channel.
int _countNonBgPixels(
  ui.Image image,
  ByteData rgba,
  double dpr,
  Rect logicalRect,
  Color bg, {
  int threshold = 10,
}) {
  final data = rgba.buffer.asUint8List();
  final bgR = (bg.r * 255).round();
  final bgG = (bg.g * 255).round();
  final bgB = (bg.b * 255).round();
  final x0 = (logicalRect.left * dpr).round().clamp(0, image.width - 1);
  final y0 = (logicalRect.top * dpr).round().clamp(0, image.height - 1);
  final x1 = (logicalRect.right * dpr).round().clamp(0, image.width);
  final y1 = (logicalRect.bottom * dpr).round().clamp(0, image.height);
  var count = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = (y * image.width + x) * 4;
      if ((data[i] - bgR).abs() > threshold ||
          (data[i + 1] - bgG).abs() > threshold ||
          (data[i + 2] - bgB).abs() > threshold) {
        count++;
      }
    }
  }
  return count;
}

/// Computes the centroid (in logical coordinates) of all pixels in [searchRect]
/// that differ from [bg] by more than [threshold].
Offset? _nonBgCentroidLogical(
  ui.Image image,
  ByteData rgba,
  double dpr,
  Rect searchRect,
  Color bg, {
  int threshold = 12,
}) {
  final data = rgba.buffer.asUint8List();
  final bgR = (bg.r * 255).round();
  final bgG = (bg.g * 255).round();
  final bgB = (bg.b * 255).round();
  final x0 = (searchRect.left * dpr).round().clamp(0, image.width - 1);
  final y0 = (searchRect.top * dpr).round().clamp(0, image.height - 1);
  final x1 = (searchRect.right * dpr).round().clamp(0, image.width);
  final y1 = (searchRect.bottom * dpr).round().clamp(0, image.height);
  var sumX = 0.0;
  var sumY = 0.0;
  var count = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = (y * image.width + x) * 4;
      if ((data[i] - bgR).abs() > threshold ||
          (data[i + 1] - bgG).abs() > threshold ||
          (data[i + 2] - bgB).abs() > threshold) {
        sumX += (x + 0.5) / dpr;
        sumY += (y + 0.5) / dpr;
        count++;
      }
    }
  }
  if (count == 0) return null;
  return Offset(sumX / count, sumY / count);
}

void main() {
  final skipImpeller = !ui.ImageFilter.isShaderFilterSupported;

  tearDownAll(LiquidGlassRenderObject.resetOpacityDummyImageForTesting);

  group('hasEnclosingTranslucentOpacity precedence (#607)', () {
    testWidgets(
      'distinguishes translucent Opacity/SliverOpacity/FadeTransition from '
      'opaque (1.0), zero (0.0), and closer bounded BackdropFilter/ImageFilterTransform',
      (tester) async {
        final keyOpacityHalf = GlobalKey();
        final keyOpacityOne = GlobalKey();
        final keyOpacityZero = GlobalKey();
        final keyFadeHalf = GlobalKey();
        final keySliverOpacityHalf = GlobalKey();
        final keySliverOpacityOne = GlobalKey();
        final keySliverOpacityZero = GlobalKey();
        final keySliverFadeHalf = GlobalKey();
        final keyFadeInsideBackdrop = GlobalKey();
        final keyBackdropInsideFade = GlobalKey();
        final keyFadeInsideFilterTransform = GlobalKey();
        final keyFilterTransformInsideFade = GlobalKey();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Opacity(
                    opacity: 0.5,
                    child: SizedBox(key: keyOpacityHalf, width: 44, height: 44),
                  ),
                  Opacity(
                    opacity: 1.0,
                    child: SizedBox(key: keyOpacityOne, width: 44, height: 44),
                  ),
                  Opacity(
                    opacity: 0.0,
                    child: SizedBox(key: keyOpacityZero, width: 44, height: 44),
                  ),
                  FadeTransition(
                    opacity: const AlwaysStoppedAnimation<double>(0.5),
                    child: SizedBox(key: keyFadeHalf, width: 44, height: 44),
                  ),
                  SizedBox(
                    width: 200,
                    height: 300,
                    child: CustomScrollView(
                      slivers: [
                        SliverOpacity(
                          opacity: 0.5,
                          sliver: SliverToBoxAdapter(
                            child: SizedBox(
                              key: keySliverOpacityHalf,
                              width: 44,
                              height: 44,
                            ),
                          ),
                        ),
                        SliverOpacity(
                          opacity: 1.0,
                          sliver: SliverToBoxAdapter(
                            child: SizedBox(
                              key: keySliverOpacityOne,
                              width: 44,
                              height: 44,
                            ),
                          ),
                        ),
                        SliverOpacity(
                          opacity: 0.0,
                          sliver: SliverToBoxAdapter(
                            child: SizedBox(
                              key: keySliverOpacityZero,
                              width: 44,
                              height: 44,
                            ),
                          ),
                        ),
                        SliverFadeTransition(
                          opacity: const AlwaysStoppedAnimation<double>(0.5),
                          sliver: SliverToBoxAdapter(
                            child: SizedBox(
                              key: keySliverFadeHalf,
                              width: 44,
                              height: 44,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Opacity is closer than BackdropFilter → true.
                  BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                    child: FadeTransition(
                      opacity: const AlwaysStoppedAnimation<double>(0.5),
                      child: SizedBox(
                        key: keyFadeInsideBackdrop,
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
                  // BackdropFilter is closer than Opacity → false.
                  FadeTransition(
                    opacity: const AlwaysStoppedAnimation<double>(0.5),
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                      child: SizedBox(
                        key: keyBackdropInsideFade,
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
                  // FadeTransition is closer than ImageFilterLayer transform → true.
                  Transform.scale(
                    scale: 0.9,
                    filterQuality: FilterQuality.low,
                    child: FadeTransition(
                      opacity: const AlwaysStoppedAnimation<double>(0.5),
                      child: SizedBox(
                        key: keyFadeInsideFilterTransform,
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
                  // ImageFilterLayer transform is closer than FadeTransition → false.
                  FadeTransition(
                    opacity: const AlwaysStoppedAnimation<double>(0.5),
                    child: Transform.scale(
                      scale: 0.9,
                      filterQuality: FilterQuality.low,
                      child: SizedBox(
                        key: keyFilterTransformInsideFade,
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        bool check(GlobalKey k) => hasEnclosingTranslucentOpacity(
            k.currentContext!.findRenderObject()!);

        expect(check(keyOpacityHalf), isTrue);
        expect(check(keyOpacityOne), isFalse);
        expect(check(keyOpacityZero), isFalse);
        expect(check(keyFadeHalf), isTrue);
        expect(check(keySliverOpacityHalf), isTrue);
        expect(check(keySliverOpacityOne), isFalse);
        expect(check(keySliverOpacityZero), isFalse);
        expect(check(keySliverFadeHalf), isTrue);
        expect(check(keyFadeInsideBackdrop), isTrue);
        expect(check(keyBackdropInsideFade), isFalse);
        expect(check(keyFadeInsideFilterTransform), isTrue);
        expect(check(keyFilterTransformInsideFade), isFalse);

        // When BackdropFilter wraps a closer FadeTransition,
        // findEnclosingBackdropPassRect(includeOpacity: false) still returns
        // the outer BackdropFilter rect while hasEnclosingTranslucentOpacity
        // reports true.
        final fadeInsideBackdropRo =
            keyFadeInsideBackdrop.currentContext!.findRenderObject()!;
        expect(
          findEnclosingBackdropPassRect(
            fadeInsideBackdropRo,
            includeOpacity: false,
          ),
          isNotNull,
        );
      },
    );
  });

  group('Metal Impeller alignment & zero-overhead FadeTransition (#607)', () {
    testWidgets(
      'all 4 repro cases (none, Fade, Slide, Slide+Fade) and padded Fade '
      'keep glass centered on the button with zero up-left offset',
      skip: skipImpeller,
      (tester) async {
        const dpr = 3.0;
        const bg = Color(0xFF1E88E5);
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(440 * dpr, 700 * dpr);
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        final boundaryKey = GlobalKey();
        final kNone = GlobalKey();
        final kFade = GlobalKey();
        final kSlide = GlobalKey();
        final kSlideFade = GlobalKey();
        final kPaddedFade = GlobalKey();

        const opacity = AlwaysStoppedAnimation<double>(0.5);
        const slide = AlwaysStoppedAnimation<Offset>(Offset(0, -0.5));

        Widget button(Key key) => GlassButton(
              key: key,
              // Empty icon so centroid measures the glass shape purely.
              icon: const SizedBox.shrink(),
              onTap: () {},
              width: 44,
              height: 44,
              useOwnLayer: true,
              quality: GlassQuality.premium,
              // Disable shadows so only the glass body/rim contributes to pixels.
              settings: LiquidGlassSettings.ios27Light,
            );

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: boundaryKey,
              child: ColoredBox(
                color: bg,
                child: Stack(
                  children: [
                    Positioned(left: 340, top: 40, child: button(kNone)),
                    Positioned(
                      left: 340,
                      top: 140,
                      child: FadeTransition(
                        opacity: opacity,
                        child: button(kFade),
                      ),
                    ),
                    Positioned(
                      left: 340,
                      top: 260,
                      child: SlideTransition(
                        position: slide,
                        child: button(kSlide),
                      ),
                    ),
                    Positioned(
                      left: 340,
                      top: 380,
                      child: SlideTransition(
                        position: slide,
                        child: FadeTransition(
                          opacity: opacity,
                          child: button(kSlideFade),
                        ),
                      ),
                    ),
                    // Padded FadeTransition container: Impeller shrinks tight
                    // coverage relative to the FadeTransition layout rect.
                    Positioned(
                      left: 180,
                      top: 480,
                      child: FadeTransition(
                        opacity: opacity,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 160, top: 20),
                          child: button(kPaddedFade),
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

        expect(
          _findGlassLayer(tester, find.byKey(kNone))?.debugPaintedInOpacityPass,
          isFalse,
        );
        expect(
          _findGlassLayer(tester, find.byKey(kFade))?.debugPaintedInOpacityPass,
          isTrue,
        );
        expect(
          _findGlassLayer(tester, find.byKey(kSlide))
              ?.debugPaintedInOpacityPass,
          isFalse,
        );
        expect(
          _findGlassLayer(tester, find.byKey(kSlideFade))
              ?.debugPaintedInOpacityPass,
          isTrue,
        );
        expect(
          _findGlassLayer(tester, find.byKey(kPaddedFade))
              ?.debugPaintedInOpacityPass,
          isTrue,
        );

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final rgba = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        addTearDown(() => image?.dispose());

        // Check every fading case:
        // 1. The old broken region 20 pt up-left of the button must have ZERO
        //    shifted glass pixels.
        // 2. The glass centroid within an inflated search box around the true
        //    button rect must sit within 1.5 pt of the true button center.
        for (final entry in <String, Rect>{
          '1 none': const Rect.fromLTWH(340, 40, 44, 44),
          '2 Fade': const Rect.fromLTWH(340, 140, 44, 44),
          '3 Slide': const Rect.fromLTWH(340, 260 - 22, 44, 44),
          '4 Slide+Fade': const Rect.fromLTWH(340, 380 - 22, 44, 44),
          '5 Padded Fade': const Rect.fromLTWH(340, 500, 44, 44),
        }.entries) {
          final trueRect = entry.value;
          // Patch 16 pt up-left (outside true circle + analytical shadow).
          final upLeftPatch = Rect.fromLTWH(
            trueRect.left - 24,
            trueRect.top - 24,
            14,
            14,
          );
          final shiftedPixels = _countNonBgPixels(
            image!,
            rgba!,
            dpr,
            upLeftPatch,
            bg,
            threshold: 14,
          );
          expect(
            shiftedPixels,
            equals(0),
            reason:
                '${entry.key}: detected $shiftedPixels shifted glass pixels '
                'up-left of $trueRect',
          );

          final centroid = _nonBgCentroidLogical(
            image,
            rgba,
            dpr,
            trueRect.inflate(26),
            bg,
            threshold: 14,
          );
          expect(
            centroid,
            isNotNull,
            reason: '${entry.key}: glass shape was not drawn inside $trueRect',
          );
          expect(
            (centroid!.dx - trueRect.center.dx).abs(),
            lessThan(1.5),
            reason:
                '${entry.key}: X centroid ${centroid.dx} drifted from ${trueRect.center.dx}',
          );
          expect(
            (centroid.dy - trueRect.center.dy).abs(),
            lessThan(1.5),
            reason:
                '${entry.key}: Y centroid ${centroid.dy} drifted from ${trueRect.center.dy}',
          );
        }
      },
    );

    testWidgets(
      'dark mode and grouped AdaptiveLiquidGlassLayer (useOwnLayer: false) '
      'stay pixel-aligned under FadeTransition(0.5)',
      skip: skipImpeller,
      (tester) async {
        const dpr = 3.0;
        const bg = Color(0xFF43A047);
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(440 * dpr, 400 * dpr);
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        final boundaryKey = GlobalKey();
        final kDark = GlobalKey();
        final kGroupA = GlobalKey();
        final kGroupB = GlobalKey();

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark(),
            home: GlassTheme(
              data: const GlassThemeData(
                light: GlassThemeVariant.dark,
                dark: GlassThemeVariant.dark,
              ),
              child: RepaintBoundary(
                key: boundaryKey,
                child: ColoredBox(
                  color: bg,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 340,
                        top: 40,
                        child: FadeTransition(
                          opacity: const AlwaysStoppedAnimation<double>(0.5),
                          child: GlassButton(
                            key: kDark,
                            icon: const SizedBox.shrink(),
                            onTap: () {},
                            width: 44,
                            height: 44,
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 240,
                        top: 160,
                        child: FadeTransition(
                          opacity: const AlwaysStoppedAnimation<double>(0.5),
                          child: AdaptiveLiquidGlassLayer(
                            quality: GlassQuality.premium,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlassButton(
                                  key: kGroupA,
                                  icon: const SizedBox.shrink(),
                                  onTap: () {},
                                  width: 44,
                                  height: 44,
                                  useOwnLayer: false,
                                  quality: GlassQuality.premium,
                                ),
                                const SizedBox(width: 24),
                                GlassButton(
                                  key: kGroupB,
                                  icon: const SizedBox.shrink(),
                                  onTap: () {},
                                  width: 44,
                                  height: 44,
                                  useOwnLayer: false,
                                  quality: GlassQuality.premium,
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
          ),
        );
        await tester.pumpAndSettle();

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final rgba = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        addTearDown(() => image?.dispose());

        for (final entry in <String, Rect>{
          'dark own-layer': const Rect.fromLTWH(340, 40, 44, 44),
          'grouped A': const Rect.fromLTWH(240, 160, 44, 44),
          'grouped B': const Rect.fromLTWH(240 + 44 + 24, 160, 44, 44),
        }.entries) {
          final r = entry.value;
          final upLeftPatch = Rect.fromLTWH(
            r.left - 24,
            r.top - 24,
            14,
            14,
          );
          expect(
            _countNonBgPixels(image!, rgba!, dpr, upLeftPatch, bg,
                threshold: 14),
            equals(0),
            reason: '${entry.key}: detected shifted glass pixels up-left of $r',
          );
          final centroid = _nonBgCentroidLogical(
            image,
            rgba,
            dpr,
            r.inflate(10),
            bg,
            threshold: 14,
          );
          expect(centroid, isNotNull, reason: '${entry.key}: missing pixels');
          expect((centroid!.dx - r.center.dx).abs(), lessThan(1.5));
          // Pass 0 drop shadow sits slightly below (+4 pt), pulling the
          // unweighted centroid ~1–2 pt down while the circle stays centered.
          expect((centroid.dy - r.center.dy).abs(), lessThan(2.5));
        }
      },
    );

    testWidgets(
      'live FadeTransition + SlideTransition switches on Frame 1 with zero '
      'offset flash, zero per-frame repaints while fading/sliding, and '
      'restores live BackdropFilterLayer at opacity 1.0',
      skip: skipImpeller,
      (tester) async {
        const dpr = 3.0;
        const bg = Color(0xFF1E88E5);
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(440 * dpr, 400 * dpr);
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        final opacityCtrl = AnimationController(
          vsync: tester,
          value: 1.0,
          duration: const Duration(milliseconds: 300),
        );
        final slideCtrl = AnimationController(
          vsync: tester,
          value: 0.0,
          duration: const Duration(milliseconds: 300),
        );
        addTearDown(() {
          opacityCtrl.dispose();
          slideCtrl.dispose();
        });

        final boundaryKey = GlobalKey();
        final btnKey = GlobalKey();

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: boundaryKey,
              child: ColoredBox(
                color: bg,
                child: Stack(
                  children: [
                    Positioned(
                      left: 340,
                      top: 140,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset.zero,
                          end: const Offset(0, -1.0),
                        ).animate(slideCtrl),
                        child: FadeTransition(
                          opacity: opacityCtrl,
                          child: GlassButton(
                            key: btnKey,
                            icon: const SizedBox.shrink(),
                            onTap: () {},
                            width: 44,
                            height: 44,
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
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

        final layerRo = _findGlassLayer(tester, find.byKey(btnKey))!;
        expect(layerRo.debugPaintedInOpacityPass, isFalse);

        // Frame 1 crossing 1.0 → 0.96: boundary listener marks dirty BEFORE
        // flushPaint, so Frame 1 itself renders aligned direct-canvas glass
        // with zero offset flash!
        opacityCtrl.value = 0.96;
        await tester.pump();
        expect(layerRo.debugPaintedInOpacityPass, isTrue);

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final frame1Image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final frame1Rgba = await tester.runAsync(
          () => frame1Image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        addTearDown(() => frame1Image?.dispose());
        expect(
          _countNonBgPixels(
            frame1Image!,
            frame1Rgba!,
            dpr,
            const Rect.fromLTWH(340 - 24, 140 - 24, 14, 14),
            bg,
            threshold: 14,
          ),
          equals(0),
          reason: 'Frame 1 of FadeTransition must never flash shifted glass.',
        );

        // Intermediate fade + slide frames must trigger ZERO repaints on the
        // glass layer (Picture-local direct-canvas coordinates stay valid).
        var glassPaintsDuringFade = 0;
        final origOnPaint = debugOnProfilePaint;
        debugOnProfilePaint = (RenderObject ro) {
          if (identical(ro, layerRo)) glassPaintsDuringFade++;
        };
        addTearDown(() => debugOnProfilePaint = origOnPaint);

        for (var i = 1; i <= 8; i++) {
          opacityCtrl.value = 0.96 - i * 0.1;
          slideCtrl.value = i * 0.1;
          await tester.pump();
          expect(layerRo.debugPaintedInOpacityPass, isTrue);
        }
        expect(
          glassPaintsDuringFade,
          equals(0),
          reason: 'Sliding + fading across intermediate frames must incur 0 '
              'RenderLiquidGlassLayer repaints.',
        );

        // Fade to 0.0 and back to 0.5: still 0 repaints needed!
        opacityCtrl.value = 0.0;
        await tester.pump();
        opacityCtrl.value = 0.5;
        await tester.pump();
        expect(layerRo.debugPaintedInOpacityPass, isTrue);

        // Return to 1.0: restores live BackdropFilterLayer on Frame 1!
        opacityCtrl.value = 1.0;
        await tester.pump();
        expect(layerRo.debugPaintedInOpacityPass, isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );

    testWidgets(
      'static Opacity widget transitions 1.0 -> 0.5 -> 1.0 cleanly and '
      'detaches from GlassBackdropGroup.hoisted while fading',
      skip: skipImpeller,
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

        late StateSetter setHostState;
        var opacity = 1.0;
        final btnA = GlobalKey();
        final btnB = GlobalKey();

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Scaffold(
                  body: GlassBackdropGroup.hoisted(
                    backdrop: const ColoredBox(color: Color(0xFF1E88E5)),
                    overlay: Stack(
                      children: [
                        Positioned(
                          left: 24,
                          top: 40,
                          child: Opacity(
                            opacity: opacity,
                            child: GlassButton(
                              key: btnA,
                              icon: const Icon(CupertinoIcons.xmark),
                              onTap: () {},
                              width: 44,
                              height: 44,
                              useOwnLayer: true,
                              quality: GlassQuality.premium,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 100,
                          top: 40,
                          child: GlassButton(
                            key: btnB,
                            icon: const Icon(CupertinoIcons.ellipsis),
                            onTap: () {},
                            width: 44,
                            height: 44,
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final layerA = _findGlassLayer(tester, find.byKey(btnA))!;
        expect(layerA.debugPaintedInOpacityPass, isFalse);

        // Flip static Opacity 1.0 → 0.5: _updateAtComposite catches it,
        // neutralizes stale BackdropFilter on Frame 1, and switches cleanly.
        setHostState(() => opacity = 0.5);
        await tester.pumpAndSettle();
        expect(layerA.debugPaintedInOpacityPass, isTrue);
        expect(layerA.debugIsHoisted, isFalse);
        expect(layerA.debugSharesBackdrop, isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // Flip back 0.5 → 1.0: restores live BackdropFilterLayer cleanly.
        setHostState(() => opacity = 1.0);
        await tester.pumpAndSettle();
        expect(layerA.debugPaintedInOpacityPass, isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );

    testWidgets(
      'SliverOpacity(0.5) keeps premium glass aligned, and ref-counted '
      'opacity dummy texture disposes deterministically when consumers unmount',
      skip: skipImpeller,
      (tester) async {
        const dpr = 2.0;
        const bg = Color(0xFF1E88E5);
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(300 * dpr, 300 * dpr);
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );
        LiquidGlassRenderObject.resetOpacityDummyImageForTesting();
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, equals(0));
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isFalse);

        final boundaryKey = GlobalKey();
        final kSliverBtn = GlobalKey();
        final kSecondBtn = GlobalKey();
        var showFirst = true;
        var showSecond = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return RepaintBoundary(
                  key: boundaryKey,
                  child: ColoredBox(
                    color: bg,
                    child: CustomScrollView(
                      slivers: [
                        if (showFirst)
                          SliverPadding(
                            padding: const EdgeInsets.only(left: 120, top: 60),
                            sliver: SliverOpacity(
                              opacity: 0.5,
                              sliver: SliverToBoxAdapter(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: GlassButton(
                                    key: kSliverBtn,
                                    icon: const SizedBox.shrink(),
                                    onTap: () {},
                                    width: 44,
                                    height: 44,
                                    useOwnLayer: true,
                                    quality: GlassQuality.premium,
                                    settings: LiquidGlassSettings.ios27Light,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (showSecond)
                          SliverPadding(
                            padding: const EdgeInsets.only(left: 120, top: 40),
                            sliver: SliverFadeTransition(
                              opacity:
                                  const AlwaysStoppedAnimation<double>(0.5),
                              sliver: SliverToBoxAdapter(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: GlassButton(
                                    key: kSecondBtn,
                                    icon: const SizedBox.shrink(),
                                    onTap: () {},
                                    width: 44,
                                    height: 44,
                                    useOwnLayer: true,
                                    quality: GlassQuality.premium,
                                    settings: LiquidGlassSettings.ios27Light,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          _findGlassLayer(tester, find.byKey(kSliverBtn))
              ?.debugPaintedInOpacityPass,
          isTrue,
        );
        expect(
          _findGlassLayer(tester, find.byKey(kSecondBtn))
              ?.debugPaintedInOpacityPass,
          isTrue,
        );
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, equals(2));
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isTrue);

        // Verify SliverOpacity button renders centered with 0 shifted pixels.
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: dpr));
        final rgba = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        addTearDown(() => image?.dispose());

        const sliverRect = Rect.fromLTWH(120, 60, 44, 44);
        expect(
          _countNonBgPixels(
            image!,
            rgba!,
            dpr,
            Rect.fromLTWH(sliverRect.left - 24, sliverRect.top - 24, 14, 14),
            bg,
            threshold: 14,
          ),
          equals(0),
        );
        final centroid = _nonBgCentroidLogical(
          image,
          rgba,
          dpr,
          sliverRect.inflate(20),
          bg,
          threshold: 14,
        );
        expect(centroid, isNotNull);
        expect((centroid!.dx - sliverRect.center.dx).abs(), lessThan(1.5));
        expect((centroid.dy - sliverRect.center.dy).abs(), lessThan(1.5));

        // Unmount one consumer -> refCount drops to 1, shared image stays alive.
        setHostState(() => showFirst = false);
        await tester.pumpAndSettle();
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, equals(1));
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isTrue);

        // Unmount last consumer -> refCount drops to 0 and image is disposed.
        setHostState(() => showSecond = false);
        await tester.pumpAndSettle();
        expect(LiquidGlassRenderObject.debugOpacityDummyRefCount, equals(0));
        expect(LiquidGlassRenderObject.debugHasOpacityDummyImage, isFalse);
      },
    );

    testWidgets(
      'capture-mode LiquidGlassLayer under FadeTransition incurs zero '
      'spurious repaints on opacity boundary crossings',
      skip: skipImpeller,
      (tester) async {
        const dpr = 2.0;
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(200 * dpr, 200 * dpr);
        addTearDown(tester.view.reset);

        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 100, 100),
          Paint()..color = const Color(0xFF1E88E5),
        );
        final pic = recorder.endRecording();
        final capture = pic.toImageSync(100, 100);
        pic.dispose();
        addTearDown(capture.dispose);

        final opacityCtrl = AnimationController(
          vsync: tester,
          value: 1.0,
          duration: const Duration(milliseconds: 200),
        );
        addTearDown(opacityCtrl.dispose);

        final layerKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FadeTransition(
                opacity: opacityCtrl,
                child: LiquidGlassLayer(
                  key: layerKey,
                  captureImage: capture,
                  settings: LiquidGlassSettings.ios27Light,
                  child: GlassButton(
                    icon: const SizedBox.shrink(),
                    onTap: () {},
                    width: 44,
                    height: 44,
                    useOwnLayer: false,
                    quality: GlassQuality.premium,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final layerRo = _findGlassLayer(tester, find.byKey(layerKey))!;
        expect(layerRo.debugPaintedInOpacityPass, isFalse);

        var paints = 0;
        final origOnPaint = debugOnProfilePaint;
        debugOnProfilePaint = (RenderObject ro) {
          if (identical(ro, layerRo)) paints++;
        };
        addTearDown(() => debugOnProfilePaint = origOnPaint);

        opacityCtrl.value = 0.5;
        await tester.pump();
        opacityCtrl.value = 1.0;
        await tester.pump();
        expect(
          paints,
          equals(0),
          reason:
              'Capture-mode layers never enter paintLiquidGlassInOpacityPass '
              'and must not subscribe to ancestor FadeTransition boundaries.',
        );
        expect(layerRo.debugPaintedInOpacityPass, isFalse);
      },
    );
  });
}

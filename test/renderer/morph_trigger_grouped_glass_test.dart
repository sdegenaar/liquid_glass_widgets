// Regression tests for GlassMorphTrigger dematerializing AdaptiveGlass.grouped
// inside a shared AdaptiveLiquidGlassLayer.
//
// Because RenderLiquidGlassBlendGroup.paintShapeContents paints grouped
// shapes directly from the ancestor RenderLiquidGlassLayer (bypassing any
// intermediate Opacity(0)), GlassMorphTrigger must also propagate
// GlassMaterializeScope(glassProgress: 0.0) so grouped shapes drop
// RenderLiquidGlass.glassVisible to false while emptied instead of leaving a
// visible crystal ghost and child icon behind the morphing overlay.
//
// Run with Impeller enabled to execute the pixel assertions:
//   flutter test --enable-impeller test/renderer/morph_trigger_grouped_glass_test.dart

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';

int _maxRgbInRect(
  ui.Image image,
  ByteData rgba,
  double dpr,
  Rect logicalRect,
) {
  final data = rgba.buffer.asUint8List();
  final x0 = (logicalRect.left * dpr).round().clamp(0, image.width - 1);
  final y0 = (logicalRect.top * dpr).round().clamp(0, image.height - 1);
  final x1 = (logicalRect.right * dpr).round().clamp(0, image.width);
  final y1 = (logicalRect.bottom * dpr).round().clamp(0, image.height);
  var maxVal = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = (y * image.width + x) * 4;
      if (data[i] > maxVal) maxVal = data[i];
      if (data[i + 1] > maxVal) maxVal = data[i + 1];
      if (data[i + 2] > maxVal) maxVal = data[i + 2];
    }
  }
  return maxVal;
}

Future<({ui.Image image, ByteData rgba})> _captureBoundary(
  WidgetTester tester,
  GlobalKey boundaryKey, {
  double dpr = 2.0,
}) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image =
      (await tester.runAsync(() => boundary.toImage(pixelRatio: dpr)))!;
  final rgba = (await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  ))!;
  return (image: image, rgba: rgba);
}

RenderLiquidGlass _findRenderLiquidGlassUnder(
  WidgetTester tester,
  Key ancestorKey,
) {
  final finder = find.descendant(
    of: find.byKey(ancestorKey),
    matching: find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_RawLiquidGlass',
    ),
  );
  expect(finder, findsOneWidget);
  return tester.renderObject<RenderLiquidGlass>(finder);
}

void main() {
  final skipImpeller = !ui.ImageFilter.isShaderFilterSupported;

  group('GlassMorphTrigger grouped-glass dematerialization on Impeller', () {
    testWidgets(
      'empties AdaptiveGlass.grouped from its shared AdaptiveLiquidGlassLayer '
      'with zero leaked pixels while GlassModalSheet is open, keeps sibling '
      'shapes visible, and restores cleanly on dismiss',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        final boundaryKey = GlobalKey();
        const triggerKey = Key('grouped-sheet-trigger');
        const siblingKey = Key('grouped-sibling');
        const dpr = 2.0;

        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: GlassTheme(
              data: const GlassThemeData.ios27(brightness: Brightness.dark),
              child: CupertinoApp(
                theme: const CupertinoThemeData(brightness: Brightness.dark),
                home: CupertinoPageScaffold(
                  backgroundColor: const Color(0xFF000000),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Color(0xFF000000)),
                      AdaptiveLiquidGlassLayer(
                        quality: GlassQuality.premium,
                        blendAmount: 24.0,
                        settings: const LiquidGlassSettings(
                          blur: 8.0,
                          thickness: 24.0,
                          glassColor: Color(0x33FFFFFF),
                        ),
                        child: Stack(
                          children: [
                            // Trigger pill at top-left — well above the
                            // bottom-docked modal sheet so its rect stays
                            // completely uncovered while the sheet is open.
                            Positioned(
                              left: 24,
                              top: 48,
                              width: 140,
                              height: 56,
                              child: GlassMorphTrigger(
                                builder: (context, anchor) => GestureDetector(
                                  key: triggerKey,
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => GlassModalSheet.show<void>(
                                    context: context,
                                    morphFrom: anchor,
                                    barrierColor: const Color(0x00000000),
                                    detents: const {GlassSheetDetent.fitted},
                                    builder: (_) => const SizedBox(
                                      height: 200,
                                      child: Center(child: Text('Sheet body')),
                                    ),
                                  ),
                                  child: AdaptiveGlass.grouped(
                                    shape: const LiquidRoundedRectangle(
                                      borderRadius: 28,
                                    ),
                                    quality: GlassQuality.premium,
                                    child: const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: ColoredBox(
                                          color: Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // Independent sibling orb at top-right.
                            Positioned(
                              key: siblingKey,
                              right: 24,
                              top: 48,
                              width: 56,
                              height: 56,
                              child: AdaptiveGlass.grouped(
                                shape: const LiquidOval(),
                                quality: GlassQuality.premium,
                                child: const Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: ColoredBox(
                                      color: Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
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

        final triggerRender = _findRenderLiquidGlassUnder(tester, triggerKey);
        final siblingRender = _findRenderLiquidGlassUnder(tester, siblingKey);
        final triggerRect = tester.getRect(find.byKey(triggerKey));
        final siblingRect = tester.getRect(find.byKey(siblingKey));

        // 1. At rest: both grouped shapes are visible and painted.
        expect(triggerRender.glassVisible, isTrue);
        expect(siblingRender.glassVisible, isTrue);

        final restCapture = await _captureBoundary(
          tester,
          boundaryKey,
          dpr: dpr,
        );
        expect(
          _maxRgbInRect(restCapture.image, restCapture.rgba, dpr, triggerRect),
          greaterThan(200),
          reason: 'Trigger grouped glass + child should be visible at rest.',
        );
        expect(
          _maxRgbInRect(restCapture.image, restCapture.rgba, dpr, siblingRect),
          greaterThan(200),
          reason: 'Sibling grouped glass + child should be visible at rest.',
        );
        restCapture.image.dispose();

        // 2. Tap trigger to open the bottom modal sheet, leaving top-left bare.
        await tester.tap(find.byKey(triggerKey));
        await tester.pumpAndSettle();

        expect(
          triggerRender.glassVisible,
          isFalse,
          reason: 'Emptied GlassMorphTrigger must set glassVisible = false '
              'so RenderLiquidGlassBlendGroup omits its shape and child.',
        );
        expect(
          siblingRender.glassVisible,
          isTrue,
          reason: 'Sibling grouped shapes in the same layer must stay visible.',
        );

        final openCapture = await _captureBoundary(
          tester,
          boundaryKey,
          dpr: dpr,
        );
        expect(
          _maxRgbInRect(openCapture.image, openCapture.rgba, dpr, triggerRect),
          equals(0),
          reason: 'No ghost glass shell or child pixels may remain in the '
              'trigger rect while the morphed overlay is presented.',
        );
        expect(
          _maxRgbInRect(openCapture.image, openCapture.rgba, dpr, siblingRect),
          greaterThan(200),
          reason: 'Sibling grouped shape must remain painted while trigger is '
              'emptied.',
        );
        openCapture.image.dispose();

        // 3. Dismiss by tapping the upper barrier and verify clean restore.
        await tester.tapAt(const Offset(200, 200));
        await tester.pumpAndSettle();

        expect(triggerRender.glassVisible, isTrue);
        expect(siblingRender.glassVisible, isTrue);

        final restoredCapture = await _captureBoundary(
          tester,
          boundaryKey,
          dpr: dpr,
        );
        expect(
          _maxRgbInRect(
            restoredCapture.image,
            restoredCapture.rgba,
            dpr,
            triggerRect,
          ),
          greaterThan(200),
          reason: 'Trigger grouped glass + child must restore after dismiss.',
        );
        restoredCapture.image.dispose();
      },
    );

    testWidgets(
      'dematerializes grouped trigger during showGlassConfirmationDialog '
      'morph and restores it cleanly on dismiss',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        const triggerKey = Key('grouped-dialog-trigger');
        const siblingKey = Key('grouped-dialog-sibling');

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(brightness: Brightness.dark),
            child: CupertinoApp(
              theme: const CupertinoThemeData(brightness: Brightness.dark),
              home: CupertinoPageScaffold(
                backgroundColor: const Color(0xFF000000),
                child: AdaptiveLiquidGlassLayer(
                  quality: GlassQuality.premium,
                  blendAmount: 24.0,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 24,
                        bottom: 36,
                        width: 180,
                        height: 55,
                        child: GlassMorphTrigger(
                          builder: (context, anchor) => GestureDetector(
                            key: triggerKey,
                            behavior: HitTestBehavior.opaque,
                            onTap: () => showGlassConfirmationDialog<void>(
                              context: context,
                              morphFrom: anchor,
                              title: 'Move to Trash?',
                              actions: [
                                GlassConfirmationDialogAction(
                                  label: 'Move to Trash',
                                  isDestructive: true,
                                  onPressed: () {},
                                ),
                              ],
                            ),
                            child: AdaptiveGlass.grouped(
                              shape: const LiquidRoundedRectangle(
                                borderRadius: 27.5,
                              ),
                              quality: GlassQuality.premium,
                              child: const Center(child: Text('Trash')),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        key: siblingKey,
                        right: 24,
                        bottom: 36,
                        width: 55,
                        height: 55,
                        child: AdaptiveGlass.grouped(
                          shape: const LiquidOval(),
                          quality: GlassQuality.premium,
                          child: const Center(child: Text('Compose')),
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

        final triggerRender = _findRenderLiquidGlassUnder(tester, triggerKey);
        final siblingRender = _findRenderLiquidGlassUnder(tester, siblingKey);
        expect(triggerRender.glassVisible, isTrue);
        expect(siblingRender.glassVisible, isTrue);

        await tester.tap(find.byKey(triggerKey));
        await tester.pumpAndSettle();

        expect(triggerRender.glassVisible, isFalse);
        expect(siblingRender.glassVisible, isTrue);

        await tester.tapAt(const Offset(200, 60));
        await tester.pumpAndSettle();

        expect(triggerRender.glassVisible, isTrue);
        expect(siblingRender.glassVisible, isTrue);
      },
    );
  });
}

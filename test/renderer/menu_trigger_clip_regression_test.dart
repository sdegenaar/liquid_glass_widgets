// Regression tests for Issue #676 (Comment #1):
// Long-pressing GlassTabBarTrailingButton.menu after opening and closing its
// menu once painted PressAmbientLift's ColoredBox as an unclipped square
// outside the circular clip on Impeller, because LiquidGlass._buildContent
// nested stock Opacity(settings.visibility) inside GlassMaterializeScope's
// GlassControlledOpacity.
//
// Run with Impeller enabled to execute the pixel assertions:
//   flutter test --enable-impeller test/renderer/menu_trigger_clip_regression_test.dart

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/stretch.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_materialize_scope.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/tab_bar_searchable_internal.dart';

/// Returns the maximum RGB channel value found across all pixels inside
/// [logicalRect].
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

/// Captures [boundaryKey] at [dpr] and returns the decoded RGBA byte buffer.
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

void main() {
  final skipImpeller = !ui.ImageFilter.isShaderFilterSupported;

  group('Issue #676 — LiquidGlass single-opacity clip hygiene on Impeller', () {
    testWidgets(
      'GlassTabBarTrailingButton.menu keeps PressAmbientLift clipped to the '
      'circle before first open, after open → close, and after mid-fade '
      'interruption',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(804, 1748);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        final boundaryKey = GlobalKey();
        const dpr = 2.0;

        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: GlassTheme(
              data: const GlassThemeData.ios27(brightness: Brightness.dark),
              child: CupertinoApp(
                theme: const CupertinoThemeData(brightness: Brightness.dark),
                home: GlassScaffold(
                  backgroundColor: const Color(0xFF000000),
                  enableBackgroundSampling: false,
                  body: const ColoredBox(color: Color(0xFF000000)),
                  bottomBar: GlassTabBar.minimizable(
                    barHeight: 62,
                    verticalPadding: 20,
                    backgroundQuality: GlassQuality.premium,
                    selectedIndex: 0,
                    onTabSelected: (_) {},
                    tabs: const [
                      GlassTab(
                        label: 'Home',
                        icon: Icon(CupertinoIcons.house),
                      ),
                      GlassTab(
                        label: 'Search',
                        icon: Icon(CupertinoIcons.search),
                      ),
                    ],
                    trailingButton: GlassTabBarTrailingButton.menu(
                      icon: const Icon(CupertinoIcons.add),
                      label: 'Add',
                      menuItems: [
                        GlassMenuItem(title: 'First', onTap: () {}),
                        GlassMenuItem(title: 'Second', onTap: () {}),
                        GlassMenuItem(title: 'Third', onTap: () {}),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pillFinder = find.byType(MinimizableTrailingPill);
        expect(pillFinder, findsOneWidget);

        // Verify LiquidGlass uses a single GlassControlledOpacity and zero stock Opacity.
        final liquidGlassFinder = find.descendant(
          of: pillFinder,
          matching: find.byType(LiquidGlass),
        );
        expect(liquidGlassFinder, findsOneWidget);
        expect(
          find.descendant(
            of: liquidGlassFinder,
            matching: find.byType(Opacity),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: liquidGlassFinder,
            matching: find.byType(GlassControlledOpacity),
          ),
          findsOneWidget,
        );

        Future<void> assertLongPressClipped(String phase) async {
          final restRect = tester.getRect(pillFinder);
          final center = restRect.center;

          // Hold pointer down long enough for PressAmbientLift (ambientLiftDuration)
          // and LiquidStretch press growth (~17 pt -> ~79x79 pt) to peak.
          final gesture = await tester.startGesture(center);
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }

          // Compute the expanded bounding box (~79x79 pt around button center).
          // The 4 corner squares lie strictly inside the unclipped 79x79 square
          // (distance from center > radius 39.5 pt) where the bug painted
          // RGB(36, 36, 36) from PressAmbientLift's ColoredBox.
          final expandedHalf =
              (restRect.width + LiquidStretch.nativePressGrowth) * 0.5;
          final expandedRect = Rect.fromCenter(
            center: center,
            width: expandedHalf * 2.0,
            height: expandedHalf * 2.0,
          );
          final corners = <String, Rect>{
            'topLeft': Rect.fromLTWH(
              expandedRect.left + 2,
              expandedRect.top + 2,
              5,
              5,
            ),
            'topRight': Rect.fromLTWH(
              expandedRect.right - 7,
              expandedRect.top + 2,
              5,
              5,
            ),
            'bottomLeft': Rect.fromLTWH(
              expandedRect.left + 2,
              expandedRect.bottom - 7,
              5,
              5,
            ),
            'bottomRight': Rect.fromLTWH(
              expandedRect.right - 7,
              expandedRect.bottom - 7,
              5,
              5,
            ),
          };

          final cap = await _captureBoundary(tester, boundaryKey, dpr: dpr);
          try {
            // Non-vacuous check: center of pressed button has visible pixels.
            final centerMax = _maxRgbInRect(
              cap.image,
              cap.rgba,
              dpr,
              Rect.fromCenter(center: center, width: 20, height: 20),
            );
            expect(
              centerMax,
              greaterThan(30),
              reason: '$phase: pressed button must be visibly rendered',
            );

            // Exterior corners of the 79x79 expanded square must remain black
            // (no unclipped RGB(36,36,36) PressAmbientLift square leak!).
            for (final entry in corners.entries) {
              final cornerMax = _maxRgbInRect(
                cap.image,
                cap.rgba,
                dpr,
                entry.value,
              );
              expect(
                cornerMax,
                lessThanOrEqualTo(6),
                reason: '$phase (${entry.key}): unclipped square backdrop '
                    'leaked outside circular ClipPath (maxRGB=$cornerMax)',
              );
            }
          } finally {
            cap.image.dispose();
          }

          await gesture.cancel();
          await tester.pumpAndSettle();
        }

        // Phase 1: baseline before first menu open.
        await assertLongPressClipped('before first open');

        // Phase 2: open menu → settle → close menu → settle → long-press.
        await tester.tap(find.byIcon(CupertinoIcons.add));
        await tester.pumpAndSettle();
        expect(find.text('First'), findsOneWidget);

        await tester.tap(find.text('First'));
        await tester.pumpAndSettle();
        expect(find.text('First'), findsNothing);

        final clipRo = tester.renderObject<RenderClipPath>(
          find.descendant(
            of: liquidGlassFinder,
            matching: find.byType(ClipPath),
          ),
        );
        expect(clipRo.needsCompositing, isFalse);

        await assertLongPressClipped('after open → close');

        // Phase 3: mid-open interrupt → close → mid-close interrupt → reopen → close → long-press.
        await tester.tap(find.byIcon(CupertinoIcons.add));
        await tester.pump(const Duration(milliseconds: 140));
        // Dismiss mid-open via barrier (active once morph progress > 0.3).
        await tester.tapAt(const Offset(40, 100));
        await tester.pump(const Duration(milliseconds: 80));
        // Reopen mid-close by tapping the trigger region.
        await tester.tap(pillFinder, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 140));
        // Dismiss cleanly and settle.
        await tester.tapAt(const Offset(40, 100));
        await tester.pumpAndSettle();
        expect(find.text('First'), findsNothing);

        await assertLongPressClipped('after mid-fade interruption');
      },
    );

    testWidgets(
      'LiquidGlass clips child ColoredBox at both fractional (0.5) and full '
      '(1.0) opacity after hiding under an outer Opacity(0.0)',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(400, 400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        final boundaryKey = GlobalKey();
        final glassKey = GlobalKey();
        var outerOpacity = 1.0;
        var glassProgress = 1.0;
        var contentOpacity = 0.5;
        late StateSetter update;

        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return Center(
                      child: Opacity(
                        opacity: outerOpacity,
                        child: GlassMaterializeScope(
                          glassProgress: glassProgress,
                          contentOpacity: contentOpacity,
                          contentSigma: 0.0,
                          child: SizedBox.square(
                            dimension: 100,
                            child: LiquidGlass.withOwnLayer(
                              key: glassKey,
                              shape: const LiquidOval(),
                              settings: const LiquidGlassSettings(
                                blur: 0,
                                thickness: 0,
                                lightIntensity: 0,
                                ambientStrength: 0,
                                glassColor: Color(0x00000000),
                              ),
                              child: const ColoredBox(
                                color: Color(0xFFFF0000),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final glassRect = tester.getRect(find.byKey(glassKey));
        final corner = Rect.fromLTWH(
          glassRect.left + 2,
          glassRect.top + 2,
          6,
          6,
        );

        Future<void> verifyClipped(String label,
            {required bool expectComposited}) async {
          final clipRo = tester.renderObject<RenderClipPath>(
            find.descendant(
              of: find.byKey(glassKey),
              matching: find.byType(ClipPath),
            ),
          );
          expect(
            clipRo.needsCompositing,
            expectComposited,
            reason: '$label: unexpected RenderClipPath.needsCompositing',
          );

          final cap = await _captureBoundary(tester, boundaryKey, dpr: 2.0);
          try {
            final centerMax = _maxRgbInRect(
              cap.image,
              cap.rgba,
              2.0,
              Rect.fromCenter(center: glassRect.center, width: 20, height: 20),
            );
            expect(centerMax, greaterThan(80),
                reason: '$label: center must be red');

            final cornerMax = _maxRgbInRect(cap.image, cap.rgba, 2.0, corner);
            expect(
              cornerMax,
              lessThanOrEqualTo(4),
              reason:
                  '$label: red leaked outside circular clip (maxRGB=$cornerMax)',
            );
          } finally {
            cap.image.dispose();
          }
        }

        // 1. Initial fractional opacity (0.5): clipped via ClipPathLayer.
        await verifyClipped('initial 0.5', expectComposited: true);

        // 2. Drop both outer Opacity and inner materialize scope to 0.0.
        update(() {
          outerOpacity = 0.0;
          glassProgress = 0.0;
          contentOpacity = 0.0;
        });
        await tester.pump();

        // 3. Resume mid-fade at 0.5 — must still clip strictly inside circle.
        update(() {
          outerOpacity = 1.0;
          glassProgress = 1.0;
          contentOpacity = 0.5;
        });
        await tester.pump();
        await verifyClipped('resumed mid-fade 0.5', expectComposited: true);

        // 4. Settle at 1.0 — zero OpacityLayer, still clipped strictly inside circle.
        update(() {
          contentOpacity = 1.0;
        });
        await tester.pump();
        await verifyClipped('settled 1.0', expectComposited: false);
      },
    );
  });
}

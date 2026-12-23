// Unit, GPU-parity, microbenchmark, and Metal Impeller pixel regression tests
// for smooth-subtraction (`AdaptiveGlass.cutout` with `blend > 0`) Pass 1a/1b
// clip paths (`CutoutSdfContourBuilder`).
//
// Run unit + benchmark checks (Skia):
//   flutter test test/renderer/cutout_sdf_contour_test.dart
//
// Run full Metal Impeller pixel + GPU-parity checks:
//   flutter test --enable-impeller test/renderer/cutout_sdf_contour_test.dart

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/internal/cutout_sdf_contour.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_blend_group.dart';
import 'package:liquid_glass_widgets/src/engine/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_widgets/src/engine/shaders.dart';

/// Builds a lightweight [ShapeGeometry] backed by a detached
/// [RenderLiquidGlass] for pure CPU geometry tests.
ShapeGeometry _shapeGeo({
  required LiquidShape shape,
  required Rect bounds,
  bool isCutout = false,
}) {
  final ro = RenderLiquidGlass(
    shape: shape,
    glassContainsChild: false,
    isCutout: isCutout,
    blendGroupLink: GlassGroupLink(),
  );
  addTearDown(ro.dispose);
  return ShapeGeometry(
    renderObject: ro,
    shape: shape,
    glassContainsChild: false,
    isCutout: isCutout,
    shapeBounds: bounds,
  );
}

/// Returns the Timetable showcase's exact resting geometry (390×940 pt sheet
/// carved by two overlapping horizontal capsules with `blend = 44 pt`).
List<ShapeGeometry> _timetableRestingShapes({
  double w = 390.0,
  double h = 860.0,
  double yTop = 160.0,
  double gapH = 144.0,
  double? xTip,
}) {
  final halfGap = gapH * 0.5;
  final yMid = yTop + halfGap;
  final tip = xTip ?? (w * 0.5 + 88.0);
  const offscreenAnchor = -160.0;
  final cutoutWidth = math.max(2.0, tip - offscreenAnchor);
  final capR = math.min(halfGap, cutoutWidth * 0.5);

  return <ShapeGeometry>[
    _shapeGeo(
      shape: const LiquidRoundedRectangle(borderRadius: 0),
      bounds: Rect.fromLTRB(0, -40, w, h + 40),
    ),
    _shapeGeo(
      shape: LiquidRoundedRectangle(borderRadius: capR),
      bounds: Rect.fromLTWH(
        offscreenAnchor,
        yMid - halfGap,
        cutoutWidth,
        gapH,
      ),
      isCutout: true,
    ),
    _shapeGeo(
      shape: LiquidRoundedRectangle(borderRadius: capR),
      bounds: Rect.fromLTWH(
        w - tip,
        yMid - halfGap,
        cutoutWidth,
        gapH,
      ),
      isCutout: true,
    ),
  ];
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

/// Returns the maximum per-channel RGB difference from [expected] across all
/// pixels inside [logicalRect].
int _maxRgbDiffFrom(
  ui.Image image,
  ByteData rgba,
  double dpr,
  Rect logicalRect,
  Color expected,
) {
  final data = rgba.buffer.asUint8List();
  final er = (expected.r * 255.0).round();
  final eg = (expected.g * 255.0).round();
  final eb = (expected.b * 255.0).round();
  final x0 = (logicalRect.left * dpr).round().clamp(0, image.width - 1);
  final y0 = (logicalRect.top * dpr).round().clamp(0, image.height - 1);
  final x1 = (logicalRect.right * dpr).round().clamp(0, image.width);
  final y1 = (logicalRect.bottom * dpr).round().clamp(0, image.height);
  var maxDiff = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = (y * image.width + x) * 4;
      final dr = (data[i] - er).abs();
      final dg = (data[i + 1] - eg).abs();
      final db = (data[i + 2] - eb).abs();
      if (dr > maxDiff) maxDiff = dr;
      if (dg > maxDiff) maxDiff = dg;
      if (db > maxDiff) maxDiff = db;
    }
  }
  return maxDiff;
}

/// Returns mean RGB at a single logical coordinate.
List<int> _rgbAt(
  ui.Image image,
  ByteData rgba,
  double dpr,
  Offset logicalPos,
) {
  final data = rgba.buffer.asUint8List();
  final x = (logicalPos.dx * dpr).round().clamp(0, image.width - 1);
  final y = (logicalPos.dy * dpr).round().clamp(0, image.height - 1);
  final i = (y * image.width + x) * 4;
  return <int>[data[i], data[i + 1], data[i + 2]];
}

void main() {
  final skipImpeller = !ui.ImageFilter.isShaderFilterSupported;

  group('CutoutSdfContourBuilder — CPU geometry & invariant checks', () {
    test(
      'timetable resting layout excludes all 4 corner spandrels and covers full interior frost',
      () {
        final builder = CutoutSdfContourBuilder();
        const w = 390.0;
        const yTop = 160.0;
        const gapH = 144.0;
        const yBot = yTop + gapH;
        const blend = 44.0;
        final shapes = _timetableRestingShapes(w: w, yTop: yTop, gapH: gapH);

        final path = builder.buildPath(
          shapes,
          blend: blend,
          devicePixelRatio: 3.0,
        );

        // 1. All 4 corner spandrels (inside hard rect difference, outside
        //    smoothSubtraction's 44 pt quadratic Bézier fillet) MUST be excluded.
        final spandrelPoints = <Offset>[
          const Offset(2.0, yTop - 3.0),
          const Offset(8.0, yTop - 6.0),
          const Offset(w - 2.0, yTop - 3.0),
          const Offset(w - 8.0, yTop - 6.0),
          const Offset(2.0, yBot + 3.0),
          const Offset(8.0, yBot + 6.0),
          const Offset(w - 2.0, yBot + 3.0),
          const Offset(w - 8.0, yBot + 6.0),
        ];
        for (final pt in spandrelPoints) {
          expect(
            builder.evalSceneSdf(pt.dx, pt.dy),
            greaterThan(0.0),
            reason: 'Expected $pt to be outside smoothSubtraction SDF',
          );
          expect(
            path.contains(pt),
            isFalse,
            reason: 'Spandrel point $pt leaked into Pass 1b clip path',
          );
        }

        // 2. Dense sweep across the entire cutout band:
        //    - NO exterior point (sd > 0.05) may lie inside `path` (0 leak).
        //    - EVERY interior point past Pass 2's 1.33 pt inward frost cloud
        //      fetch (sd <= -1.0) MUST lie inside `path` (full frost rim).
        var exteriorLeaks = 0;
        var interiorMisses = 0;
        for (var y = yTop - 60.0; y <= yBot + 60.0; y += 2.0) {
          for (var x = 0.5; x < w; x += 2.0) {
            final sd = builder.evalSceneSdf(x, y);
            final inside = path.contains(Offset(x, y));
            if (sd > 0.05 && inside) exteriorLeaks++;
            if (sd <= -1.0 && !inside) interiorMisses++;
          }
        }
        expect(exteriorLeaks, equals(0));
        expect(interiorMisses, equals(0));

        // 3. RDP simplification + cutout-band decomposition keeps contour
        //    subpaths compact (outside slabs + active band subpaths).
        final metrics = path.computeMetrics().toList();
        expect(metrics.length, inInclusiveRange(2, 4));
      },
    );

    test(
      'mid-scroll snapping bridge handles smoothUnion cutout waist and post-snap bridge saddle',
      () {
        final builder = CutoutSdfContourBuilder();
        const w = 390.0;
        const yTop = 160.0;
        const gapH = 100.0;
        const yMid = yTop + gapH * 0.5;
        const blend = 44.0;

        // Pre-snap: tips slightly separated (xTip = w/2 - 4), so hard cutPath
        // leaves an 8 pt vertical bridge at x=w/2, while GPU smoothUnion(cut1,
        // cut2, 44) still bridges the cutouts together (sd > 0 at center!).
        final preSnapShapes = _timetableRestingShapes(
          w: w,
          yTop: yTop,
          gapH: gapH,
          xTip: w * 0.5 - 4.0,
        );
        final preSnapPath = builder.buildPath(
          preSnapShapes,
          blend: blend,
          devicePixelRatio: 3.0,
        );
        expect(builder.evalSceneSdf(w * 0.5, yMid), greaterThan(0.0));
        expect(
          preSnapPath.contains(const Offset(w * 0.5, yMid)),
          isFalse,
          reason: 'Pre-snap smoothUnion cutout waist must stay unclipped',
        );

        // Post-snap: tips retracted to xTip = w/2 - 55, so the central liquid
        // bridge is solid glass while twin dimples remain on left/right edges.
        final postSnapShapes = _timetableRestingShapes(
          w: w,
          yTop: yTop,
          gapH: gapH,
          xTip: w * 0.5 - 55.0,
        );
        final postSnapPath = builder.buildPath(
          postSnapShapes,
          blend: blend,
          devicePixelRatio: 3.0,
        );
        expect(builder.evalSceneSdf(w * 0.5, yMid), lessThan(-10.0));
        expect(
          postSnapPath.contains(const Offset(w * 0.5, yMid)),
          isTrue,
          reason: 'Post-snap central glass bridge must be included in clip',
        );
        expect(
          postSnapPath.contains(const Offset(40.0, yMid)),
          isFalse,
          reason: 'Left retracting dimple void must stay excluded',
        );
        expect(
          postSnapPath.contains(const Offset(w - 40.0, yMid)),
          isFalse,
          reason: 'Right retracting dimple void must stay excluded',
        );
        // Compact contour (1 connected band loop + 2 untouched outer slabs).
        expect(postSnapPath.computeMetrics().length, inInclusiveRange(1, 3));
      },
    );

    test(
      'interior oval hole punched inside squircle produces non-zero wound donut',
      () {
        final builder = CutoutSdfContourBuilder();
        final shapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidRoundedSuperellipse(borderRadius: 28),
            bounds: const Rect.fromLTWH(0, 0, 220, 180),
          ),
          _shapeGeo(
            shape: const LiquidOval(),
            bounds: const Rect.fromLTWH(75, 55, 70, 70),
            isCutout: true,
          ),
        ];

        final path = builder.buildPath(
          shapes,
          blend: 18.0,
          devicePixelRatio: 2.0,
        );

        // Center of oval hole must be excluded; surrounding squircle included.
        expect(path.contains(const Offset(110, 90)), isFalse);
        expect(path.contains(const Offset(35, 90)), isTrue);
        expect(path.contains(const Offset(185, 90)), isTrue);
        expect(path.contains(const Offset(110, 25)), isTrue);
        expect(path.contains(const Offset(110, 155)), isTrue);

        // Outer boundary + inner hole (plus optional band-decomposition split).
        expect(path.computeMetrics().length, inInclusiveRange(2, 4));

        // Zero exterior leak across the whole rect AND full interior coverage
        // across the overlap collar between outsideBandPath and bandPath.
        for (var y = 0.0; y <= 180.0; y += 2.0) {
          for (var x = 0.0; x <= 220.0; x += 2.0) {
            final sd = builder.evalSceneSdf(x, y);
            if (sd > 0.05) {
              expect(path.contains(Offset(x, y)), isFalse);
            } else if (sd <= -1.0) {
              expect(
                path.contains(Offset(x, y)),
                isTrue,
                reason: 'Interior point ($x, $y) missed (sd=$sd)',
              );
            }
          }
        }
      },
    );

    test(
      'handles asymmetric radii, popover arrow, complete erasure, and huge container safely',
      () {
        final builder = CutoutSdfContourBuilder();

        // 1. Asymmetric vertical superellipse + notch cutout.
        final asymShapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidVerticalRoundedSuperellipse(
              topRadius: 36,
              bottomRadius: 12,
            ),
            bounds: const Rect.fromLTWH(0, 0, 240, 160),
          ),
          _shapeGeo(
            shape: const LiquidVerticalRoundedRectangle(
              topRadius: 8,
              bottomRadius: 20,
            ),
            bounds: const Rect.fromLTWH(90, -10, 60, 44),
            isCutout: true,
          ),
        ];
        final asymPath = builder.buildPath(
          asymShapes,
          blend: 16.0,
          devicePixelRatio: 3.0,
        );
        expect(asymPath.contains(const Offset(120, 12)), isFalse);
        expect(asymPath.contains(const Offset(120, 110)), isTrue);

        // 2. Popover arrow positive + circular side notch cutout.
        final arrowShapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidArrowedRoundedSuperellipse(
              borderRadius: 24,
              arrowHeight: 16,
              arrowCenter: 110,
              arrowDirection: AxisDirection.up,
            ),
            bounds: const Rect.fromLTWH(0, 0, 220, 140),
          ),
          _shapeGeo(
            shape: const LiquidOval(),
            bounds: const Rect.fromLTWH(-18, 62, 40, 40),
            isCutout: true,
          ),
        ];
        final arrowPath = builder.buildPath(
          arrowShapes,
          blend: 14.0,
          devicePixelRatio: 2.0,
        );
        expect(arrowPath.contains(const Offset(110, 10)), isTrue);
        expect(arrowPath.contains(const Offset(4, 82)), isFalse);
        expect(arrowPath.contains(const Offset(110, 82)), isTrue);

        // 3. Complete erasure -> empty path.
        final erasedShapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidRoundedRectangle(borderRadius: 12),
            bounds: const Rect.fromLTWH(20, 20, 60, 60),
          ),
          _shapeGeo(
            shape: const LiquidRoundedRectangle(borderRadius: 0),
            bounds: const Rect.fromLTWH(0, 0, 100, 100),
            isCutout: true,
          ),
        ];
        final erasedPath = builder.buildPath(
          erasedShapes,
          blend: 20.0,
          devicePixelRatio: 2.0,
        );
        expect(erasedPath.getBounds().isEmpty, isTrue);

        // 4. Huge 400×6000 container with interior oval hole stays fast,
        //    punches a true hole, and keeps solid glass above & below.
        final hugeShapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidRoundedRectangle(borderRadius: 0),
            bounds: const Rect.fromLTWH(0, 0, 400, 6000),
          ),
          _shapeGeo(
            shape: const LiquidOval(),
            bounds: const Rect.fromLTWH(160, 2930, 80, 80),
            isCutout: true,
          ),
        ];
        final sw = Stopwatch()..start();
        final hugePath = builder.buildPath(
          hugeShapes,
          blend: 32.0,
          devicePixelRatio: 3.0,
        );
        sw.stop();
        expect(hugePath.contains(const Offset(200, 2970)), isFalse);
        expect(hugePath.contains(const Offset(200, 2860)), isTrue);
        expect(hugePath.contains(const Offset(200, 3080)), isTrue);
        expect(hugePath.contains(const Offset(200, 1000)), isTrue);
        expect(hugePath.contains(const Offset(200, 5000)), isTrue);
        expect(sw.elapsedMilliseconds, lessThan(25));

        // 5. Oval cutout whose exact center (120, 120) lands directly on a
        //    4 pt grid vertex must not produce a center singularity island.
        final centerGridShapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidRoundedRectangle(borderRadius: 0),
            bounds: const Rect.fromLTWH(0, 0, 240, 240),
          ),
          _shapeGeo(
            shape: const LiquidOval(),
            bounds: const Rect.fromLTWH(80, 80, 80, 80),
            isCutout: true,
          ),
        ];
        final centerGridPath = builder.buildPath(
          centerGridShapes,
          blend: 40.0, // h = (40 * 0.12).clamp(2, 4) = 4.0 -> hits (120, 120)
          devicePixelRatio: 2.0,
        );
        expect(builder.evalSceneSdf(120, 120), greaterThan(20.0));
        expect(centerGridPath.contains(const Offset(120, 120)), isFalse);
      },
    );

    test(
      'microbenchmark: sparse 2-level contour stays well within 120 Hz budget',
      () {
        final builder = CutoutSdfContourBuilder();
        final shapes = _timetableRestingShapes();

        // Warm up JIT.
        for (var i = 0; i < 20; i++) {
          builder.buildPath(shapes, blend: 44.0, devicePixelRatio: 3.0);
        }

        const iters = 100;
        final swContour = Stopwatch()..start();
        for (var i = 0; i < iters; i++) {
          builder.buildPath(shapes, blend: 44.0, devicePixelRatio: 3.0);
        }
        swContour.stop();

        final contourUs = swContour.elapsedMicroseconds / iters;
        // Generous upper bound for unoptimized debug JIT in CI (~500 µs local;
        // release AOT on device is ~60-90 µs, < 1% of an 8.33 ms 120 Hz frame).
        expect(contourUs, lessThan(4000));
      },
    );
  });

  group('Impeller pixel regression — zero Pass 1a/1b cutout spandrel leak', () {
    /// Builds a minimal Timetable-equivalent cutout glass scene over a solid
    /// high-visibility backdrop so any Pass 1a/1b darkening or blur leak outside
    /// the smooth-subtracted curve shows up immediately in raw RGBA reads.
    Widget buildCutoutScene({
      required GlobalKey boundaryKey,
      required LiquidGlassSettings settings,
      required Color backdropColor,
      double blend = 44.0,
      double w = 360.0,
      double h = 420.0,
      double yTop = 120.0,
      double gapH = 140.0,
      double? xTip,
    }) {
      final halfGap = gapH * 0.5;
      final yMid = yTop + halfGap;
      final tip = xTip ?? (w * 0.5 + 80.0);
      const offscreenAnchor = -160.0;
      final cutoutWidth = math.max(2.0, tip - offscreenAnchor);
      final capR = math.min(halfGap, cutoutWidth * 0.5);

      return Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: boundaryKey,
          child: SizedBox(
            width: w,
            height: h,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: backdropColor),
                  AdaptiveLiquidGlassLayer(
                    quality: GlassQuality.premium,
                    blendAmount: blend,
                    settings: settings,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: -40,
                          bottom: -40,
                          child: AdaptiveGlass.grouped(
                            shape: const LiquidRoundedRectangle(
                              borderRadius: 0,
                            ),
                            quality: GlassQuality.premium,
                            child: const SizedBox.expand(),
                          ),
                        ),
                        Positioned(
                          left: offscreenAnchor,
                          top: yMid - halfGap,
                          width: cutoutWidth,
                          height: gapH,
                          child: AdaptiveGlass.cutout(
                            shape: LiquidRoundedRectangle(borderRadius: capR),
                          ),
                        ),
                        Positioned(
                          left: w - tip,
                          top: yMid - halfGap,
                          width: cutoutWidth,
                          height: gapH,
                          child: AdaptiveGlass.cutout(
                            shape: LiquidRoundedRectangle(borderRadius: capR),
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
      );
    }

    testWidgets(
      'ios27Light (sizeAdaptive: false) has 0/255 spandrel darkening in all 4 corner fillets',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(720, 840);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        const backdrop = Color(0xFFB8C8F4);
        final boundaryKey = GlobalKey();
        const w = 360.0;
        const yTop = 120.0;
        const gapH = 140.0;
        const yBot = yTop + gapH;

        await tester.pumpWidget(
          buildCutoutScene(
            boundaryKey: boundaryKey,
            backdropColor: backdrop,
            settings: LiquidGlassSettings.ios27Light.copyWith(
              thickness: 32.0,
              refractiveIndex: 1.26,
              chromaticAberration: 0.18,
              shadow: const <BoxShadow>[],
              shadowElevation: 0,
              sizeAdaptive: false,
            ),
            w: w,
            yTop: yTop,
            gapH: gapH,
          ),
        );
        await tester.pumpAndSettle();

        final cap = await _captureBoundary(tester, boundaryKey, dpr: 2.0);
        addTearDown(cap.image.dispose);

        // Before the fix, `_weightLayerHandle` (frostWeight: 2.0) darkened all
        // 4 spandrel triangles by ~35/255 right up to y=yTop and y=yBot.
        // With the smooth-subtracted clip path, every exposed spandrel pixel
        // must match the raw backdrop bit-identically (<= 1/255 tolerance).
        final spandrelProbes = <String, Rect>{
          'top-left spandrel': const Rect.fromLTWH(2, yTop - 9, 8, 7),
          'top-right spandrel': const Rect.fromLTWH(w - 10, yTop - 9, 8, 7),
          'bottom-left spandrel': const Rect.fromLTWH(2, yBot + 2, 8, 7),
          'bottom-right spandrel': const Rect.fromLTWH(w - 10, yBot + 2, 8, 7),
        };
        for (final entry in spandrelProbes.entries) {
          final diff = _maxRgbDiffFrom(
            cap.image,
            cap.rgba,
            2.0,
            entry.value,
            backdrop,
          );
          expect(
            diff,
            lessThanOrEqualTo(1),
            reason:
                '${entry.key} leaked Pass 1b weight/frost (maxDiff=$diff/255)',
          );
        }

        // Verify the glass slabs themselves actually rendered light frost
        // (brighter than raw backdrop 0xB8C8F4) AND that the band-decomposition
        // overlap collar (yTop - blend - 4..yTop - blend = y 72..76) has ZERO
        // visible seam compared to the adjacent flat slab interior (y 50).
        final topSlabRgb =
            _rgbAt(cap.image, cap.rgba, 2.0, const Offset(180, 50));
        final botSlabRgb =
            _rgbAt(cap.image, cap.rgba, 2.0, const Offset(180, 350));
        expect(topSlabRgb[0], greaterThan((backdrop.r * 255).round() + 15));
        expect(botSlabRgb[0], greaterThan((backdrop.r * 255).round() + 15));

        final topSlabColor = Color.fromARGB(
          255,
          topSlabRgb[0],
          topSlabRgb[1],
          topSlabRgb[2],
        );
        final collarDiff = _maxRgbDiffFrom(
          cap.image,
          cap.rgba,
          2.0,
          const Rect.fromLTWH(40, 66, 280, 16),
          topSlabColor,
        );
        expect(
          collarDiff,
          lessThanOrEqualTo(2),
          reason:
              'Band-decomposition overlap collar showed a seam (maxDiff=$collarDiff/255)',
        );
      },
    );

    testWidgets(
      'ios27Dark and ios27Light (sizeAdaptive: true full-shape frost) have zero spandrel leak',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(720, 840);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        const w = 360.0;
        const yTop = 120.0;
        const gapH = 140.0;
        const yBot = yTop + gapH;

        for (final (label, settings, backdrop) in [
          (
            'ios27Dark (FrostRows)',
            LiquidGlassSettings.ios27Dark.copyWith(
              thickness: 34.0,
              shadow: const <BoxShadow>[],
              shadowElevation: 0,
              sizeAdaptive: false,
            ),
            const Color(0xFF4C5E8A),
          ),
          (
            'ios27Light (sizeAdaptive: true full-shape frost)',
            LiquidGlassSettings.ios27Light.copyWith(
              thickness: 32.0,
              shadow: const <BoxShadow>[],
              shadowElevation: 0,
              sizeAdaptive: true,
            ),
            const Color(0xFFB8C8F4),
          ),
          (
            'ios27Clear (Pass 1a blur)',
            LiquidGlassSettings.ios27Clear.copyWith(
              thickness: 36.0,
              shadow: const <BoxShadow>[],
              shadowElevation: 0,
              sizeAdaptive: false,
            ),
            const Color(0xFF4C5E8A),
          ),
        ]) {
          final boundaryKey = GlobalKey();
          await tester.pumpWidget(
            buildCutoutScene(
              boundaryKey: boundaryKey,
              backdropColor: backdrop,
              settings: settings,
              w: w,
              yTop: yTop,
              gapH: gapH,
            ),
          );
          await tester.pumpAndSettle();

          final cap = await _captureBoundary(tester, boundaryKey, dpr: 2.0);
          addTearDown(cap.image.dispose);

          for (final rect in const <Rect>[
            Rect.fromLTWH(2, yTop - 9, 8, 7),
            Rect.fromLTWH(w - 10, yTop - 9, 8, 7),
            Rect.fromLTWH(2, yBot + 2, 8, 7),
            Rect.fromLTWH(w - 10, yBot + 2, 8, 7),
          ]) {
            final diff =
                _maxRgbDiffFrom(cap.image, cap.rgba, 2.0, rect, backdrop);
            expect(
              diff,
              lessThanOrEqualTo(1),
              reason: '$label leaked Pass 1 in $rect (maxDiff=$diff/255)',
            );
          }
        }
      },
    );

    testWidgets(
      'mid-scroll pre-snap smoothUnion cutout waist stays 0/255 clean on Impeller',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(720, 840);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        const backdrop = Color(0xFFB8C8F4);
        final boundaryKey = GlobalKey();
        const w = 360.0;
        const yTop = 140.0;
        const gapH = 100.0;
        const yMid = yTop + gapH * 0.5;

        // Tips separated by 8 pt (xTip = w/2 - 4): hard Path.combine leaves an
        // 8 pt vertical glass strip in the middle, while GPU smoothUnion bridges
        // the two cutouts together. That center waist MUST stay clean!
        await tester.pumpWidget(
          buildCutoutScene(
            boundaryKey: boundaryKey,
            backdropColor: backdrop,
            settings: LiquidGlassSettings.ios27Light.copyWith(
              thickness: 32.0,
              shadow: const <BoxShadow>[],
              shadowElevation: 0,
              sizeAdaptive: false,
            ),
            w: w,
            yTop: yTop,
            gapH: gapH,
            xTip: w * 0.5 - 4.0,
          ),
        );
        await tester.pumpAndSettle();

        final cap = await _captureBoundary(tester, boundaryKey, dpr: 2.0);
        addTearDown(cap.image.dispose);

        final waistDiff = _maxRgbDiffFrom(
          cap.image,
          cap.rgba,
          2.0,
          const Rect.fromLTWH(w * 0.5 - 3, yMid - 4, 6, 8),
          backdrop,
        );
        expect(
          waistDiff,
          lessThanOrEqualTo(1),
          reason:
              'Pre-snap smoothUnion cutout waist leaked Pass 1b (maxDiff=$waistDiff/255)',
        );
      },
    );

    testWidgets(
      'interior oval hole cutout renders clean backdrop inside hole and seamless frosted ring',
      skip: skipImpeller,
      (tester) async {
        tester.view.physicalSize = const Size(520, 440);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.runAsync(() => LiquidGlassWidgets.initialize());

        const backdrop = Color(0xFFB8C8F4);
        final boundaryKey = GlobalKey();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: boundaryKey,
              child: SizedBox(
                width: 260,
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: backdrop),
                    AdaptiveLiquidGlassLayer(
                      quality: GlassQuality.premium,
                      blendAmount: 18.0,
                      settings: LiquidGlassSettings.ios27Light.copyWith(
                        thickness: 24.0,
                        shadow: const <BoxShadow>[],
                        shadowElevation: 0,
                        sizeAdaptive: false,
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left: 20,
                            top: 20,
                            width: 220,
                            height: 180,
                            child: AdaptiveGlass.grouped(
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 28,
                              ),
                              quality: GlassQuality.premium,
                              child: const SizedBox.expand(),
                            ),
                          ),
                          Positioned(
                            left: 95,
                            top: 75,
                            width: 70,
                            height: 70,
                            child: AdaptiveGlass.cutout(
                              shape: const LiquidOval(),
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
        );
        await tester.pumpAndSettle();

        final cap = await _captureBoundary(tester, boundaryKey, dpr: 2.0);
        addTearDown(cap.image.dispose);

        // Center of circular hole (130, 110) must be completely untouched backdrop.
        final holeDiff = _maxRgbDiffFrom(
          cap.image,
          cap.rgba,
          2.0,
          const Rect.fromLTWH(116, 96, 28, 28),
          backdrop,
        );
        expect(
          holeDiff,
          lessThanOrEqualTo(1),
          reason: 'Oval hole center leaked Pass 1b (maxDiff=$holeDiff/255)',
        );

        // Outer squircle corner spandrel (22, 22) must also stay untouched.
        final outerDiff = _maxRgbDiffFrom(
          cap.image,
          cap.rgba,
          2.0,
          const Rect.fromLTWH(20, 20, 4, 4),
          backdrop,
        );
        expect(outerDiff, lessThanOrEqualTo(1));

        // Glass ring interior (55, 110) must be bright frosted light glass.
        final ringRgb = _rgbAt(cap.image, cap.rgba, 2.0, const Offset(55, 110));
        expect(ringRgb[0], greaterThan((backdrop.r * 255).round() + 15));
      },
    );

    testWidgets(
      'CPU evalSceneSdf matches GPU liquid_glass_geometry_blended.frag across all 4 RawShapeTypes',
      skip: skipImpeller,
      (tester) async {
        // Directly compare GPU shader matte alpha against CPU evalSceneSdf
        // across squircle (1), ellipse (2), roundrect (3), and popoverArrow (4)
        // with smooth boolean subtraction enabled.
        final program = (await tester.runAsync(
          () => ui.FragmentProgram.fromAsset(ShaderKeys.blendedGeometry),
        ))!;
        final shader = program.fragmentShader();
        addTearDown(shader.dispose);

        const w = 260;
        const h = 220;
        const dpr = 2.0;
        const blend = 20.0;

        final shapes = <ShapeGeometry>[
          _shapeGeo(
            shape: const LiquidArrowedRoundedSuperellipse(
              borderRadius: 24,
              arrowDirection: AxisDirection.up,
              arrowCenter: 130,
              arrowHeight: 16,
            ),
            bounds: const Rect.fromLTWH(30, 24, 200, 146),
          ),
          _shapeGeo(
            shape: const LiquidOval(),
            bounds: const Rect.fromLTWH(100, 88, 60, 48),
            isCutout: true,
          ),
          _shapeGeo(
            shape: const LiquidRoundedRectangle(borderRadius: 12),
            bounds: const Rect.fromLTWH(20, 128, 48, 48),
            isCutout: true,
          ),
        ];

        final builder = CutoutSdfContourBuilder();
        builder.loadShapes(shapes, blend: blend, devicePixelRatio: dpr);

        // Pack the exact same slots into the GPU geometry shader.
        const maxShapes = 16;
        shader
          ..setFloat(0, w * dpr)
          ..setFloat(1, h * dpr)
          ..setFloat(2, 1.2)
          ..setFloat(3, 0.0)
          ..setFloat(4, 16.0 * (dpr / 3.0))
          ..setFloat(5, blend * dpr)
          ..setFloat(6, 4.0) // 2 slots for arrowed body + 2 cutout slots
          ..setFloat(7, dpr);

        final arrowLayout = resolvePopoverArrowSlotLayout(
          shapes[0].shape as LiquidArrowedRoundedSuperellipse,
          shapes[0].shapeBounds,
          shapes[0].shapeBounds.size,
        );
        final gpuSlots = <List<double>>[
          [
            1.0,
            arrowLayout.bodyRect.center.dx * dpr,
            arrowLayout.bodyRect.center.dy * dpr,
            arrowLayout.bodyRect.width * dpr,
            arrowLayout.bodyRect.height * dpr,
            arrowLayout.bodyRadius * dpr,
            arrowLayout.bodyRadius * dpr,
          ],
          [
            4.0,
            arrowLayout.innerApex.dx * dpr,
            arrowLayout.innerApex.dy * dpr,
            arrowLayout.triHalfWidth * dpr,
            arrowLayout.triHeight * dpr,
            arrowLayout.tipRadius * dpr,
            arrowLayout.dirCode,
          ],
          [
            -2.0,
            shapes[1].shapeBounds.center.dx * dpr,
            shapes[1].shapeBounds.center.dy * dpr,
            shapes[1].shapeBounds.width * dpr,
            shapes[1].shapeBounds.height * dpr,
            0.0,
            0.0,
          ],
          [
            -3.0,
            shapes[2].shapeBounds.center.dx * dpr,
            shapes[2].shapeBounds.center.dy * dpr,
            shapes[2].shapeBounds.width * dpr,
            shapes[2].shapeBounds.height * dpr,
            12.0 * dpr,
            12.0 * dpr,
          ],
        ];
        for (var i = 0; i < maxShapes; i++) {
          final base = 8 + i * 7;
          final s = i < gpuSlots.length ? gpuSlots[i] : null;
          for (var j = 0; j < 7; j++) {
            shader.setFloat(base + j, s != null ? s[j] : 0.0);
          }
        }
        shader.setFloat(8 + maxShapes * 7, 1.0); // uNativeEdge = frosted

        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.drawRect(
          Rect.fromLTWH(0, 0, w * dpr, h * dpr),
          ui.Paint()..shader = shader,
        );
        final picture = recorder.endRecording();
        final image = (await tester.runAsync(
          () => picture.toImage((w * dpr).round(), (h * dpr).round()),
        ))!;
        picture.dispose();
        addTearDown(image.dispose);
        final rgba = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        final data = rgba.buffer.asUint8List();

        // Sweep across the entire 260×220 canvas:
        // - Whenever CPU evalSceneSdf <= -1.5 pt -> GPU matte MUST be opaque (a >= 240).
        // - Whenever CPU evalSceneSdf >= +1.5 pt -> GPU matte MUST be transparent (a <= 15).
        var mismatches = 0;
        for (var ly = 4; ly < h - 4; ly += 4) {
          for (var lx = 4; lx < w - 4; lx += 4) {
            final sd = builder.evalSceneSdf(lx + 0.25, ly + 0.25);
            final px = (lx * dpr).round();
            final py = (ly * dpr).round();
            final alpha = data[(py * image.width + px) * 4 + 3];
            if (sd <= -1.5 && alpha < 240) mismatches++;
            if (sd >= 1.5 && alpha > 15) mismatches++;
          }
        }
        expect(
          mismatches,
          equals(0),
          reason:
              'CPU CutoutSdfContourBuilder diverged from GPU sdf.glsl ($mismatches pts)',
        );
      },
    );
  });
}

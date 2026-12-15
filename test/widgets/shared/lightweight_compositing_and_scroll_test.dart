// Tests verifying on-demand compositing and transform-tracking gating for
// LightweightLiquidGlass (#650) while preserving #644 shape-clip correctness.
//
// `alwaysNeedsCompositing` is `@protected` on RenderObject; we inspect it
// directly to verify the compositing bit contract.
// ignore_for_file: invalid_use_of_protected_member

import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

RenderObject _findLightweightRenderObject(WidgetTester tester) {
  RenderObject? found;
  void visit(RenderObject ro) {
    if (ro.runtimeType.toString() == '_RenderLightweightGlass') {
      found = ro;
      return;
    }
    ro.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  expect(found, isNotNull);
  return found!;
}

bool _hasDescendantLayer<T extends Layer>(Layer? root) {
  if (root == null) return false;
  if (root is T) return true;
  if (root is ContainerLayer) {
    var child = root.firstChild;
    while (child != null) {
      if (_hasDescendantLayer<T>(child)) return true;
      child = child.nextSibling;
    }
  }
  return false;
}

Future<List<int>> _samplePixel(
  WidgetTester tester,
  GlobalKey boundaryKey,
  int x,
  int y,
) async {
  late List<int> rgba;
  await tester.runAsync(() async {
    final boundary = boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    final offset = (y * width + x) * 4;
    rgba = [
      bytes!.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
      bytes.getUint8(offset + 3),
    ];
  });
  return rgba;
}

void main() {
  setUp(LightweightLiquidGlass.resetForTesting);
  tearDown(LightweightLiquidGlass.resetForTesting);

  group('LightweightLiquidGlass on-demand compositing (#650)', () {
    testWidgets(
        'zero-blur surface without backgroundKey stays non-composited after shader load',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 120,
              height: 48,
              child: LightweightLiquidGlass(
                shape: LiquidRoundedSuperellipse(borderRadius: 16),
                settings: LiquidGlassSettings(blur: 0, thickness: 12),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final ro = _findLightweightRenderObject(tester);
      expect(ro.alwaysNeedsCompositing, isFalse);
      expect(ro.needsCompositing, isFalse);
      expect(
        _hasDescendantLayer<BackdropFilterLayer>(
          tester.binding.renderViews.first.debugLayer,
        ),
        isFalse,
      );
    });

    testWidgets(
        'ancestor-blurred inLayer surface (skipBlur) without backgroundKey stays non-composited',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: InheritedLiquidGlass(
              settings: LiquidGlassSettings(blur: 12, thickness: 16),
              isBlurProvidedByAncestor: true,
              child: SizedBox(
                width: 120,
                height: 48,
                child: LightweightLiquidGlass.inLayer(
                  shape: LiquidRoundedSuperellipse(borderRadius: 16),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final ro = _findLightweightRenderObject(tester);
      expect(ro.alwaysNeedsCompositing, isFalse);
      expect(ro.needsCompositing, isFalse);
    });

    testWidgets(
        'blur > 0 without ancestor blur composites for BackdropFilterLayer only',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 120,
              height: 48,
              child: LightweightLiquidGlass(
                shape: LiquidRoundedSuperellipse(borderRadius: 16),
                settings: LiquidGlassSettings(blur: 10, thickness: 16),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final ro = _findLightweightRenderObject(tester);
      expect(ro.alwaysNeedsCompositing, isTrue);
      expect(ro.needsCompositing, isTrue);
      expect(
        _hasDescendantLayer<BackdropFilterLayer>(
          tester.binding.renderViews.first.debugLayer,
        ),
        isTrue,
      );
    });

    testWidgets(
        'zero-blur surface WITH backgroundKey composites for transform tracking',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      final bgKey = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              RepaintBoundary(
                key: bgKey,
                child: const SizedBox(width: 200, height: 200),
              ),
              Center(
                child: SizedBox(
                  width: 120,
                  height: 48,
                  child: LightweightLiquidGlass(
                    shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                    settings: const LiquidGlassSettings(blur: 0, thickness: 12),
                    backgroundKey: bgKey,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      final ro = _findLightweightRenderObject(tester);
      expect(ro.alwaysNeedsCompositing, isTrue);
      expect(ro.needsCompositing, isTrue);
    });

    testWidgets(
        'toggling blur, skipBlur, and backgroundKey dynamically updates compositing bits',
        (tester) async {
      await tester.runAsync(LightweightLiquidGlass.preWarm);
      final bgKey = GlobalKey();

      Widget buildTree({
        required double blur,
        required bool ancestorBlur,
        GlobalKey? backgroundKey,
      }) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              RepaintBoundary(
                key: bgKey,
                child: const SizedBox(width: 200, height: 200),
              ),
              Center(
                child: InheritedLiquidGlass(
                  settings: LiquidGlassSettings(blur: blur, thickness: 16),
                  isBlurProvidedByAncestor: ancestorBlur,
                  child: SizedBox(
                    width: 120,
                    height: 48,
                    child: LightweightLiquidGlass.inLayer(
                      shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                      backgroundKey: backgroundKey,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      // 1. blur == 0, no ancestor blur, no backgroundKey -> non-composited
      await tester.pumpWidget(buildTree(blur: 0, ancestorBlur: false));
      await tester.pump();
      expect(_findLightweightRenderObject(tester).needsCompositing, isFalse);

      // 2. blur > 0 -> composited
      await tester.pumpWidget(buildTree(blur: 10, ancestorBlur: false));
      await tester.pump();
      expect(_findLightweightRenderObject(tester).needsCompositing, isTrue);

      // 3. ancestor blur takes over (skipBlur == true) -> non-composited
      await tester.pumpWidget(buildTree(blur: 10, ancestorBlur: true));
      await tester.pump();
      expect(_findLightweightRenderObject(tester).needsCompositing, isFalse);

      // 4. backgroundKey attached -> composited
      await tester.pumpWidget(
        buildTree(blur: 10, ancestorBlur: true, backgroundKey: bgKey),
      );
      await tester.pump();
      expect(_findLightweightRenderObject(tester).needsCompositing, isTrue);

      // 5. backgroundKey removed -> non-composited again
      await tester.pumpWidget(buildTree(blur: 10, ancestorBlur: true));
      await tester.pump();
      expect(_findLightweightRenderObject(tester).needsCompositing, isFalse);
    });

    testWidgets(
        'zero-blur RepaintBoundary pill renders identically after composited translation without repainting',
        (tester) async {
      if (kIsWeb) return;
      await tester.runAsync(LightweightLiquidGlass.preWarm);

      final sceneKey = GlobalKey();
      final offsetNotifier = ValueNotifier<Offset>(Offset.zero);
      addTearDown(offsetNotifier.dispose);

      // Build a RepaintBoundary-isolated glass pill moved solely by a
      // composited Transform (Layer-level translation, no inner repaint).
      const pill = RepaintBoundary(
        child: SizedBox(
          width: 100,
          height: 100,
          child: LightweightLiquidGlass(
            shape: LiquidOval(),
            settings: LiquidGlassSettings(
              blur: 0,
              thickness: 16,
              glassColor: Color(0xCC2266FF),
              lightIntensity: 1.0,
            ),
            child: SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: sceneKey,
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: Align(
                alignment: Alignment.topLeft,
                child: ValueListenableBuilder<Offset>(
                  valueListenable: offsetNotifier,
                  builder: (_, delta, child) => Transform.translate(
                    offset: delta,
                    child: child,
                  ),
                  child: pill,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Sample interior, rim (45° top-left along default lightAngle and 4
      // cardinal edge points where SDF normal/specular depends strictly on
      // localLogical), and clipped corner at origin (0, 0).
      final centerAtOrigin = await _samplePixel(tester, sceneKey, 50, 50);
      final diagRimAtOrigin = await _samplePixel(tester, sceneKey, 15, 15);
      final topRimAtOrigin = await _samplePixel(tester, sceneKey, 50, 1);
      final bottomRimAtOrigin = await _samplePixel(tester, sceneKey, 50, 98);
      final leftRimAtOrigin = await _samplePixel(tester, sceneKey, 1, 50);
      final rightRimAtOrigin = await _samplePixel(tester, sceneKey, 98, 50);
      final cornerAtOrigin = await _samplePixel(tester, sceneKey, 2, 2);
      expect(cornerAtOrigin, equals([0, 0, 0, 255]),
          reason: 'Outside circular clip must stay black');
      expect(centerAtOrigin[2], greaterThan(80),
          reason: 'Inside tinted glass oval must render blue glass body');
      // Sanity: rim/specular edge pixel must differ visibly from flat interior,
      // proving the fragment shader (not the flat fallback rect) rendered.
      expect(
        diagRimAtOrigin,
        isNot(equals(centerAtOrigin)),
        reason: '45° top-left lit rim ($diagRimAtOrigin) must differ from '
            'center ($centerAtOrigin)',
      );

      // Translate by (140, 90) without rebuilding or repainting `pill`.
      offsetNotifier.value = const Offset(140, 90);
      await tester.pump();

      final ro = _findLightweightRenderObject(tester);
      expect(ro.debugNeedsPaint, isFalse);

      final centerMoved = await _samplePixel(tester, sceneKey, 190, 140);
      final diagRimMoved = await _samplePixel(tester, sceneKey, 155, 105);
      final topRimMoved = await _samplePixel(tester, sceneKey, 190, 91);
      final bottomRimMoved = await _samplePixel(tester, sceneKey, 190, 188);
      final leftRimMoved = await _samplePixel(tester, sceneKey, 141, 140);
      final rightRimMoved = await _samplePixel(tester, sceneKey, 238, 140);
      final cornerMoved = await _samplePixel(tester, sceneKey, 142, 92);
      final oldCenter = await _samplePixel(tester, sceneKey, 50, 50);

      expect(oldCenter, equals([0, 0, 0, 255]),
          reason: 'Original position should now be background black');
      expect(cornerMoved, equals([0, 0, 0, 255]),
          reason: 'Moved corner outside ClipOval must remain clipped');
      expect(centerMoved, equals(centerAtOrigin),
          reason: 'Interior must remain pixel-identical after move');
      expect(diagRimMoved, equals(diagRimAtOrigin),
          reason: '45° specular rim must not drift after composited move');
      expect(topRimMoved, equals(topRimAtOrigin),
          reason: 'Top rim must not drift after composited move');
      expect(bottomRimMoved, equals(bottomRimAtOrigin),
          reason: 'Bottom rim must not drift after composited move');
      expect(leftRimMoved, equals(leftRimAtOrigin),
          reason: 'Left rim must not drift after composited move');
      expect(rightRimMoved, equals(rightRimAtOrigin),
          reason: 'Right rim must not drift after composited move');
    });

    testWidgets(
        'blurred RepaintBoundary pill renders identically after composited translation without repainting',
        (tester) async {
      if (kIsWeb) return;
      await tester.runAsync(LightweightLiquidGlass.preWarm);

      final sceneKey = GlobalKey();
      final offsetNotifier = ValueNotifier<Offset>(Offset.zero);
      addTearDown(offsetNotifier.dispose);

      const pill = RepaintBoundary(
        child: SizedBox(
          width: 100,
          height: 100,
          child: LightweightLiquidGlass(
            shape: LiquidOval(),
            settings: LiquidGlassSettings(
              blur: 8,
              thickness: 16,
              glassColor: Color(0xCC2266FF),
              lightIntensity: 1.0,
            ),
            child: SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: sceneKey,
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: Align(
                alignment: Alignment.topLeft,
                child: ValueListenableBuilder<Offset>(
                  valueListenable: offsetNotifier,
                  builder: (_, delta, child) => Transform.translate(
                    offset: delta,
                    child: child,
                  ),
                  child: pill,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final topRimAtOrigin = await _samplePixel(tester, sceneKey, 50, 2);
      final leftRimAtOrigin = await _samplePixel(tester, sceneKey, 2, 50);

      offsetNotifier.value = const Offset(110, 75);
      await tester.pump();

      final ro = _findLightweightRenderObject(tester);
      expect(ro.debugNeedsPaint, isFalse);

      final topRimMoved = await _samplePixel(tester, sceneKey, 160, 77);
      final leftRimMoved = await _samplePixel(tester, sceneKey, 112, 125);
      expect(topRimMoved, equals(topRimAtOrigin));
      expect(leftRimMoved, equals(leftRimAtOrigin));
    });
  });
}

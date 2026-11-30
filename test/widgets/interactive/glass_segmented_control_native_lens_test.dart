import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/scrollable_segment_content.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/segmented_control_internal.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';

import '../../shared/test_helpers.dart';

const _segments = [
  GlassSegment(label: 'Day'),
  GlassSegment(label: 'Week'),
  GlassSegment(label: 'Month'),
];

const _scrollableSegments = [
  GlassSegment(label: 'All'),
  GlassSegment(label: 'Photos'),
  GlassSegment(label: 'Videos'),
  GlassSegment(label: 'Documents'),
  GlassSegment(label: 'Favorites'),
];

Widget _segmented({
  GlassQuality quality = GlassQuality.premium,
  IndicatorLensOptics? indicatorLens,
  Axis direction = Axis.horizontal,
  TextDirection textDirection = TextDirection.ltr,
  int selectedIndex = 0,
  Color? indicatorColor,
  Color? activeSelectedColor,
  TextStyle? selectedTextStyle,
  ValueChanged<int>? onSegmentSelected,
}) {
  return createTestApp(
    child: Directionality(
      textDirection: textDirection,
      child: Center(
        child: SizedBox(
          width: direction == Axis.horizontal ? 320 : null,
          child: GlassSegmentedControl(
            segments: _segments,
            selectedIndex: selectedIndex,
            onSegmentSelected: onSegmentSelected ?? (_) {},
            quality: quality,
            indicatorLens: indicatorLens,
            direction: direction,
            indicatorColor: indicatorColor,
            activeSelectedColor: activeSelectedColor,
            selectedTextStyle: selectedTextStyle,
          ),
        ),
      ),
    ),
  );
}

Widget _scrollableSegmented({
  GlassQuality quality = GlassQuality.premium,
  IndicatorLensOptics? indicatorLens,
  MaskingQuality maskingQuality = MaskingQuality.high,
  ScrollController? scrollController,
  DividerSettings? dividerSettings,
  EdgeInsetsGeometry indicatorExpansion =
      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  int selectedIndex = 0,
}) {
  return createTestApp(
    child: Center(
      child: SizedBox(
        width: 240,
        child: GlassSegmentedControl.scrollable(
          segments: _scrollableSegments,
          selectedIndex: selectedIndex,
          onSegmentSelected: (_) {},
          quality: quality,
          indicatorLens: indicatorLens,
          maskingQuality: maskingQuality,
          scrollController: scrollController,
          dividerSettings: dividerSettings,
          indicatorExpansion: indicatorExpansion,
        ),
      ),
    ),
  );
}

void main() {
  tearDown(() => SegmentedControlContent.debugNativeLensSupported = null);

  group('supportsNativeLens gating', () {
    test('fixed requires premium quality and shader filter support', () {
      SegmentedControlContent.debugNativeLensSupported = true;
      expect(
        SegmentedControlContent.supportsNativeLens(
          quality: GlassQuality.premium,
        ),
        isTrue,
      );
      expect(
        SegmentedControlContent.supportsNativeLens(
          quality: GlassQuality.standard,
        ),
        isFalse,
      );
      expect(
        SegmentedControlContent.supportsNativeLens(
          quality: GlassQuality.minimal,
        ),
        isFalse,
      );

      SegmentedControlContent.debugNativeLensSupported = false;
      expect(
        SegmentedControlContent.supportsNativeLens(
          quality: GlassQuality.premium,
        ),
        isFalse,
      );
    });

    test('scrollable additionally requires MaskingQuality.high', () {
      SegmentedControlContent.debugNativeLensSupported = true;
      expect(
        ScrollableSegmentContent.supportsNativeLens(
          quality: GlassQuality.premium,
          maskingQuality: MaskingQuality.high,
        ),
        isTrue,
      );
      expect(
        ScrollableSegmentContent.supportsNativeLens(
          quality: GlassQuality.premium,
          maskingQuality: MaskingQuality.off,
        ),
        isFalse,
      );
      expect(
        ScrollableSegmentContent.supportsNativeLens(
          quality: GlassQuality.standard,
          maskingQuality: MaskingQuality.high,
        ),
        isFalse,
      );
    });
  });

  group('GlassSegmentedControl fixed native lens', () {
    testWidgets('keeps single-pass path when shader filter is unavailable',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = false;
      await tester.pumpWidget(_segmented());
      expect(find.byType(LensContentWarp), findsNothing);
    });

    testWidgets(
        'mounts LensContentWarp with segmentedControl preset by default',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(_segmented());

      final warp = tester.widget<LensContentWarp>(find.byType(LensContentWarp));
      expect(warp.optics, IndicatorLensOptics.segmentedControl);
      expect(
        find.descendant(
          of: find.byType(LensContentWarp),
          matching: find.text('Day'),
        ),
        findsOneWidget,
      );

      // The glass-painting AnimatedGlassIndicator receives the calibrated optics
      // and defers its inner shadow to Pass 5 above the warped content.
      final glassIndicator = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .singleWhere((w) => w.paintGlass);
      expect(glassIndicator.lensOptics, IndicatorLensOptics.segmentedControl);
      expect(glassIndicator.paintInnerShadow, isFalse);
    });

    testWidgets('IndicatorLensOptics.disabled and standard quality opt out',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(
        _segmented(indicatorLens: IndicatorLensOptics.disabled),
      );
      expect(find.byType(LensContentWarp), findsNothing);

      await tester.pumpWidget(_segmented(quality: GlassQuality.standard));
      expect(find.byType(LensContentWarp), findsNothing);
    });

    testWidgets('supports custom IndicatorLensOptics override', (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      const custom = IndicatorLensOptics(
        contentDisplacement: -12.0,
        aberration: 1.0,
        aberrationBand: 6.0,
      );
      await tester.pumpWidget(_segmented(indicatorLens: custom));

      final warp = tester.widget<LensContentWarp>(find.byType(LensContentWarp));
      expect(warp.optics, custom);
    });

    testWidgets('works in vertical direction (Axis.vertical)', (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(_segmented(direction: Axis.vertical));
      await tester.pumpAndSettle();

      final warp = tester.widget<LensContentWarp>(find.byType(LensContentWarp));
      expect(warp.optics, IndicatorLensOptics.segmentedControl);
      // Verify the lens geometry sits on the top segment (index 0) vertically.
      final geom = warp.lensGeometry(const Size(88, 168));
      // Inner track is 40x120 (shifted by _kLensBleed=24). Top segment center y = 24 + 20 = 44.
      expect(geom.rrect.center.dy, closeTo(44.0, 0.5));
      expect(geom.rrect.height, closeTo(40.0, 0.5));
    });

    testWidgets('mirrors lens geometry in RTL layout', (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(
        _segmented(textDirection: TextDirection.rtl, selectedIndex: 0),
      );
      await tester.pumpAndSettle();

      final warp = tester.widget<LensContentWarp>(find.byType(LensContentWarp));
      // Inner width 300 (outer 348 with 24 bleed on each side). Segment 0 in RTL
      // occupies the rightmost third [200..300] -> center x = 24 + 250 = 274.
      final geom = warp.lensGeometry(const Size(348, 84));
      expect(geom.rrect.center.dx, closeTo(274.0, 0.5));
    });

    testWidgets(
        'excludes selected overlay from semantics and keyboard Tab focus',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_segmented());
        await tester.pumpAndSettle();

        // Exactly one semantics node per segment despite dual-layer labels.
        expect(find.bySemanticsLabel('Day'), findsOneWidget);
        expect(find.bySemanticsLabel('Week'), findsOneWidget);
        expect(find.bySemanticsLabel('Month'), findsOneWidget);

        // Tab traversal visits each of the 3 segments once (no duplicate focus stops).
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final firstFocus = FocusManager.instance.primaryFocus;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final secondFocus = FocusManager.instance.primaryFocus;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final thirdFocus = FocusManager.instance.primaryFocus;

        expect(
          {firstFocus, secondFocus, thirdFocus}.length,
          3,
          reason: 'Each segment must have exactly one keyboard focus stop.',
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
        'propagates activeSelectedColor into warped selected overlay while lifted',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      const liftedAccent = Color(0xFF007AFF);
      await tester.pumpWidget(
        _segmented(
          indicatorColor: const Color(0xFF111111),
          selectedTextStyle: const TextStyle(color: CupertinoColors.white),
          activeSelectedColor: liftedAccent,
        ),
      );
      await tester.pumpAndSettle();

      // Press and hold so thickness ramps above 0.15 (glassPhase == 1.0).
      final center = tester.getCenter(find.byType(GlassSegmentedControl));
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      final overlayDayStyle = tester
          .widget<AnimatedDefaultTextStyle>(
            find
                .descendant(
                  of: find.byType(LensContentWarp),
                  matching: find.byType(AnimatedDefaultTextStyle),
                )
                .first,
          )
          .style;
      expect(overlayDayStyle.color, liftedAccent);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
        'pressing directly on the selected segment lifts the native lens',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(_segmented(selectedIndex: 0));
      await tester.pumpAndSettle();

      // Press directly on the centre of the first (selected) segment —
      // inverseClipper must not punch a hit-test hole over the selected pill.
      final box = tester.getRect(find.byType(GlassSegmentedControl));
      final selectedCenter = Offset(box.left + box.width / 6, box.center.dy);
      final gesture = await tester.startGesture(selectedCenter);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));

      final warp = tester.widget<LensContentWarp>(find.byType(LensContentWarp));
      expect(warp.lift, greaterThan(0.1));
      expect(find.byType(AnimatedGlassIndicator), findsNWidgets(3));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedGlassIndicator), findsNWidgets(2));
    });

    testWidgets(
        'dynamic lensBleed scales above 24 pt for large custom indicatorExpansion',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(
        createTestApp(
          child: Center(
            child: SizedBox(
              width: 320,
              child: GlassSegmentedControl(
                segments: _segments,
                selectedIndex: 0,
                onSegmentSelected: (_) {},
                quality: GlassQuality.premium,
                indicatorExpansion:
                    const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final positioned = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.byType(LensContentWarp),
              matching: find.byType(Positioned),
            )
            .first,
      );
      // maxExpansion = 40 -> lensBleed = max(24, 40 + 12) = 52.
      expect(positioned.left, -52.0);
      expect(positioned.right, -52.0);
      expect(positioned.top, -52.0);
      expect(positioned.bottom, -52.0);
    });
  });

  group('GlassSegmentedControl.scrollable native lens', () {
    testWidgets(
        'mounts LensContentWarp after measurement without duplicating ScrollController',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _scrollableSegmented(scrollController: controller),
      );
      await tester.pumpAndSettle();

      expect(controller.positions.length, 1);
      final warp = tester.widget<LensContentWarp>(find.byType(LensContentWarp));
      expect(warp.optics, IndicatorLensOptics.segmentedControl);

      // Pressing directly on the selected scrollable segment lifts the lens.
      final box = tester.getRect(find.byType(GlassSegmentedControl));
      final gesture = await tester.startGesture(
        Offset(box.left + 20, box.center.dy),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        tester.widget<LensContentWarp>(find.byType(LensContentWarp)).lift,
        greaterThan(0.1),
      );
      await gesture.up();
      await tester.pumpAndSettle();

      // Scroll and confirm overlay stays mounted with single ScrollController.
      controller.jumpTo(40.0);
      await tester.pump();
      expect(controller.positions.length, 1);
      expect(find.byType(LensContentWarp), findsOneWidget);
    });

    testWidgets('MaskingQuality.off and IndicatorLensOptics.disabled opt out',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(
        _scrollableSegmented(maskingQuality: MaskingQuality.off),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LensContentWarp), findsNothing);

      await tester.pumpWidget(
        _scrollableSegmented(indicatorLens: IndicatorLensOptics.disabled),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LensContentWarp), findsNothing);
    });

    testWidgets(
        'paints dividers in unselected strip (and not inside LensContentWarp)',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      await tester.pumpWidget(
        _scrollableSegmented(
          dividerSettings: const DividerSettings(
            thickness: 1.5,
            isHideAutomatically: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unselected inverse-clipped strip paints dividers (4 dividers for 5 tabs),
      // while LensContentWarp leaves only SizedBox spacers so dividers never
      // paint on top of the lifted lens.
      expect(
        find.descendant(
          of: find.byType(LensContentWarp),
          matching: find.byType(AnimatedOpacity),
        ),
        findsNothing,
      );
      // Outside Opacity(0.0) interactive layer: the inverse-clipped visual strip
      // has AnimatedOpacity dividers with visible opacity 1.0.
      final dividersInUnselectedStrip = tester.widgetList<AnimatedOpacity>(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is ClipPath && w.clipper is JellyClipper,
          ),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(dividersInUnselectedStrip.length, _scrollableSegments.length - 1);
      expect(dividersInUnselectedStrip.every((d) => d.opacity == 1.0), isTrue);
    });

    testWidgets(
        'clips scrollable selected overlay to bar ClipRRect at rest and lifts to Clip.none',
        (tester) async {
      SegmentedControlContent.debugNativeLensSupported = true;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollableSegmented(scrollController: controller),
      );
      await tester.pumpAndSettle();

      // At rest, ClipRRect inside LensContentWarp clips to bar bounds so
      // scrolling the selected segment off-edge does not bleed into lensBleed.
      ClipRRect overlayClip() => tester.widget<ClipRRect>(
            find.descendant(
              of: find.byType(LensContentWarp),
              matching: find.byType(ClipRRect),
            ),
          );
      expect(overlayClip().clipBehavior, Clip.antiAlias);

      // While lifted, ClipRRect relaxes to Clip.none so the bloom can overhang.
      final box = tester.getRect(find.byType(GlassSegmentedControl));
      final gesture = await tester.startGesture(
        Offset(box.left + 20, box.center.dy),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      expect(overlayClip().clipBehavior, Clip.none);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(overlayClip().clipBehavior, Clip.antiAlias);
    });
  });

  group('JellyClipper extended geometry', () {
    test('respects indicatorPadding: EdgeInsets.zero in horizontal mode', () {
      final clipper = JellyClipper(
        itemCount: 3,
        alignment: Alignment.centerLeft,
        thickness: 0.0,
        expansion: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        transform: Matrix4.identity(),
        borderRadius: GlassDefaults.capsuleRadius,
        indicatorPadding: EdgeInsets.zero,
      );
      final geom = clipper.lensGeometry(const Size(300, 36));
      expect(geom.rrect.outerRect, const Rect.fromLTRB(0, 0, 100, 36));
    });

    test('computes vertical cell rect and rotates expansion for Axis.vertical',
        () {
      final clipper = JellyClipper(
        itemCount: 3,
        alignment: Alignment.bottomCenter,
        direction: Axis.vertical,
        thickness: 1.0,
        expansion: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        transform: Matrix4.identity(),
        borderRadius: GlassDefaults.capsuleRadius,
        indicatorPadding: EdgeInsets.zero,
      );
      // 3 vertical cells of height 50 -> bottom cell is [100..150].
      // Rotated expansion: left/right = vertical(8), top/bottom = horizontal(12).
      final geom = clipper.lensGeometry(const Size(52, 150));
      expect(geom.rrect.outerRect, const Rect.fromLTRB(-8, 88, 60, 162));
    });

    test('uses exactWidth and exactOffset for scrollable segments', () {
      final clipper = JellyClipper(
        itemCount: 5,
        alignment: Alignment.center,
        thickness: 1.0,
        expansion: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        transform: Matrix4.identity(),
        borderRadius: GlassDefaults.capsuleRadius,
        indicatorPadding: EdgeInsets.zero,
        exactWidth: 72,
        exactOffset: 48,
      );
      final geom = clipper.lensGeometry(const Size(240, 40));
      expect(geom.rrect.outerRect, const Rect.fromLTRB(38, -6, 130, 46));
    });
  });
}

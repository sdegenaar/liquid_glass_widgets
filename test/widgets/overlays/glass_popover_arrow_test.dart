import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/liquid_glass_self_scale_scope.dart';
import 'package:liquid_glass_widgets/src/widgets/overlays/arrowed_popover_layout.dart';

void main() {
  group('computeArrowedPopoverLayout', () {
    const screenSize = Size(402, 874);
    const bodySize = Size(240, 140);
    const safeInsets = EdgeInsets.fromLTRB(10, 72, 10, 44);

    test('auto-placement chooses above first when space permits', () {
      const anchor = Rect.fromLTWH(161, 415, 80, 44);
      final layout = computeArrowedPopoverLayout(
        anchorRect: anchor,
        bodySize: bodySize,
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(layout.arrowDirection, AxisDirection.down);
      expect(layout.outerRect.bottom, closeTo(anchor.top, 0.01));
      expect(layout.outerRect.height, closeTo(153.0, 0.01));
      expect(layout.outerRect.width, closeTo(240.0, 0.01));
      expect(layout.bodyRect.height, closeTo(140.0, 0.01));
      expect(layout.arrowCenter, closeTo(120.0, 0.01));
      expect(layout.arrowTipAlignment, const Alignment(0.0, 1.0));
      expect(layout.contentPadding, const EdgeInsets.only(bottom: 13.0));
    });

    test('auto-placement falls back to below when above does not fit', () {
      const anchor = Rect.fromLTWH(161, 90, 80, 44);
      final layout = computeArrowedPopoverLayout(
        anchorRect: anchor,
        bodySize: bodySize,
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(layout.arrowDirection, AxisDirection.up);
      expect(layout.outerRect.top, closeTo(anchor.bottom, 0.01));
      expect(layout.arrowTipAlignment, const Alignment(0.0, -1.0));
      expect(layout.contentPadding, const EdgeInsets.only(top: 13.0));
    });

    test('auto-placement falls back to right then left when vertical fails',
        () {
      const shortScreen = Size(500, 220);
      const tightSafe = EdgeInsets.all(10);
      const smallBody = Size(180, 140);

      // Anchor near left edge -> right fits (500 - 10 - 60 = 430 >= 193).
      final rightLayout = computeArrowedPopoverLayout(
        anchorRect: const Rect.fromLTWH(16, 88, 44, 44),
        bodySize: smallBody,
        screenSize: shortScreen,
        safeAreaInsets: tightSafe,
        textDirection: TextDirection.ltr,
      );
      expect(rightLayout.arrowDirection, AxisDirection.left);
      expect(rightLayout.outerRect.left, closeTo(60.0, 0.01));
      expect(rightLayout.contentPadding, const EdgeInsets.only(left: 13.0));

      // Anchor near right edge -> right does not fit, left fits.
      final leftLayout = computeArrowedPopoverLayout(
        anchorRect: const Rect.fromLTWH(440, 88, 44, 44),
        bodySize: smallBody,
        screenSize: shortScreen,
        safeAreaInsets: tightSafe,
        textDirection: TextDirection.ltr,
      );
      expect(leftLayout.arrowDirection, AxisDirection.right);
      expect(leftLayout.outerRect.right, closeTo(440.0, 0.01));
      expect(leftLayout.contentPadding, const EdgeInsets.only(right: 13.0));
    });

    test('resolves leading and trailing arrowEdge in LTR and RTL', () {
      const anchor = Rect.fromLTWH(180, 400, 44, 44);
      final ltrLeading = computeArrowedPopoverLayout(
        anchorRect: anchor,
        bodySize: const Size(140, 120),
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
        preferredEdge: GlassPopoverArrowEdge.leading,
      );
      expect(ltrLeading.arrowDirection, AxisDirection.left);

      final rtlLeading = computeArrowedPopoverLayout(
        anchorRect: anchor,
        bodySize: const Size(140, 120),
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.rtl,
        preferredEdge: GlassPopoverArrowEdge.leading,
      );
      expect(rtlLeading.arrowDirection, AxisDirection.right);

      final rtlTrailing = computeArrowedPopoverLayout(
        anchorRect: anchor,
        bodySize: const Size(140, 120),
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.rtl,
        preferredEdge: GlassPopoverArrowEdge.trailing,
      );
      expect(rtlTrailing.arrowDirection, AxisDirection.left);
    });

    test('clamps popover to safe area and pins arrow inside straight run', () {
      const nearLeftAnchor = Rect.fromLTWH(12, 80, 44, 44);
      final layout = computeArrowedPopoverLayout(
        anchorRect: nearLeftAnchor,
        bodySize: bodySize,
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
        preferredEdge: GlassPopoverArrowEdge.top,
      );

      expect(layout.outerRect.left, closeTo(10.0, 0.01));
      // Straight-run minimum inset = cornerRadius (32) + halfBaseWithFillet (16) = 48.
      expect(layout.arrowCenter, closeTo(48.0, 0.01));
      expect(layout.arrowTipAlignment.x, closeTo((48.0 / 240.0) * 2 - 1, 0.01));
      expect(layout.arrowTipAlignment.y, -1.0);
    });

    test('chooses largest primary-axis span when no side fits completely', () {
      // Anchor below vertical midpoint -> more space above than below.
      final layout = computeArrowedPopoverLayout(
        anchorRect: const Rect.fromLTWH(100, 160, 40, 40),
        bodySize: const Size(200, 260),
        screenSize: const Size(240, 260),
        safeAreaInsets: const EdgeInsets.all(10),
        textDirection: TextDirection.ltr,
      );
      expect(layout.arrowDirection, AxisDirection.down);
      expect(layout.outerRect.top, greaterThanOrEqualTo(10.0));
      expect(layout.outerRect.bottom, lessThanOrEqualTo(250.0));
    });

    test(
        'flips explicit preferredEdge in preferred -> opposite -> cross-axis order '
        'when autoAdjustToScreen is true, and locks strictly when false', () {
      // 1. preferredEdge = bottom (popover above) near top -> flips to up (below).
      const topAnchor = Rect.fromLTWH(161, 80, 80, 44);
      final flippedV = computeArrowedPopoverLayout(
        anchorRect: topAnchor,
        bodySize: bodySize,
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
        preferredEdge: GlassPopoverArrowEdge.bottom,
      );
      expect(flippedV.arrowDirection, AxisDirection.up);
      expect(flippedV.outerRect.top, closeTo(topAnchor.bottom, 0.01));

      // 2. preferredEdge = leading (popover right in LTR) near right edge -> flips to right (popover left).
      const rightAnchor = Rect.fromLTWH(346, 415, 44, 44);
      final flippedH = computeArrowedPopoverLayout(
        anchorRect: rightAnchor,
        bodySize: bodySize,
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
        preferredEdge: GlassPopoverArrowEdge.leading,
      );
      expect(flippedH.arrowDirection, AxisDirection.right);
      expect(flippedH.outerRect.right, closeTo(rightAnchor.left, 0.01));

      // 3. Both preferred (bottom) and opposite (top) blocked vertically -> falls back to cross-axis (left -> popover right).
      final crossFallback = computeArrowedPopoverLayout(
        anchorRect: const Rect.fromLTWH(16, 88, 44, 44),
        bodySize: const Size(180, 140),
        screenSize: const Size(500, 220),
        safeAreaInsets: const EdgeInsets.all(10),
        textDirection: TextDirection.ltr,
        preferredEdge: GlassPopoverArrowEdge.bottom,
      );
      expect(crossFallback.arrowDirection, AxisDirection.left);

      // 4. autoAdjustToScreen: false strictly locks preferredEdge without flipping or clamping.
      final locked = computeArrowedPopoverLayout(
        anchorRect: topAnchor,
        bodySize: bodySize,
        screenSize: screenSize,
        safeAreaInsets: safeInsets,
        textDirection: TextDirection.ltr,
        preferredEdge: GlassPopoverArrowEdge.bottom,
        autoAdjustToScreen: false,
      );
      expect(locked.arrowDirection, AxisDirection.down);
      expect(locked.outerRect.bottom, closeTo(topAnchor.top, 0.01));
    });
  });

  group('LiquidArrowedRoundedSuperellipse', () {
    test(
        'generates single-contour paths within outer bounds in all 4 directions',
        () {
      for (final dir in AxisDirection.values) {
        final isVertical = dir == AxisDirection.up || dir == AxisDirection.down;
        final rect = isVertical
            ? const Rect.fromLTWH(0, 0, 240, 153)
            : const Rect.fromLTWH(0, 0, 253, 140);
        final center = isVertical ? 120.0 : 70.0;
        final shape = LiquidArrowedRoundedSuperellipse(
          borderRadius: 32.0,
          arrowDirection: dir,
          arrowCenter: center,
        );
        final path = shape.getOuterPath(rect);
        final bounds = path.getBounds();

        expect(bounds.left, closeTo(rect.left, 0.25));
        expect(bounds.top, closeTo(rect.top, 0.25));
        expect(bounds.right, closeTo(rect.right, 0.25));
        expect(bounds.bottom, closeTo(rect.bottom, 0.25));

        // Body center and point inside the protruding arrow must be inside path.
        expect(path.contains(shape.bodyRectFor(rect).center), isTrue);
        final arrowInterior = switch (dir) {
          AxisDirection.up => Offset(center, 6.0),
          AxisDirection.down => Offset(center, rect.height - 6.0),
          AxisDirection.left => Offset(6.0, center),
          AxisDirection.right => Offset(rect.width - 6.0, center),
        };
        expect(path.contains(arrowInterior), isTrue);

        // Corner outside the arrow protrusion band must be outside path.
        final exteriorCorner = switch (dir) {
          AxisDirection.up => const Offset(2.0, 2.0),
          AxisDirection.down => Offset(2.0, rect.height - 2.0),
          AxisDirection.left => const Offset(2.0, 2.0),
          AxisDirection.right => Offset(rect.width - 2.0, 2.0),
        };
        expect(path.contains(exteriorCorner), isFalse);
      }
    });

    test('supports copyWith, scale, equality, and hashCode', () {
      const a = LiquidArrowedRoundedSuperellipse(
        borderRadius: 32,
        arrowDirection: AxisDirection.down,
        arrowCenter: 120,
      );
      final b = a.copyWith(arrowCenter: 90);
      expect(a, isNot(equals(b)));
      expect(b.arrowCenter, 90);
      expect(a == a.copyWith(), isTrue);
      expect(a.hashCode, a.copyWith().hashCode);

      final scaled = a.scale(0.5) as LiquidArrowedRoundedSuperellipse;
      expect(scaled.borderRadius, 16);
      expect(scaled.arrowCenter, 60);
      expect(scaled.arrowHeight, closeTo(6.5, 0.01));
    });
  });

  group('GlassPopover(showArrow: true) widget behaviour', () {
    Widget buildTestApp({
      required Widget child,
      Brightness brightness = Brightness.light,
      bool disableAnimations = false,
      bool highContrast = false,
      TextDirection textDirection = TextDirection.ltr,
    }) {
      return Directionality(
        textDirection: textDirection,
        child: CupertinoApp(
          theme: CupertinoThemeData(brightness: brightness),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(402, 874),
              padding: const EdgeInsets.only(top: 62, bottom: 34),
              disableAnimations: disableAnimations,
              highContrast: highContrast,
            ),
            child: GlassTheme(
              data: GlassThemeData(brightness: brightness),
              child: Directionality(
                textDirection: textDirection,
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    test('preserves showArrow: false defaults and switches defaults when true',
        () {
      final morphing = GlassPopover(
        trigger: const Text('Open'),
        contentBuilder: (_, __) => const SizedBox.shrink(),
      );
      expect(morphing.showArrow, isFalse);
      expect(morphing.arrowEdge, isNull);
      expect(morphing.popoverBorderRadius, 24.0);
      expect(morphing.screenPadding, const EdgeInsets.all(12));
      expect(morphing.blurRampDuration, const Duration(milliseconds: 260));

      final arrowed = GlassPopover(
        showArrow: true,
        arrowEdge: GlassPopoverArrowEdge.top,
        trigger: const Text('Open'),
        contentBuilder: (_, __) => const SizedBox.shrink(),
      );
      expect(arrowed.showArrow, isTrue);
      expect(arrowed.arrowEdge, GlassPopoverArrowEdge.top);
      expect(arrowed.popoverBorderRadius, 32.0);
      expect(arrowed.screenPadding, const EdgeInsets.all(10));
      expect(arrowed.blurRampDuration, Duration.zero);

      final customRamp = GlassPopover(
        showArrow: true,
        blurRampDuration: const Duration(milliseconds: 180),
        trigger: const Text('Open'),
        contentBuilder: (_, __) => const SizedBox.shrink(),
      );
      expect(customRamp.blurRampDuration, const Duration(milliseconds: 180));
    });

    testWidgets(
        'opens above trigger with integral arrow shape, keeps trigger visible, and closes on barrier tap / Escape / callback',
        (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var opened = 0;
      var closed = 0;
      final controller = GlassPopoverController();

      await tester.pumpWidget(
        buildTestApp(
          child: Center(
            child: GlassPopover(
              showArrow: true,
              controller: controller,
              popoverWidth: 240,
              popoverHeight: 140,
              onOpen: () => opened++,
              onClose: () => closed++,
              trigger: const SizedBox(
                width: 80,
                height: 44,
                child: Center(child: Text('Anchor')),
              ),
              contentBuilder: (_, close) => Center(
                child: CupertinoButton(
                  onPressed: close,
                  child: const Text('Popover Body'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Anchor'));
      await tester.pumpAndSettle();

      expect(opened, 1);
      expect(controller.isOpen, isTrue);
      expect(find.text('Anchor'), findsOneWidget);
      expect(find.text('Popover Body'), findsOneWidget);

      // Verify LiquidArrowedRoundedSuperellipse is mounted with downward arrow.
      final container = tester.widget<GlassContainer>(
        find.byWidgetPredicate(
          (w) =>
              w is GlassContainer &&
              w.shape is LiquidArrowedRoundedSuperellipse,
        ),
      );
      final shape = container.shape as LiquidArrowedRoundedSuperellipse;
      expect(shape.arrowDirection, AxisDirection.down);
      expect(shape.borderRadius, 32.0);
      expect(container.height, closeTo(153.0, 0.5));

      // Popover sits directly above the trigger.
      final triggerRect = tester.getRect(find.text('Anchor'));
      final popoverRect = tester.getRect(find.byWidget(container));
      expect(popoverRect.bottom, lessThanOrEqualTo(triggerRect.top + 15.0));

      // Close via content callback.
      await tester.tap(find.text('Popover Body'));
      await tester.pumpAndSettle();
      expect(closed, 1);
      expect(controller.isOpen, isFalse);
      expect(find.text('Popover Body'), findsNothing);

      // Re-open via controller and dismiss with Escape key.
      controller.open();
      await tester.pumpAndSettle();
      expect(find.text('Popover Body'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closed, 2);
      expect(find.text('Popover Body'), findsNothing);

      // Re-open and dismiss via barrier tap outside popover.
      controller.toggle();
      await tester.pumpAndSettle();
      expect(find.text('Popover Body'), findsOneWidget);

      await tester.tapAt(const Offset(20, 800));
      await tester.pumpAndSettle();
      expect(closed, 3);
      expect(find.text('Popover Body'), findsNothing);
    });

    testWidgets(
        'renders cleanly across minimal, standard, platformViewBackdrop, dark mode, reduceTransparency, and reduceMotion',
        (tester) async {
      for (final (quality, pvb, dark, reduceMotion, highContrast) in const [
        (GlassQuality.minimal, false, false, false, false),
        (GlassQuality.standard, false, true, false, false),
        (GlassQuality.premium, true, false, false, false),
        (GlassQuality.minimal, false, false, true, true),
      ]) {
        final controller = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            brightness: dark ? Brightness.dark : Brightness.light,
            disableAnimations: reduceMotion,
            highContrast: highContrast,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 100),
                child: GlassPopover(
                  showArrow: true,
                  arrowEdge: GlassPopoverArrowEdge.top,
                  controller: controller,
                  quality: quality,
                  platformViewBackdrop: pvb,
                  popoverWidth: 220,
                  trigger: const SizedBox(
                    width: 60,
                    height: 44,
                    child: Center(child: Text('Trigger')),
                  ),
                  contentBuilder: (_, __) => const SizedBox(
                    height: 100,
                    child: Center(child: Text('Intrinsic Content')),
                  ),
                ),
              ),
            ),
          ),
        );

        controller.open();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.text('Intrinsic Content'), findsOneWidget);

        controller.close();
        await tester.pumpAndSettle();
        expect(find.text('Intrinsic Content'), findsNothing);
      }
    });

    testWidgets('reverses smoothly when reopened mid-close', (tester) async {
      final controller = GlassPopoverController();
      await tester.pumpWidget(
        buildTestApp(
          child: Center(
            child: GlassPopover(
              showArrow: true,
              controller: controller,
              popoverWidth: 240,
              popoverHeight: 120,
              trigger: const Text('Trigger'),
              contentBuilder: (_, __) => const Text('MidCloseBody'),
            ),
          ),
        ),
      );

      controller.open();
      await tester.pumpAndSettle();
      expect(find.text('MidCloseBody'), findsOneWidget);

      controller.close();
      await tester.pump(const Duration(milliseconds: 50));
      controller.open();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
      expect(find.text('MidCloseBody'), findsOneWidget);
    });

    testWidgets(
      'applies calibrated wide Light-mode popover shadow over baseline theme '
      'shadow and respects explicit shadow overrides',
      (tester) async {
        // 1. Default ios27Light theme: upgrades baseline shadow to blurRadius 27.
        final defaultController = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.light,
            child: Center(
              child: GlassPopover(
                showArrow: true,
                controller: defaultController,
                popoverWidth: 240,
                popoverHeight: 140,
                trigger: const Text('Trigger'),
                contentBuilder: (_, __) => const Text('Body'),
              ),
            ),
          ),
        );
        defaultController.open();
        await tester.pumpAndSettle();

        final defaultContainer = tester.widget<GlassContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        expect(defaultContainer.settings?.shadow, isNotNull);
        expect(defaultContainer.settings!.shadow!.single.blurRadius, 27.0);
        expect(
          defaultContainer.settings!.shadow!.single.offset,
          const Offset(0, 8),
        );
        defaultController.close();
        await tester.pumpAndSettle();

        // 2. Explicit custom shadow is preserved unchanged.
        const customShadow = <BoxShadow>[
          BoxShadow(
              color: Color(0x22000000), blurRadius: 6, offset: Offset.zero),
        ];
        final customController = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.light,
            child: Center(
              child: GlassPopover(
                showArrow: true,
                controller: customController,
                popoverWidth: 240,
                popoverHeight: 140,
                settings: const LiquidGlassSettings(shadow: customShadow),
                trigger: const Text('Trigger'),
                contentBuilder: (_, __) => const Text('Body'),
              ),
            ),
          ),
        );
        customController.open();
        await tester.pumpAndSettle();

        final customContainer = tester.widget<GlassContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        expect(customContainer.settings?.shadow, customShadow);
        customController.close();
        await tester.pumpAndSettle();

        // 3. Explicit shadowElevation: 0 opts out of shadow cleanly.
        final optOutController = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            brightness: Brightness.light,
            child: Center(
              child: GlassPopover(
                showArrow: true,
                controller: optOutController,
                popoverWidth: 240,
                popoverHeight: 140,
                settings: const LiquidGlassSettings(shadowElevation: 0),
                trigger: const Text('Trigger'),
                contentBuilder: (_, __) => const Text('Body'),
              ),
            ),
          ),
        );
        optOutController.open();
        await tester.pumpAndSettle();

        final optOutContainer = tester.widget<GlassContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        expect(optOutContainer.settings?.shadow, isNull);
        expect(optOutContainer.settings?.shadowElevation, 0.0);
      },
    );

    testWidgets(
      'preserves integral arrow clip on standard and minimal quality tiers '
      '(toOutlinedBorder regression) and applies calibrated iOS 27 frost + clipExpansion',
      (tester) async {
        // Direct shape contract: toOutlinedBorder() must keep the arrow cutout
        // and getInnerPath() must stay horizontally centred on arrowCenter.
        const shape = LiquidArrowedRoundedSuperellipse(
          borderRadius: 32.0,
          arrowDirection: AxisDirection.up,
          arrowCenter: 120.0,
        );
        const rect = Rect.fromLTWH(0, 0, 240, 153);
        expect(identical(shape.toOutlinedBorder(), shape), isTrue);
        final borderPath = shape.toOutlinedBorder().getOuterPath(rect);
        expect(borderPath.contains(const Offset(120, 4)), isTrue);
        expect(borderPath.contains(const Offset(16, 4)), isFalse);
        expect(borderPath.contains(const Offset(224, 4)), isFalse);

        final innerPath = shape
            .copyWith(side: const BorderSide(width: 2.0))
            .getInnerPath(rect);
        expect(innerPath.contains(const Offset(120, 6)), isTrue);
        expect(innerPath.contains(const Offset(16, 6)), isFalse);

        // Widget tree contract across standard & minimal: ClipPath clips with
        // LiquidArrowedRoundedSuperellipse (never plain RoundedSuperellipseBorder),
        // and default iOS 27 settings get frost=12 + clipExpansion=14.
        for (final quality in const [
          GlassQuality.standard,
          GlassQuality.minimal,
        ]) {
          final controller = GlassPopoverController();
          await tester.pumpWidget(
            buildTestApp(
              brightness: Brightness.light,
              child: Center(
                child: GlassPopover(
                  showArrow: true,
                  arrowEdge: GlassPopoverArrowEdge.top,
                  controller: controller,
                  quality: quality,
                  popoverWidth: 240,
                  popoverHeight: 140,
                  trigger: const Text('Trigger'),
                  contentBuilder: (_, __) => const Text('Body'),
                ),
              ),
            ),
          );
          controller.open();
          await tester.pumpAndSettle();

          final container = tester.widget<GlassContainer>(
            find.byWidgetPredicate(
              (w) =>
                  w is GlassContainer &&
                  w.shape is LiquidArrowedRoundedSuperellipse,
            ),
          );
          expect(container.settings?.frost, 12.0);
          expect(container.clipExpansion, const EdgeInsets.all(14));

          final arrowClips = find.byWidgetPredicate(
            (w) =>
                w is ClipPath &&
                w.clipper is ShapeBorderClipper &&
                (w.clipper! as ShapeBorderClipper).shape
                    is LiquidArrowedRoundedSuperellipse,
          );
          expect(
            arrowClips,
            findsAtLeastNWidgets(1),
            reason: '$quality must clip with LiquidArrowedRoundedSuperellipse',
          );

          controller.close();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      're-anchors open arrowed popover when viewport metrics change',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(402, 874);
        addTearDown(tester.view.reset);

        final controller = GlassPopoverController();
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassTheme(
              data: const GlassThemeData(brightness: Brightness.light),
              child: Align(
                alignment: Alignment.center,
                child: GlassPopover(
                  showArrow: true,
                  controller: controller,
                  popoverWidth: 220,
                  popoverHeight: 120,
                  trigger: const SizedBox(
                    width: 80,
                    height: 44,
                    child: Center(child: Text('Anchor')),
                  ),
                  contentBuilder: (_, __) => const Text('ReanchorBody'),
                ),
              ),
            ),
          ),
        );

        controller.open();
        await tester.pumpAndSettle();

        final beforeRect = tester.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        expect(beforeRect.center.dx, closeTo(201.0, 1.0));

        // Simulate device rotation / split-view resize to landscape.
        tester.view.physicalSize = const Size(874, 402);
        await tester.pump();
        await tester.pumpAndSettle();

        final afterRect = tester.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        expect(afterRect.center.dx, closeTo(437.0, 1.0));
      },
    );

    testWidgets(
      'auto-flips explicit arrowEdge away from screen edge without covering trigger, '
      'and honors strict lock when autoAdjustToScreen is false',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(402, 874);
        addTearDown(tester.view.reset);

        // Trigger pinned near top edge with preferred arrowEdge: bottom (above).
        final flipController = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 76),
                child: GlassPopover(
                  showArrow: true,
                  arrowEdge: GlassPopoverArrowEdge.bottom,
                  controller: flipController,
                  popoverWidth: 240,
                  popoverHeight: 140,
                  trigger: const SizedBox(
                    width: 80,
                    height: 44,
                    child: Center(child: Text('TopAnchor')),
                  ),
                  contentBuilder: (_, __) => const Text('FlippedBody'),
                ),
              ),
            ),
          ),
        );
        flipController.open();
        await tester.pumpAndSettle();

        final flippedContainer = tester.widget<GlassContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        final flippedShape =
            flippedContainer.shape as LiquidArrowedRoundedSuperellipse;
        expect(flippedShape.arrowDirection, AxisDirection.up);
        final triggerRect = tester.getRect(find.text('TopAnchor'));
        final popoverRect = tester.getRect(find.byWidget(flippedContainer));
        expect(popoverRect.top, greaterThanOrEqualTo(triggerRect.bottom - 15));
        flipController.close();
        await tester.pumpAndSettle();

        // With autoAdjustToScreen: false, the explicit arrowEdge is strictly locked.
        final lockController = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 76),
                child: GlassPopover(
                  showArrow: true,
                  arrowEdge: GlassPopoverArrowEdge.bottom,
                  autoAdjustToScreen: false,
                  controller: lockController,
                  popoverWidth: 240,
                  popoverHeight: 140,
                  trigger: const SizedBox(
                    width: 80,
                    height: 44,
                    child: Center(child: Text('TopAnchor')),
                  ),
                  contentBuilder: (_, __) => const Text('LockedBody'),
                ),
              ),
            ),
          ),
        );
        lockController.open();
        await tester.pumpAndSettle();

        final lockedContainer = tester.widget<GlassContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );
        final lockedShape =
            lockedContainer.shape as LiquidArrowedRoundedSuperellipse;
        expect(lockedShape.arrowDirection, AxisDirection.down);
      },
    );

    testWidgets(
      'emits LiquidGlassSelfScaleScope(selfScaled: true) while scaling on open and dismiss, and false at rest',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(402, 874);
        addTearDown(tester.view.reset);

        final controller = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            child: Center(
              child: GlassPopover(
                showArrow: true,
                controller: controller,
                popoverWidth: 240,
                popoverHeight: 140,
                trigger: const SizedBox(
                  width: 80,
                  height: 44,
                  child: Center(child: Text('Anchor')),
                ),
                contentBuilder: (_, __) => const Text('AnimBody'),
              ),
            ),
          ),
        );

        bool readSelfScaled() {
          final containerFinder = find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          );
          final ctx = tester.element(containerFinder);
          return LiquidGlassSelfScaleScope.of(ctx);
        }

        // Open: mid-flight scale < freezeScaleThreshold must set selfScaled=true.
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(readSelfScaled(), isTrue);

        // At rest (scale >= freezeScaleThreshold): selfScaled returns to false.
        await tester.pumpAndSettle();
        expect(readSelfScaled(), isFalse);

        // Dismiss: mid-flight scale-down must immediately set selfScaled=true
        // so RenderLiquidGlassLayer never freezes its shader UVs at full size.
        controller.close();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(readSelfScaled(), isTrue);

        await tester.pumpAndSettle();
        expect(find.text('AnimBody'), findsNothing);
      },
    );

    testWidgets(
      'keeps trigger button State mounted across open and dismiss without remounting',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(402, 874);
        addTearDown(tester.view.reset);

        var initCount = 0;
        final controller = GlassPopoverController();
        await tester.pumpWidget(
          buildTestApp(
            child: Center(
              child: GlassPopover(
                showArrow: true,
                controller: controller,
                popoverWidth: 220,
                popoverHeight: 120,
                triggerBuilder: (_, toggle) => _InitCountingTrigger(
                  onInit: () => initCount++,
                  onTap: toggle,
                ),
                contentBuilder: (_, __) => const Text('PopoverBody'),
              ),
            ),
          ),
        );

        expect(initCount, 1);

        // Open past the 0.8 blocking threshold and settle.
        controller.open();
        await tester.pumpAndSettle();
        expect(find.text('PopoverBody'), findsOneWidget);
        expect(initCount, 1);

        // Close and settle — trigger must stay mounted throughout.
        controller.close();
        await tester.pumpAndSettle();
        expect(find.text('PopoverBody'), findsNothing);
        expect(initCount, 1);
      },
    );
  });
}

class _InitCountingTrigger extends StatefulWidget {
  const _InitCountingTrigger({
    required this.onInit,
    required this.onTap,
  });

  final VoidCallback onInit;
  final VoidCallback onTap;

  @override
  State<_InitCountingTrigger> createState() => _InitCountingTriggerState();
}

class _InitCountingTriggerState extends State<_InitCountingTrigger> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return GlassButton(
      width: 44,
      height: 44,
      useOwnLayer: true,
      icon: const Icon(CupertinoIcons.sparkles),
      onTap: widget.onTap,
    );
  }
}

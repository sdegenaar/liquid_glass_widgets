import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../shared/test_helpers.dart';

void main() {
  group('GlassModalSheet', () {
    testWidgets('renders content and can be instantiated', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                child: const Text('Sheet Content'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sheet Content'), findsOneWidget);
      expect(find.byType(GlassModalSheet), findsOneWidget);
    });

    testWidgets('snaps to full state on focus gained', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                child: const Material(
                  child: Center(
                    child: SizedBox(
                      width: 200,
                      height: 40,
                      child: TextField(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      // We must pump to allow the post-frame callback to snap the sheet to its initial position
      await tester.pumpAndSettle();

      // Verify we are at half (initially)
      expect(controller.currentState, GlassSheetState.half);

      // Tap to gain focus
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      // Verify it snapped to full
      expect(controller.currentState, GlassSheetState.full);
    });

    testWidgets(
        'child State is preserved across half↔full transitions (no GlobalObjectKey)',
        (tester) async {
      // Regression test for: GlobalObjectKey(widget.child) on the internal
      // Focus widget caused Flutter to tear down the child's Element subtree
      // on every sheet expand/collapse, firing dispose+initState each time.
      int initStateCount = 0;

      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                child: _CountingWidget(
                  onInitState: () => initStateCount++,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1 initState on first mount — expected.
      expect(initStateCount, 1);

      // Expand to full — child State must NOT be torn down.
      controller.snapToState(GlassSheetState.full, animate: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(initStateCount, 1,
          reason: 'Child initState must not fire again on sheet expansion');

      // Collapse back to half — still must not rebuild.
      controller.snapToState(GlassSheetState.half, animate: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(initStateCount, 1,
          reason: 'Child initState must not fire again on sheet collapse');
    });

    testWidgets('static show() method displays the sheet', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => GlassModalSheet.show(
                  context: context,
                  builder: (context) => const Text('Modal Content'),
                ),
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();

      expect(find.text('Modal Content'), findsOneWidget);
      final route = ModalRoute.of(tester.element(find.text('Modal Content')))!;
      expect(route.settings.name, isNull);
      expect(route.settings.arguments, isNull);
    });

    for (final useRootNavigator in [false, true]) {
      testWidgets(
          'show() exposes routeSettings with useRootNavigator: $useRootNavigator',
          (tester) async {
        final rootObserver = _SheetRouteObserver();
        final nestedObserver = _SheetRouteObserver();
        final routeSettings = RouteSettings(
          name: '/sheet/details',
          arguments: {'itemId': 42},
        );
        Future<int?>? result;
        RouteSettings? contentSettings;

        await tester.pumpWidget(MaterialApp(
          navigatorObservers: [rootObserver],
          home: Navigator(
            observers: [nestedObserver],
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    result = GlassModalSheet.show<int>(
                      context: context,
                      useRootNavigator: useRootNavigator,
                      routeSettings: routeSettings,
                      builder: (context) {
                        contentSettings = ModalRoute.of(context)!.settings;
                        return const Text('Named Sheet');
                      },
                    );
                  },
                  child: const Text('Show'),
                ),
              ),
            ),
          ),
        ));
        rootObserver.pushedRoutes.clear();
        nestedObserver.pushedRoutes.clear();

        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();

        final selectedObserver =
            useRootNavigator ? rootObserver : nestedObserver;
        final otherObserver = useRootNavigator ? nestedObserver : rootObserver;
        expect(selectedObserver.pushedRoutes, hasLength(1));
        expect(otherObserver.pushedRoutes, isEmpty);
        final route = selectedObserver.pushedRoutes.single;
        expect(route, isA<PopupRoute<int>>());
        expect(route.settings, same(routeSettings));
        expect(contentSettings, same(routeSettings));

        Navigator.of(tester.element(find.text('Named Sheet'))).pop(42);
        await tester.pumpAndSettle();

        expect(await result, 42);
        expect(selectedObserver.poppedRoutes, [route]);
        expect(otherObserver.poppedRoutes, isEmpty);
        expect(find.text('Named Sheet'), findsNothing);
      });
    }

    /// Shows a sheet from a bare page and hands back its route once settled.
    Future<TransitionRoute<void>> showSheet(
      WidgetTester tester, {
      AnimationStyle? sheetAnimationStyle,
      Rect? morphFromRect,
    }) async {
      await tester.pumpWidget(createTestApp(child: const Placeholder()));
      GlassModalSheet.show<void>(
        context: tester.element(find.byType(Placeholder)),
        sheetAnimationStyle: sheetAnimationStyle,
        morphFromRect: morphFromRect,
        builder: (context) => const Text('Modal Content'),
      );
      await tester.pumpAndSettle();
      return ModalRoute.of(tester.element(find.text('Modal Content')))!
          as TransitionRoute<void>;
    }

    const ms300 = Duration(milliseconds: 300);
    const ms500 = Duration(milliseconds: 500);
    const ms600 = Duration(milliseconds: 600);
    const split = AnimationStyle(duration: ms300, reverseDuration: ms600);
    for (final (label, style, forward, reverse) in [
      ('defaults to 500 ms each way', null, ms500, ms500),
      (
        'takes duration both ways',
        const AnimationStyle(duration: ms300),
        ms300,
        ms300
      ),
      ('takes reverseDuration on the way out', split, ms300, ms600),
    ]) {
      testWidgets('show() slide $label', (tester) async {
        final route = await showSheet(tester, sheetAnimationStyle: style);

        expect(route.transitionDuration, forward);
        expect(route.reverseTransitionDuration, reverse);
      });
    }

    testWidgets('show() morph ignores sheetAnimationStyle', (tester) async {
      GlassModalSheet.debugMorphSupportsBlending = true;
      addTearDown(() => GlassModalSheet.debugMorphSupportsBlending = null);

      final route = await showSheet(
        tester,
        sheetAnimationStyle: split,
        morphFromRect: const Rect.fromLTWH(372, 500, 56, 56),
      );

      // MorphSpeed.normal's route duration, both ways.
      const morphDuration = Duration(milliseconds: 380);
      expect(route.transitionDuration, morphDuration);
      expect(route.reverseTransitionDuration, morphDuration);
    });

    for (final isDismissible in [true, false]) {
      testWidgets('show() with isDismissible: $isDismissible on an outside tap',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => GlassModalSheet.show(
                    context: context,
                    isDismissible: isDismissible,
                    builder: (context) => const Text('Modal Content'),
                  ),
                  child: const Text('Show'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(20, 40));
        await tester.pumpAndSettle();

        expect(find.text('Modal Content'),
            isDismissible ? findsNothing : findsOneWidget);
      });
    }

    testWidgets('show() falls back when initialState is not an offered detent',
        (tester) async {
      // A caller can ask to open on a detent the sheet doesn't offer — most
      // easily by leaving initialState at its default while narrowing the
      // set. Opening on a state that isn't in orderedStates leaves the sheet
      // wedged (no rest position resolves), so show() coerces it to one that
      // IS offered rather than trusting the caller.
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => GlassModalSheet.show(
                  context: context,
                  controller: controller,
                  // Asks for full; only medium is on offer.
                  initialState: GlassSheetState.full,
                  detents: const {GlassSheetDetent.medium},
                  builder: (context) => const Text('Modal Content'),
                ),
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();

      expect(find.text('Modal Content'), findsOneWidget);
      expect(controller.currentState, GlassSheetState.half,
          reason: 'full was not offered, so the sheet opens at the medium '
              'detent instead of a state it cannot rest at');
    });

    testWidgets('show() coerces the other direction too', (tester) async {
      // The mirror case: half requested, only large offered.
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => GlassModalSheet.show(
                  context: context,
                  controller: controller,
                  initialState: GlassSheetState.half,
                  detents: const {GlassSheetDetent.large},
                  builder: (context) => const Text('Modal Content'),
                ),
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();

      expect(controller.currentState, GlassSheetState.full);
    });

    testWidgets('respects custom border radius', (tester) async {
      const customRadius = 24.0;
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                topBorderRadius: customRadius,
                child: const SizedBox(height: 100),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final widget =
          tester.widget<GlassModalSheet>(find.byType(GlassModalSheet));
      expect(widget.topBorderRadius, customRadius);
    });

    testWidgets('dragIndicatorWidth defaults to 36 (iOS native)',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                child: const SizedBox(height: 100),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final widget =
          tester.widget<GlassModalSheet>(find.byType(GlassModalSheet));
      expect(widget.dragIndicatorWidth, 36);
    });

    testWidgets('respects custom dragIndicatorWidth', (tester) async {
      const customWidth = 64.0;
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                dragIndicatorWidth: customWidth,
                child: const SizedBox(height: 100),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final widget =
          tester.widget<GlassModalSheet>(find.byType(GlassModalSheet));
      expect(widget.dragIndicatorWidth, customWidth);
    });

    testWidgets(
        'dragIndicatorWidth is rendered — Container inside _GlassDragIndicator '
        'has the specified width', (tester) async {
      const customWidth = 72.0;
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                dragIndicatorWidth: customWidth,
                showDragIndicator: true,
                child: const SizedBox(height: 100),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // _GlassDragIndicator is private — find via runtimeType predicate.
      final indicatorFinder = find.byElementPredicate(
        (e) => e.widget.runtimeType.toString() == '_GlassDragIndicator',
      );
      expect(indicatorFinder, findsOneWidget,
          reason:
              'Drag indicator should be present when showDragIndicator=true');

      // The Container with the exact width must be a descendant of the indicator.
      final containerFinder = find.descendant(
        of: indicatorFinder,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.constraints?.maxWidth == customWidth,
        ),
      );
      expect(containerFinder, findsOneWidget,
          reason:
              'Container inside _GlassDragIndicator should render at dragIndicatorWidth ($customWidth)');
    });

    testWidgets(
        'dragIndicatorWidth defaults render — Container inside _GlassDragIndicator '
        'has default 36 width', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                showDragIndicator: true,
                child: const SizedBox(height: 100),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final indicatorFinder = find.byElementPredicate(
        (e) => e.widget.runtimeType.toString() == '_GlassDragIndicator',
      );
      expect(indicatorFinder, findsOneWidget);

      final containerFinder = find.descendant(
        of: indicatorFinder,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.constraints?.maxWidth == 36.0,
        ),
      );
      expect(containerFinder, findsOneWidget,
          reason:
              'Default Container width inside _GlassDragIndicator should be 36');
    });

    testWidgets('GlassInteractionSilence can be used in content',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                suppressInteractionOnChildren: true,
                child: GlassInteractionSilence(
                  child: ElevatedButton(
                    onPressed: () {},
                    child: const Text('Silent Button'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GlassInteractionSilence), findsOneWidget);
      expect(find.text('Silent Button'), findsOneWidget);
    });

    testWidgets('respects fillThreshold and expandedColor', (tester) async {
      const testColor = Colors.red;
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                fillThreshold: 0.5,
                expandedColor: testColor,
                child: const SizedBox(height: 100),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final widget =
          tester.widget<GlassModalSheet>(find.byType(GlassModalSheet));
      expect(widget.fillThreshold, 0.5);
      expect(widget.expandedColor, testColor);
    });

    testWidgets('can be dragged between states', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                detents: const {
                  GlassSheetDetent.small,
                  GlassSheetDetent.medium,
                  GlassSheetDetent.large
                },
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.half);

      // Fling up to full
      await tester.flingFrom(
          const Offset(400, 450), const Offset(0, -500), 2000);
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.full);

      // Fling down to peek
      await tester.flingFrom(
          const Offset(400, 100), const Offset(0, 600), 2000);
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.peek);
    });

    testWidgets('only allows scrolling when in full state', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                child: ListView.builder(
                  itemCount: 100,
                  itemBuilder: (context, i) => ListTile(
                    title: Text('Item $i'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.half);

      // In half state, an upward drag on the sheet content should move the
      // SHEET (upward toward full), not scroll the list content.
      final halfValue = controller.value;

      // Fling up — should snap sheet to full, not scroll list.
      await tester.flingFrom(
          const Offset(400, 450), const Offset(0, -400), 1500);
      await tester.pumpAndSettle();

      expect(controller.currentState, GlassSheetState.full,
          reason:
              'Upward drag in half state should expand the sheet, not scroll content');

      // Now in full state, expand is stable — the sheet remains full.
      expect(controller.value, greaterThan(halfValue));

      // Fling downward from full — sheet should collapse back to half/peek.
      await tester.flingFrom(
          const Offset(400, 100), const Offset(0, 400), 1500);
      await tester.pumpAndSettle();

      expect(controller.currentState, isNot(GlassSheetState.full),
          reason:
              'Downward drag in full state header area should collapse the sheet');
    });

    testWidgets('shows top fade ShaderMask when enabled and expanded',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                initialState: GlassSheetState.full,
                enableTopFade: true,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ShaderMask is used for top fade
      expect(find.byType(ShaderMask), findsOneWidget);
    });

    testWidgets('persistent mode prevents hidden state', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.peek,
                mode: GlassSheetMode.persistent,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Try to snap to hidden
      controller.snapToState(GlassSheetState.hidden);
      await tester.pumpAndSettle();

      // Should have snapped back to peek instead of hidden
      expect(controller.currentState, GlassSheetState.peek);
    });
    testWidgets('respects instant transition mode', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                fillTransition: GlassFillTransition.instant,
                fillThreshold: 0.5,
                expandedColor: Colors.blue,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // At half (0.45), colorOpacity is ~0 — fill present but transparent.
      BoxDecoration getFillDecoration() => tester
          .widget<DecoratedBox>(find.byKey(const Key('glass_modal_sheet_fill')))
          .decoration as BoxDecoration;
      expect(getFillDecoration().color?.a ?? 0, lessThan(0.05));

      // Move slightly above half but still below fill threshold
      controller.value = 0.60;
      await tester.pump();
      expect(getFillDecoration().color?.a ?? 0, lessThan(0.05));

      // Move above fill threshold (tProgress = (0.7 - 0.45) / 0.4 = 0.625)
      controller.value = 0.7;
      await tester.pump();

      // In instant mode the fill should now have the expandedColor with opacity > 0
      final fillDecoration = getFillDecoration();
      expect(fillDecoration.color?.a, greaterThan(0.0));
      expect(
        fillDecoration.color?.withValues(alpha: 1.0),
        Colors.blue.withValues(alpha: 1.0),
      );
    });

    testWidgets('switches to expandedDarkColor on a brightness switch',
        (tester) async {
      final controller = GlassModalSheetController();

      Widget sheet(Brightness brightness) => createTestApp(
            child: GlassTheme(
              data: GlassThemeData(brightness: brightness),
              child: Stack(
                children: [
                  GlassModalSheet(
                    controller: controller,
                    initialState: GlassSheetState.half,
                    fillTransition: GlassFillTransition.instant,
                    fillThreshold: 0.5,
                    expandedColor: Colors.white,
                    expandedDarkColor: Colors.black,
                    child: const SizedBox.expand(),
                  ),
                ],
              ),
            ),
          );

      Color? fillColor() => (tester
              .widget<DecoratedBox>(
                  find.byKey(const Key('glass_modal_sheet_fill')))
              .decoration as BoxDecoration)
          .color
          ?.withValues(alpha: 1.0);

      await tester.pumpWidget(sheet(Brightness.light));
      await tester.pumpAndSettle();
      controller.value = 0.7;
      await tester.pump();
      expect(fillColor(), Colors.white.withValues(alpha: 1.0));

      await tester.pumpWidget(sheet(Brightness.dark));
      await tester.pump();
      expect(fillColor(), Colors.black.withValues(alpha: 1.0));
    });

    testWidgets('snaps to the nearest state correctly', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                detents: const {
                  GlassSheetDetent.small,
                  GlassSheetDetent.medium,
                  GlassSheetDetent.large
                },
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Midpoint between half (0.45) and full (0.85) is 0.65.
      // Move to 0.7 (closer to full).
      controller.value = 0.7;
      await tester.pump();
      expect(controller.currentState, GlassSheetState.full);

      // Move to 0.6 (closer to half).
      controller.value = 0.6;
      await tester.pump();
      expect(controller.currentState, GlassSheetState.half);

      // Midpoint between peek (90px) and half (0.45).
      // On 800px height, 90px is ~0.11. Mid is (0.11 + 0.45)/2 = 0.28.
      controller.value = 0.2; // closer to peek
      await tester.pump();
      expect(controller.currentState, GlassSheetState.peek);
    });

    testWidgets('respects state-specific glass settings', (tester) async {
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                halfSettings: const LiquidGlassSettings(blur: 50.0),
                fullSettings: const LiquidGlassSettings(
                    blur: 0.0, glassColor: Colors.red),
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In half state, colorOpacity is ~0 — fill present but transparent.
      BoxDecoration getFillDecoration() => tester
          .widget<DecoratedBox>(find.byKey(const Key('glass_modal_sheet_fill')))
          .decoration as BoxDecoration;
      expect(getFillDecoration().color?.a ?? 0, lessThan(0.05));

      // Expand to full (blur=0 => solid color fill should appear)
      controller.snapToState(GlassSheetState.full, animate: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // In full state, blur is 0 so colorOpacity > 0 and the fill is visible.
      final fillDecoration = getFillDecoration();
      expect(
        fillDecoration.color?.withValues(alpha: 1.0),
        Colors.red.withValues(alpha: 1.0),
      );
      expect(fillDecoration.color?.a, greaterThan(0.9));
    });

    testWidgets('works correctly with all effects disabled (minimal mode)',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                enableInteractionGlow: false,
                enableSaturationGlow: false,
                showDragIndicator: false,
                enableTopFade: false,
                child: const Text('Minimal Content'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Minimal Content'), findsOneWidget);
      // Verify drag indicator is NOT there
      expect(find.bySemanticsLabel('Drag handle'), findsNothing);
    });

    testWidgets('drag indicator Semantics.onTap dismisses the sheet',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  GlassModalSheet.show(
                    context: context,
                    builder: (context) => const Text('Sheet Content'),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Sheet Content'), findsOneWidget);

      final handle = find.bySemanticsLabel('Drag handle');
      expect(handle, findsOneWidget);

      // ignore: deprecated_member_use
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        tester.getSemantics(handle).id,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();

      expect(find.text('Sheet Content'), findsNothing);
      semantics.dispose();
    });

    testWidgets('respects custom dragIndicatorColor', (tester) async {
      const customColor = Color(0xFFFF0000);
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                dragIndicatorColor: customColor,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final containerFinder = find.descendant(
        of: find.bySemanticsLabel('Drag handle'),
        matching: find.byType(Container),
      );

      expect(containerFinder, findsOneWidget);
      final container = tester.widget<Container>(containerFinder);
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, customColor);
    });

    testWidgets('handles extreme radii correctly', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                topBorderRadius: 1000.0, // Over-radius
                bottomBorderRadius: 0.0, // Zero radius
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final layout = find.byType(DecoratedBox);
      // If it renders without crashing, we are good.
      expect(layout, findsAtLeast(1));
    });

    testWidgets('prevents size order inversion (foolproof sizes)',
        (tester) async {
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                peekSize: 300, // Very large peek
                halfSize: 100, // Small half (should be clamped to >= peek)
                initialState: GlassSheetState.half,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Half should be at least as high as peek due to internal clamping in SheetGeometry
      // We can check the controller value or internal position if we had access,
      // but here we just ensure it doesn't crash and stays functional.
      expect(controller.currentState, GlassSheetState.half);

      // Try to snap to peek
      controller.snapToState(GlassSheetState.peek);
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.peek);
    });

    testWidgets(
        'handles keyboard appearance without overflow (viewInsets stress)',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                initialState: GlassSheetState.full,
                child: Column(
                  children: [
                    const Text('Top item'),
                    const Spacer(),
                    Container(
                      height: 100,
                      color: Colors.blue,
                      child: const TextField(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Simulate keyboard popping up (300px height)
      tester.view.viewInsets = FakeViewPadding(bottom: 300);
      await tester.pump();

      // If there was an overflow, the test would fail automatically here.
      expect(find.text('Top item'), findsOneWidget);

      // Reset
      tester.view.resetViewInsets();
    });

    testWidgets('handles huge content with scrolling (stress height)',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                initialState: GlassSheetState.half,
                child: SingleChildScrollView(
                  child: Column(
                    children: List.generate(200, (i) => Text('Stress line $i')),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stress line 0'), findsOneWidget);
      expect(find.byType(GlassModalSheet), findsOneWidget);
    });

    testWidgets('respects top fade settings', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                initialState: GlassSheetState.full,
                enableTopFade: true,
                topFadeHeight: 123.0,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find the ShaderMask that implements the top fade
      final shaderMask = find.byType(ShaderMask);
      expect(shaderMask, findsOneWidget);

      // We can't easily check the height of the shader itself without deep inspection,
      // but we ensure it renders without error.
    });

    testWidgets('respects maintainContentGlass in full state', (tester) async {
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.full,
                maintainContentGlass: true,
                fullStateContentSettings: const LiquidGlassSettings(blur: 25.0),
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // We expect at least two AdaptiveGlass/LiquidGlass widgets:
      // one for the sheet background and one for the content glass.
      final glassWidgets = find.byWidgetPredicate((w) =>
          w.runtimeType.toString().contains('Glass') &&
          (w.runtimeType.toString().contains('Adaptive') ||
              w.runtimeType.toString().contains('Liquid')));

      expect(glassWidgets, findsAtLeast(2));
    });

    testWidgets(
        'applies resistance when dragging beyond boundaries (top & bottom)',
        (tester) async {
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.full,
                mode: GlassSheetMode.persistent,
                fullSize: 1.0,
                resistance: 0.5,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Test TOP resistance (drag UP from 1.0)
      expect(controller.value, 1.0);

      final gestureTop = await tester.startGesture(const Offset(400, 10));
      await gestureTop.moveBy(const Offset(0, -200));
      await tester.pump();

      // Screen height 600, drag 200px up.
      // Fraction 200/600 = 0.333...
      // Resisted: 0.333... * 0.5 = 0.1666...
      // Expected: 1.1666...
      expect(controller.value, closeTo(1.1666, 0.01));

      await gestureTop.up();
      await tester.pumpAndSettle(); // Snap back
      expect(controller.value, 1.0);

      // 2. Test BOTTOM resistance (drag DOWN from peek)
      controller.snapToState(GlassSheetState.peek, animate: false);
      await tester.pumpAndSettle();
      final peekValue = controller.value;

      // Drag the handle (indicator).
      final handleFinder = find.byElementPredicate(
          (e) => e.widget.runtimeType.toString() == '_GlassDragIndicator');
      final gestureBottom =
          await tester.startGesture(tester.getCenter(handleFinder));
      await gestureBottom.moveBy(const Offset(0, 300)); // Drag way down
      await tester.pump();

      // Expected: boundary 0.15 - (0.5 overflow * 0.5) = -0.1
      expect(controller.value, closeTo(-0.1, 0.01));

      await gestureBottom.up();
      await tester.pumpAndSettle(); // Snap back
      expect(controller.value, peekValue);
    });

    testWidgets('disables interaction glow and pulse in full state',
        (tester) async {
      final controller = GlassModalSheetController();
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.full,
                enableInteractionGlow: true,
                enableSaturationGlow: true,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find GlassGlow widget
      final glassGlowFinder = find.byType(GlassGlow);
      expect(glassGlowFinder, findsOneWidget);

      final glassGlow = tester.widget<GlassGlow>(glassGlowFinder);

      // In full state (expandProgress = 1.0 > 0.9), glowColor should be transparent
      // and pulse should be 0.0.
      expect(glassGlow.glowColor, Colors.transparent);
      expect(glassGlow.pulse, 0.0);

      // Now snap back to half and verify they are enabled
      controller.snapToState(GlassSheetState.half, animate: false);
      await tester.pump();

      final glassGlowHalf = tester.widget<GlassGlow>(glassGlowFinder);
      expect(glassGlowHalf.glowColor, isNot(Colors.transparent));
      // In half state, _saturationAnimation might still be 0.0 initially,
      // but it's *wired* to the animation.
      // Actually, since we didn't trigger any pointer events, it's 0.0.
      // But the *conditional* should be true.
    });
  });

  // ─────────────────────────────────────────────────────────────────────────────
  // GlassModalSheetScaffold
  // ─────────────────────────────────────────────────────────────────────────────

  group('GlassModalSheetScaffold', () {
    testWidgets('renders background and sheet content', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            body: const Text('Background'),
            sheet: const Text('Sheet Child'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Background'), findsOneWidget);
      expect(find.text('Sheet Child'), findsOneWidget);
      expect(find.byType(GlassModalSheetScaffold), findsOneWidget);
    });

    testWidgets('respects initialState parameter', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            controller: controller,
            initialState: GlassSheetState.full,
            body: const SizedBox.expand(),
            sheet: const Text('Full Sheet'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.currentState, GlassSheetState.full);
    });

    testWidgets('snaps between states via controller', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            controller: controller,
            initialState: GlassSheetState.peek,
            body: const SizedBox.expand(),
            sheet: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.peek);

      controller.snapToState(GlassSheetState.half);
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.half);

      controller.snapToState(GlassSheetState.full);
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.full);
    });

    for (final barrierDismissible in [true, false]) {
      testWidgets(
          'barrierDismissible: $barrierDismissible on a tap on the body',
          (tester) async {
        final controller = GlassModalSheetController();

        await tester.pumpWidget(
          createTestApp(
            child: GlassModalSheetScaffold(
              controller: controller,
              initialState: GlassSheetState.half,
              barrierDismissible: barrierDismissible,
              body: const SizedBox.expand(),
              sheet: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(20, 40));
        await tester.pumpAndSettle();

        expect(controller.currentState,
            barrierDismissible ? GlassSheetState.hidden : GlassSheetState.half);
      });
    }

    testWidgets('onStateChanged fires when state changes', (tester) async {
      final controller = GlassModalSheetController();
      final states = <GlassSheetState>[];

      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            controller: controller,
            initialState: GlassSheetState.half,
            onStateChanged: states.add,
            body: const SizedBox.expand(),
            sheet: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.snapToState(GlassSheetState.full);
      await tester.pumpAndSettle();

      expect(states, contains(GlassSheetState.full));
    });

    testWidgets(
      'onStateChanged fires after slow drag past snap threshold',
      (tester) async {
        // Regression: a slow drag whose path crosses a snap threshold
        // mid-gesture used to silently mutate `_currentState` to the
        // resolved target via `_applyDrag`. By the time the user released,
        // `_snapToState` found `_currentState == target` and skipped the
        // side-effects branch (haptics, onStateChanged, scroll-to-top).
        final controller = GlassModalSheetController();
        final states = <GlassSheetState>[];

        await tester.pumpWidget(
          createTestApp(
            child: GlassModalSheetScaffold(
              controller: controller,
              initialState: GlassSheetState.full,
              onStateChanged: states.add,
              body: const SizedBox.expand(),
              sheet: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Slow drag from inside the sheet down through the half-state
        // position. Multiple small moveBy calls with pumps between them
        // simulate a finger that lingers — enough frames for _applyDrag
        // to resolve and commit the intermediate snap target.
        final start = tester.getCenter(find.byType(GlassModalSheetScaffold));
        final gesture = await tester.startGesture(start);
        for (var i = 0; i < 20; i++) {
          await gesture.moveBy(const Offset(0, 15));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pumpAndSettle();

        // The final transition to half MUST be reported regardless of
        // how many times _applyDrag updated _currentState mid-gesture.
        expect(states, contains(GlassSheetState.half),
            reason: 'onStateChanged was not fired for the slow-drag-to-half '
                'transition — _snapToState skipped its side-effects branch '
                'because _applyDrag had already updated _currentState to '
                'the resolved target mid-drag.');
      },
    );

    testWidgets('persistent mode prevents dismissal below peek',
        (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            controller: controller,
            initialState: GlassSheetState.peek,
            mode: GlassSheetMode.persistent,
            body: const SizedBox.expand(),
            sheet: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.snapToState(GlassSheetState.hidden);
      await tester.pumpAndSettle();

      // Persistent mode clamps at peek
      expect(controller.currentState, GlassSheetState.peek);
    });

    testWidgets('renders without crashing with custom glass settings',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            initialState: GlassSheetState.half,
            settings: const LiquidGlassSettings(blur: 20),
            halfSettings: const LiquidGlassSettings(blur: 30),
            fullSettings: const LiquidGlassSettings(blur: 0),
            body: const SizedBox.expand(),
            sheet: const Text('Custom Glass Scaffold'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Custom Glass Scaffold'), findsOneWidget);
    });

    testWidgets('respects horizontalMargin and bottomMargin', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            horizontalMargin: 24,
            bottomMargin: 16,
            body: const SizedBox.expand(),
            sheet: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final widget = tester.widget<GlassModalSheetScaffold>(
          find.byType(GlassModalSheetScaffold));
      expect(widget.horizontalMargin, 24);
      expect(widget.bottomMargin, 16);
    });

    testWidgets('can expand to full via fling from peek', (tester) async {
      final controller = GlassModalSheetController();

      await tester.pumpWidget(
        createTestApp(
          child: GlassModalSheetScaffold(
            controller: controller,
            initialState: GlassSheetState.peek,
            body: const SizedBox.expand(),
            sheet: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.currentState, GlassSheetState.peek);

      // Programmatically expand — same path as a successful fling snap.
      controller.snapToState(GlassSheetState.full);
      await tester.pumpAndSettle();

      expect(controller.currentState, GlassSheetState.full);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────────
  // GlassInteractionSilence
  // ─────────────────────────────────────────────────────────────────────────────

  group('GlassInteractionSilence', () {
    testWidgets('renders its child correctly', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassInteractionSilence(
            child: const Text('Silent Child'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Silent Child'), findsOneWidget);
      expect(find.byType(GlassInteractionSilence), findsOneWidget);
    });

    testWidgets('dispatches notification on pointer down', (tester) async {
      // GlassInteractionSilence's contract is to bubble an InteractionNotification
      // upward when a pointer-down occurs. We verify this by catching the
      // notification in a parent NotificationListener.
      var notified = false;

      await tester.pumpWidget(
        createTestApp(
          child: Center(
            child: NotificationListener<Notification>(
              onNotification: (n) {
                // InteractionNotification is internal; we accept any Notification.
                notified = true;
                return true;
              },
              child: GlassInteractionSilence(
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final centre = tester.getCenter(find.byType(GlassInteractionSilence));
      await tester.tapAt(centre);
      await tester.pump();

      expect(notified, isTrue,
          reason:
              'GlassInteractionSilence should dispatch a notification on tap');
    });

    testWidgets(
        'inside GlassSheet with suppressInteractionOnChildren: renders and is present',
        (tester) async {
      // Behavioral: confirm GlassInteractionSilence is wired up inside the sheet
      // widget tree when suppressInteractionOnChildren is true. The actual
      // hit-test guarantee is exercised in the standalone tap test above.
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                suppressInteractionOnChildren: true,
                initialState: GlassSheetState.half,
                child: GlassInteractionSilence(
                  child: const SizedBox(width: 200, height: 60),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GlassInteractionSilence), findsOneWidget);
    });

    testWidgets('nested GlassInteractionSilence does not throw',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassInteractionSilence(
            child: GlassInteractionSilence(
              child: const Text('Nested Silence'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nested Silence'), findsOneWidget);
    });

    testWidgets(
        'multiple silenced children each dispatch independent notifications',
        (tester) async {
      var notifyCount = 0;

      await tester.pumpWidget(
        createTestApp(
          child: Center(
            child: NotificationListener<Notification>(
              onNotification: (_) {
                notifyCount++;
                return true;
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassInteractionSilence(
                    child: const SizedBox(
                        key: Key('silA'), width: 200, height: 50),
                  ),
                  GlassInteractionSilence(
                    child: const SizedBox(
                        key: Key('silB'), width: 200, height: 50),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(tester.getCenter(find.byKey(const Key('silA'))));
      await tester.pump();
      expect(notifyCount, 1,
          reason: 'First silence tap should produce exactly one notification');

      await tester.tapAt(tester.getCenter(find.byKey(const Key('silB'))));
      await tester.pump();
      expect(notifyCount, 2,
          reason: 'Second silence tap should produce a second notification');
    });

    testWidgets(
        'solid halfSettings/fullSettings opacity branches and classic saturation glow',
        (tester) async {
      final controller = GlassModalSheetController();

      // 1. enablePeek: false with solid halfSettings at pos <= halfPos (L691)
      //    and solid halfSettings -> glass fullSettings at pos > halfPos (L719)
      await tester.pumpWidget(
        createTestApp(
          child: GlassTheme(
            data: const GlassThemeData.classic(),
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  mode: GlassSheetMode.dismissible,
                  initialState: GlassSheetState.half,
                  enableSaturationGlow: true,
                  halfSettings: const LiquidGlassSettings(blur: 0, frost: 0),
                  fullSettings: const LiquidGlassSettings(blur: 12),
                  child: const SizedBox.expand(),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.value = 0.2;
      await tester.pump();

      controller.value = 0.7;
      await tester.pump();

      // Trigger pointer down on sheet under GlassStyle.classic to exercise L756-760
      final sheetCenter = tester.getCenter(find.byType(GlassModalSheet));
      final gesture = await tester.startGesture(sheetCenter);
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();

      // 2. solid halfSettings -> solid fullSettings at pos > halfPos (L721)
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                controller: controller,
                initialState: GlassSheetState.half,
                halfSettings: const LiquidGlassSettings(blur: 0, frost: 0),
                fullSettings: const LiquidGlassSettings(blur: 0, frost: 0),
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.value = 0.7;
      await tester.pump();
    });

    testWidgets(
        'pointer move and up after GlassModalSheet is removed do not throw',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                initialState: GlassSheetState.half,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(400, 450));
      await tester.pump();

      await tester.pumpWidget(createTestApp(child: const SizedBox.shrink()));
      expect(find.byType(GlassModalSheet), findsNothing);

      await gesture.moveBy(const Offset(0, -20));
      await gesture.up();
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'pointer cancel after GlassModalSheet is removed does not throw',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: Stack(
            children: [
              GlassModalSheet(
                initialState: GlassSheetState.half,
                child: const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(400, 450));
      await tester.pump();

      await tester.pumpWidget(createTestApp(child: const SizedBox.shrink()));
      expect(find.byType(GlassModalSheet), findsNothing);

      await gesture.cancel();
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '#543 clips sheet content and nested GlassAppBar blur to matching '
      'ClipRSuperellipse contour without remounting child state across detents',
      (tester) async {
        final controller = GlassModalSheetController();
        int initCount = 0;

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.half,
                  topBorderRadius: 38,
                  bottomBorderRadius: 24,
                  fullTopBorderRadius: 20,
                  fullBottomBorderRadius: 0,
                  child: Column(
                    children: [
                      const GlassAppBar(
                        title: Text('Sheet Bar'),
                        surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
                        automaticSurfaceVisibility: false,
                      ),
                      Expanded(
                        child: _CountingWidget(onInitState: () => initCount++),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(initCount, 1);

        // Find the ClipRSuperellipse directly enclosing the sheet's fill and
        // GlassAppBar content.
        final clipFinder = find.ancestor(
          of: find.byType(GlassAppBar),
          matching: find.byType(ClipRSuperellipse),
        );
        expect(clipFinder, findsOneWidget);

        final halfClip = tester.widget<ClipRSuperellipse>(clipFinder);
        expect(halfClip.clipBehavior, Clip.antiAlias);
        final halfRadii = halfClip.borderRadius as BorderRadius;
        expect(halfRadii.topLeft.x, closeTo(38.0, 0.5));
        expect(halfRadii.topRight.x, closeTo(38.0, 0.5));
        expect(halfRadii.bottomLeft.x, closeTo(24.0, 0.5));

        // Expand to full detent: clip radii update smoothly without tearing
        // down child State.
        controller.snapToState(GlassSheetState.full, animate: false);
        await tester.pumpAndSettle();

        expect(initCount, 1);
        final fullClip = tester.widget<ClipRSuperellipse>(clipFinder);
        final fullRadii = fullClip.borderRadius as BorderRadius;
        expect(fullRadii.topLeft.x, closeTo(20.0, 0.5));
        expect(fullRadii.topRight.x, closeTo(20.0, 0.5));
        expect(fullRadii.bottomLeft.x, closeTo(0.0, 0.5));
      },
    );

    testWidgets(
      '#543 clips GlassModalSheet.show content with ClipRSuperellipse in '
      'solid mode too',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    GlassModalSheet.show<void>(
                      context: context,
                      topBorderRadius: 38,
                      surfaceStyle: GlassSurfaceStyle.solid,
                      builder: (context) => const GlassAppBar(
                        title: Text('Solid Sheet'),
                        surfaceStyle: GlassAppBarSurfaceStyle.fullBlur,
                        automaticSurfaceVisibility: false,
                      ),
                    );
                  },
                  child: const Text('Open Solid'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Solid'));
        await tester.pumpAndSettle();

        final clipFinder = find.ancestor(
          of: find.byType(GlassAppBar),
          matching: find.byType(ClipRSuperellipse),
        );
        expect(clipFinder, findsOneWidget);
        final clip = tester.widget<ClipRSuperellipse>(clipFinder);
        expect(clip.clipBehavior, Clip.antiAlias);
        expect(
            (clip.borderRadius as BorderRadius).topLeft.x, closeTo(38.0, 0.5));
      },
    );

    testWidgets(
      '#543 uses ClipRRect instead of ClipRSuperellipse when '
      'platformViewBackdrop is true',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  initialState: GlassSheetState.half,
                  topBorderRadius: 38,
                  platformViewBackdrop: true,
                  child: const GlassAppBar(title: Text('Over Map')),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.ancestor(
            of: find.byType(GlassAppBar),
            matching: find.byType(ClipRSuperellipse),
          ),
          findsNothing,
        );
        final rrectFinder = find.ancestor(
          of: find.byType(GlassAppBar),
          matching: find.byType(ClipRRect),
        );
        expect(rrectFinder, findsWidgets);
        final innerClip = tester.widget<ClipRRect>(rrectFinder.first);
        expect(innerClip.clipBehavior, Clip.antiAlias);
        expect(
          (innerClip.borderRadius as BorderRadius).topLeft.x,
          closeTo(38.0, 0.5),
        );
      },
    );

    testWidgets(
      'non-fitted sheet snaps back to settled detent on pointer cancel mid-drag '
      'and allows subsequent upward drag',
      (tester) async {
        final controller = GlassModalSheetController();
        final reportedStates = <GlassSheetState>[];

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  detents: const {
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  },
                  initialState: GlassSheetState.half,
                  halfSize: 0.5,
                  fullSize: 0.9,
                  onStateChanged: reportedStates.add,
                  child: const SizedBox.expand(),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.half);
        expect(controller.value, closeTo(0.5, 0.02));

        // Drag upward past the snap threshold into mid-air, then cancel the
        // pointer before release.
        final gesture = await tester.startGesture(const Offset(400, 450));
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(0, -30));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(controller.value, greaterThan(0.65));

        await gesture.cancel();
        await tester.pumpAndSettle();

        // Must spring back to the settled `half` detent — never stay frozen
        // mid-air or dismiss on cancel.
        expect(controller.currentState, GlassSheetState.half);
        expect(controller.value, closeTo(0.5, 0.02));
        expect(reportedStates, isEmpty);

        // Subsequent upward drag must still expand cleanly to `full` (proving
        // `_currentState` was not left desynced from `_settledState`).
        final expand = await tester.startGesture(const Offset(400, 450));
        await tester.pump();
        for (var i = 0; i < 8; i++) {
          await expand.moveBy(const Offset(0, -30));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await expand.up();
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.full);
        expect(controller.value, closeTo(0.9, 0.02));
      },
    );

    testWidgets(
      'GlassModalSheet.show hides only its own route when a child route covers it',
      (tester) async {
        final controller = GlassModalSheetController();
        late BuildContext sheetContext;
        late BuildContext coveringContext;
        late Future<String?> sheetFuture;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    sheetFuture = GlassModalSheet.show<String>(
                      context: context,
                      controller: controller,
                      builder: (ctx) {
                        sheetContext = ctx;
                        return const Center(child: Text('Sheet Content'));
                      },
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();
        expect(find.text('Sheet Content'), findsOneWidget);

        // Push another route on top of the modal sheet route.
        Navigator.of(sheetContext).push<void>(
          MaterialPageRoute<void>(
            builder: (ctx) {
              coveringContext = ctx;
              return const Scaffold(
                body: Center(child: Text('Covering Child Route')),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Covering Child Route'), findsOneWidget);

        // Dismissing the sheet programmatically must remove ONLY the sheet
        // route, completing its Future with null while leaving the covering
        // child route visible and intact.
        controller.snapToState(GlassSheetState.hidden);
        await tester.pumpAndSettle();

        expect(await sheetFuture, isNull);
        expect(find.text('Covering Child Route'), findsOneWidget);
        expect(find.byType(GlassModalSheet), findsNothing);

        // Popping the covering child route afterwards must cleanly return to
        // the root route with no Navigator assertion or exception.
        Navigator.of(coveringContext).pop();
        await tester.pumpAndSettle();
        expect(find.text('Open Sheet'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'non-dragging child tap cancel after controller.jumpTo leaves sheet in place',
      (tester) async {
        final controller = GlassModalSheetController();

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  mode: GlassSheetMode.dismissible,
                  detents: const {
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  },
                  initialState: GlassSheetState.full,
                  halfSize: 0.5,
                  fullSize: 0.9,
                  child: Center(
                    child: ElevatedButton(
                      key: const ValueKey('sheet-child-btn'),
                      onPressed: () {},
                      child: const Text('Child Action'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.currentState, GlassSheetState.full);

        // Reposition programmatically via controller.value (jumpTo) without
        // changing settled state.
        controller.value = 0.5;
        await tester.pump();
        expect(controller.value, closeTo(0.5, 0.01));

        // Tap down on child button (outside handle zone) and cancel without
        // dragging: must neither snap back to full nor dismiss.
        final btnCenter =
            tester.getCenter(find.byKey(const ValueKey('sheet-child-btn')));
        final tap = await tester.startGesture(btnCenter);
        await tester.pump();
        await tap.cancel();
        await tester.pumpAndSettle();

        expect(controller.value, closeTo(0.5, 0.02));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'multi-touch cancel on pointer 2 does not yank pointer 1 active drag',
      (tester) async {
        final controller = GlassModalSheetController();

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  detents: const {
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  },
                  initialState: GlassSheetState.half,
                  halfSize: 0.5,
                  fullSize: 0.9,
                  child: const SizedBox.expand(),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.value, closeTo(0.5, 0.02));

        // Pointer 1 drags upward into mid-air.
        final p1 =
            await tester.startGesture(const Offset(400, 450), pointer: 1);
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await p1.moveBy(const Offset(0, -30));
          await tester.pump(const Duration(milliseconds: 16));
        }
        final valueBeforePalm = controller.value;
        expect(valueBeforePalm, greaterThan(0.65));

        // Pointer 2 touches down and cancels (palm rejection).
        final p2 =
            await tester.startGesture(const Offset(250, 450), pointer: 2);
        await tester.pump();
        await p2.cancel();
        await tester.pump(const Duration(milliseconds: 50));

        // Pointer 1's drag must remain undisturbed.
        expect(controller.value, closeTo(valueBeforePalm, 0.02));

        // Pointer 1 finishes the upward drag cleanly to full.
        await p1.moveBy(const Offset(0, -40));
        await tester.pump(const Duration(milliseconds: 16));
        await p1.up();
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.full);
        expect(controller.value, closeTo(0.9, 0.02));
      },
    );

    testWidgets(
      'fitted sheet pointer cancel mid-drag snaps back cleanly without dismissing',
      (tester) async {
        final controller = GlassModalSheetController();
        final reportedStates = <GlassSheetState>[];

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  mode: GlassSheetMode.dismissible,
                  detents: const {GlassSheetDetent.fitted},
                  initialState: GlassSheetState.half,
                  onStateChanged: reportedStates.add,
                  child: const SizedBox(
                    width: double.infinity,
                    height: 260,
                    child: Center(child: Text('Fitted Content')),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final settledValue = controller.value;
        expect(settledValue, greaterThan(0.2));
        expect(controller.currentState, GlassSheetState.half);

        // Drag the fitted sheet downward past the dismiss threshold, then cancel.
        final contentCenter = tester.getCenter(find.text('Fitted Content'));
        final gesture = await tester.startGesture(contentCenter);
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(0, 30));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(controller.value, lessThan(settledValue - 0.1));

        await gesture.cancel();
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.half);
        expect(controller.value, closeTo(settledValue, 0.02));
        expect(reportedStates, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    for (final cancelFirst in [false, true]) {
      testWidgets(
        'switching detents to fitted mid-touch does not strand active pointer '
        '(${cancelFirst ? 'cancel' : 'up'})',
        (tester) async {
          final controller = GlassModalSheetController();
          var detents = const {
            GlassSheetDetent.medium,
            GlassSheetDetent.large,
          };
          late StateSetter setHostState;

          await tester.pumpWidget(
            createTestApp(
              child: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return Stack(
                    children: [
                      GlassModalSheet(
                        controller: controller,
                        mode: GlassSheetMode.dismissible,
                        detents: detents,
                        initialState: GlassSheetState.half,
                        child: const SizedBox(
                          width: double.infinity,
                          height: 260,
                          child: Center(child: Text('Dynamic Detent Content')),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Pointer 1 touches down while non-fitted, then host switches to
          // fitted before pointer 1 ends.
          final center = tester.getCenter(find.text('Dynamic Detent Content'));
          final p1 = await tester.startGesture(center, pointer: 1);
          await tester.pump();
          setHostState(() => detents = const {GlassSheetDetent.fitted});
          await tester.pump();
          if (cancelFirst) {
            await p1.cancel();
          } else {
            await p1.up();
          }
          await tester.pumpAndSettle();

          final fittedValue = controller.value;
          expect(fittedValue, greaterThan(0.2));

          // Pointer 2 must still be accepted and able to drag the fitted sheet.
          final fittedCenter =
              tester.getCenter(find.text('Dynamic Detent Content'));
          final p2 = await tester.startGesture(fittedCenter, pointer: 2);
          await tester.pump();
          for (var i = 0; i < 4; i++) {
            await p2.moveBy(const Offset(0, 25));
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(controller.value, lessThan(fittedValue - 0.05));
          await p2.cancel();
          await tester.pumpAndSettle();
          expect(controller.value, closeTo(fittedValue, 0.02));
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('GlassModalSheet focus bridge (editable-only auto-expand)', () {
    testWidgets(
      'non-editable Focus(autofocus: true) and button focus do not expand '
      '{medium, large} sheet',
      (tester) async {
        final controller = GlassModalSheetController();
        final gridNode = FocusNode(debugLabel: 'CalendarGrid');
        final buttonNode = FocusNode(debugLabel: 'SheetButton');
        addTearDown(() {
          gridNode.dispose();
          buttonNode.dispose();
        });

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.half,
                  detents: const {
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  },
                  child: Material(
                    child: Column(
                      children: [
                        Focus(
                          focusNode: gridNode,
                          autofocus: true,
                          child: const SizedBox(
                            width: 120,
                            height: 40,
                            child: Text('Calendar Grid'),
                          ),
                        ),
                        ElevatedButton(
                          focusNode: buttonNode,
                          onPressed: () {},
                          child: const Text('Action'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(gridNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);

        // Moving focus to another non-editable descendant also keeps the sheet
        // at half.
        buttonNode.requestFocus();
        await tester.pumpAndSettle();

        expect(buttonNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);
      },
    );

    testWidgets(
      'CupertinoTextField and GlassTextField expand {medium, large} sheet to full',
      (tester) async {
        for (final buildField in <Widget Function()>[
          () => const CupertinoTextField(),
          () => const GlassTextField(
                useOwnLayer: true,
                quality: GlassQuality.minimal,
              ),
        ]) {
          final controller = GlassModalSheetController();
          await tester.pumpWidget(
            createTestApp(
              child: Stack(
                children: [
                  GlassModalSheet(
                    controller: controller,
                    initialState: GlassSheetState.half,
                    detents: const {
                      GlassSheetDetent.medium,
                      GlassSheetDetent.large,
                    },
                    child: Material(
                      child: Center(
                        child: SizedBox(
                          width: 220,
                          height: 44,
                          child: buildField(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(controller.currentState, GlassSheetState.half);

          await tester.tap(find.byType(EditableText));
          await tester.pumpAndSettle();

          expect(controller.currentState, GlassSheetState.full);

          // Reset tree between iterations.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      '{small, medium, large} sheet at peek ignores non-editable autofocus '
      'and expands to full on TextField focus',
      (tester) async {
        final controller = GlassModalSheetController();
        final gridNode = FocusNode(debugLabel: 'PeekGrid');
        final fieldNode = FocusNode(debugLabel: 'PeekField');
        addTearDown(() {
          gridNode.dispose();
          fieldNode.dispose();
        });

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.peek,
                  detents: const {
                    GlassSheetDetent.small,
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  },
                  child: Material(
                    child: Column(
                      children: [
                        Focus(
                          focusNode: gridNode,
                          autofocus: true,
                          child: const Text('Peek Grid'),
                        ),
                        SizedBox(
                          width: 200,
                          height: 40,
                          child: TextField(focusNode: fieldNode),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(gridNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.peek);

        fieldNode.requestFocus();
        await tester.pumpAndSettle();

        expect(fieldNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.full);
      },
    );

    testWidgets(
      'transitioning from already-focused non-editable descendant to TextField '
      'inside the same sheet still expands to full',
      (tester) async {
        final controller = GlassModalSheetController();
        final nonEditableNode = FocusNode(debugLabel: 'OuterNonEditable');
        addTearDown(nonEditableNode.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.half,
                  child: Material(
                    child: Focus(
                      focusNode: nonEditableNode,
                      autofocus: true,
                      child: const Center(
                        child: SizedBox(
                          width: 200,
                          height: 44,
                          child: TextField(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sheet's focusBridge already hasFocus via the non-editable ancestor,
        // yet the sheet must remain at half.
        expect(nonEditableNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);

        // Now tap the TextField inside the same sheet. FocusManager notifies
        // even though focusBridge.hasFocus stays true -> sheet must expand.
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.full);
      },
    );

    testWidgets(
      'external TextField outside the sheet does not snap the sheet',
      (tester) async {
        final controller = GlassModalSheetController();
        final externalNode = FocusNode(debugLabel: 'ExternalField');
        addTearDown(externalNode.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: Material(
                    child: SizedBox(
                      width: 200,
                      height: 44,
                      child: TextField(focusNode: externalNode),
                    ),
                  ),
                ),
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.half,
                  child: const Center(child: Text('Sheet Body')),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.half);

        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();

        expect(externalNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);
      },
    );

    testWidgets(
      'TextField in a stacked dialog route above GlassModalSheet.show() '
      'does not snap the sheet behind',
      (tester) async {
        final controller = GlassModalSheetController();
        final dialogFieldNode = FocusNode(debugLabel: 'DialogField');
        addTearDown(dialogFieldNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => GlassModalSheet.show<void>(
                    context: context,
                    controller: controller,
                    initialState: GlassSheetState.half,
                    builder: (sheetContext) => Material(
                      child: Center(
                        child: ElevatedButton(
                          onPressed: () => showDialog<void>(
                            context: sheetContext,
                            builder: (_) => AlertDialog(
                              content: TextField(
                                focusNode: dialogFieldNode,
                                autofocus: true,
                              ),
                            ),
                          ),
                          child: const Text('Open Dialog'),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();
        expect(controller.currentState, GlassSheetState.half);

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        expect(dialogFieldNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);
      },
    );

    testWidgets(
      'single-detent {medium} and {fitted} sheets do not snap or emit '
      'onStateChanged on TextField focus',
      (tester) async {
        for (final detents in const <Set<GlassSheetDetent>>[
          {GlassSheetDetent.medium},
          {GlassSheetDetent.fitted},
        ]) {
          final controller = GlassModalSheetController();
          final states = <GlassSheetState>[];

          await tester.pumpWidget(
            createTestApp(
              child: Stack(
                children: [
                  GlassModalSheet(
                    controller: controller,
                    initialState: GlassSheetState.half,
                    detents: detents,
                    onStateChanged: states.add,
                    child: const Material(
                      child: SizedBox(
                        height: 160,
                        child: Center(
                          child: SizedBox(
                            width: 200,
                            height: 44,
                            child: TextField(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(controller.currentState, GlassSheetState.half);
          states.clear();

          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();

          expect(controller.currentState, GlassSheetState.half);
          expect(states, isEmpty);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'dismissible: false sheet ignores non-editable focus and expands on '
      'TextField focus',
      (tester) async {
        final controller = GlassModalSheetController();
        final nonEditableNode = FocusNode(debugLabel: 'NonDismissibleFocus');
        addTearDown(nonEditableNode.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.half,
                  dismissible: false,
                  child: Material(
                    child: Column(
                      children: [
                        Focus(
                          focusNode: nonEditableNode,
                          autofocus: true,
                          child: const Text('Focusable Header'),
                        ),
                        const SizedBox(
                          width: 200,
                          height: 44,
                          child: TextField(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(nonEditableNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);

        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.full);
      },
    );

    testWidgets(
      'hidden / dismissing sheet does not resurrect when descendant TextField '
      'gains focus',
      (tester) async {
        final controller = GlassModalSheetController();
        final fieldNode = FocusNode(debugLabel: 'HiddenSheetField');
        addTearDown(fieldNode.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: controller,
                  initialState: GlassSheetState.half,
                  child: Material(
                    child: Center(
                      child: SizedBox(
                        width: 200,
                        height: 44,
                        child: TextField(focusNode: fieldNode),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.currentState, GlassSheetState.half);

        // Dismiss the sheet (mid-animation and after settle).
        controller.snapToState(GlassSheetState.hidden);
        await tester.pump(const Duration(milliseconds: 50));
        expect(controller.currentState, GlassSheetState.hidden);

        fieldNode.requestFocus();
        await tester.pumpAndSettle();

        expect(controller.currentState, GlassSheetState.hidden);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'disposing sheet removes FocusManager listener cleanly without throwing',
      (tester) async {
        final controller = GlassModalSheetController();
        final outsideNode = FocusNode(debugLabel: 'OutsideAfterDispose');
        addTearDown(outsideNode.dispose);

        bool showSheet = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          createTestApp(
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Stack(
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: Material(
                        child: SizedBox(
                          width: 200,
                          height: 44,
                          child: TextField(focusNode: outsideNode),
                        ),
                      ),
                    ),
                    if (showSheet)
                      GlassModalSheet(
                        controller: controller,
                        initialState: GlassSheetState.half,
                        child: const Material(
                          child: SizedBox(
                            width: 200,
                            height: 44,
                            child: TextField(),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Dispose the sheet, then trigger focus changes on FocusManager.
        setHostState(() => showSheet = false);
        await tester.pumpAndSettle();

        outsideNode.requestFocus();
        await tester.pumpAndSettle();

        expect(outsideNode.hasPrimaryFocus, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'readOnly EditableText variants (SelectableText, TextField, '
      'CupertinoTextField, GlassTextField) do not expand {medium, large} sheet',
      (tester) async {
        final builders = <String, Widget Function(FocusNode)>{
          'SelectableText': (node) =>
              SelectableText('Read-only copy', focusNode: node),
          'TextField(readOnly: true)': (node) =>
              TextField(readOnly: true, focusNode: node),
          'CupertinoTextField(readOnly: true)': (node) =>
              CupertinoTextField(readOnly: true, focusNode: node),
          'GlassTextField(readOnly: true)': (node) => GlassTextField(
                readOnly: true,
                focusNode: node,
                useOwnLayer: true,
                quality: GlassQuality.minimal,
              ),
        };

        for (final entry in builders.entries) {
          final controller = GlassModalSheetController();
          final node = FocusNode(debugLabel: entry.key);
          addTearDown(node.dispose);

          await tester.pumpWidget(
            createTestApp(
              child: Stack(
                children: [
                  GlassModalSheet(
                    controller: controller,
                    initialState: GlassSheetState.half,
                    detents: const {
                      GlassSheetDetent.medium,
                      GlassSheetDetent.large,
                    },
                    child: Material(
                      child: Center(
                        child: SizedBox(
                          width: 220,
                          height: 44,
                          child: entry.value(node),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(controller.currentState, GlassSheetState.half);

          node.requestFocus();
          await tester.pumpAndSettle();

          expect(
            node.hasPrimaryFocus,
            isTrue,
            reason: '${entry.key} should hold primary focus',
          );
          expect(
            controller.currentState,
            GlassSheetState.half,
            reason: '${entry.key} must not auto-expand the sheet',
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'TextField inside a nested GlassModalSheet expands only the inner sheet '
      'and does not snap the outer host sheet',
      (tester) async {
        final outerController = GlassModalSheetController();
        final innerController = GlassModalSheetController();
        final innerFieldNode = FocusNode(debugLabel: 'NestedSheetField');
        addTearDown(innerFieldNode.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: outerController,
                  initialState: GlassSheetState.half,
                  child: Stack(
                    children: [
                      GlassModalSheet(
                        controller: innerController,
                        initialState: GlassSheetState.half,
                        child: Material(
                          child: Center(
                            child: SizedBox(
                              width: 200,
                              height: 44,
                              child: TextField(focusNode: innerFieldNode),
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
        );
        await tester.pumpAndSettle();

        expect(outerController.currentState, GlassSheetState.half);
        expect(innerController.currentState, GlassSheetState.half);

        innerFieldNode.requestFocus();
        await tester.pumpAndSettle();

        expect(innerFieldNode.hasPrimaryFocus, isTrue);
        expect(innerController.currentState, GlassSheetState.full);
        expect(outerController.currentState, GlassSheetState.half);
      },
    );

    testWidgets(
      'TextField inside a GlassPopover anchored in a GlassModalSheet does not '
      'snap the host sheet',
      (tester) async {
        final sheetController = GlassModalSheetController();
        final popoverController = GlassPopoverController();
        final popoverFieldNode = FocusNode(debugLabel: 'PopoverField');
        addTearDown(popoverFieldNode.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: Stack(
              children: [
                GlassModalSheet(
                  controller: sheetController,
                  initialState: GlassSheetState.half,
                  child: Material(
                    child: Center(
                      child: GlassPopover(
                        controller: popoverController,
                        quality: GlassQuality.minimal,
                        trigger: const SizedBox(
                          width: 120,
                          height: 44,
                          child: Center(child: Text('Open Popover')),
                        ),
                        contentBuilder: (context, close) => Material(
                          child: SizedBox(
                            width: 180,
                            height: 44,
                            child: TextField(focusNode: popoverFieldNode),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(sheetController.currentState, GlassSheetState.half);

        await tester.tap(find.text('Open Popover'));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);

        popoverFieldNode.requestFocus();
        await tester.pumpAndSettle();

        expect(popoverFieldNode.hasPrimaryFocus, isTrue);
        expect(sheetController.currentState, GlassSheetState.half);
      },
    );

    for (final dragTarget in const ['handleDrag', 'contentDrag']) {
      testWidgets(
        'focusing a TextField mid-$dragTarget does not hijack the active drag',
        (tester) async {
          final controller = GlassModalSheetController();
          final fieldNode = FocusNode(debugLabel: 'DragField_$dragTarget');
          addTearDown(fieldNode.dispose);

          await tester.pumpWidget(
            createTestApp(
              child: Stack(
                children: [
                  GlassModalSheet(
                    controller: controller,
                    initialState: GlassSheetState.half,
                    child: Material(
                      child: Column(
                        children: [
                          const SizedBox(height: 60),
                          const Text('Content Drag Target'),
                          SizedBox(
                            width: 200,
                            height: 44,
                            child: TextField(focusNode: fieldNode),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(controller.currentState, GlassSheetState.half);
          final halfValue = controller.value;

          final startOffset = dragTarget == 'handleDrag'
              ? tester.getCenter(find.bySemanticsLabel('Drag handle'))
              : tester.getCenter(find.text('Content Drag Target'));

          final gesture = await tester.startGesture(startOffset);
          await tester.pump();
          // Drag downward past the 10px gesture-arena threshold to enter
          // handleDrag / contentDrag.
          for (var i = 0; i < 4; i++) {
            await gesture.moveBy(const Offset(0, 12));
            await tester.pump(const Duration(milliseconds: 16));
          }

          final draggedValue = controller.value;
          expect(draggedValue, lessThan(halfValue - 0.02));

          // Request focus on the TextField while the drag is still active.
          fieldNode.requestFocus();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));

          expect(fieldNode.hasPrimaryFocus, isTrue);
          expect(controller.currentState, isNot(GlassSheetState.full));
          expect(controller.value, closeTo(draggedValue, 0.01));

          await gesture.cancel();
          await tester.pumpAndSettle();
          expect(controller.currentState, GlassSheetState.half);
        },
      );
    }

    testWidgets(
      'focusing a TextField while _SheetMorphScope.inMorph is true does not '
      'snap the sheet during opening or closing morph',
      (tester) async {
        GlassModalSheet.debugMorphSupportsBlending = true;
        addTearDown(() => GlassModalSheet.debugMorphSupportsBlending = null);

        final controller = GlassModalSheetController();
        final openFieldNode = FocusNode(debugLabel: 'MorphOpenField');
        final postMorphFieldNode = FocusNode(debugLabel: 'MorphPostField');
        addTearDown(() {
          openFieldNode.dispose();
          postMorphFieldNode.dispose();
        });

        late BuildContext hostContext;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  hostContext = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        );
        await tester.pump();

        GlassModalSheet.show<void>(
          context: hostContext,
          controller: controller,
          initialState: GlassSheetState.half,
          morphFromRect: const Rect.fromLTWH(172, 700, 56, 56),
          builder: (_) => Material(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 200,
                  height: 44,
                  child: TextField(focusNode: openFieldNode),
                ),
                SizedBox(
                  width: 200,
                  height: 44,
                  child: TextField(focusNode: postMorphFieldNode),
                ),
              ],
            ),
          ),
        );

        // Mid-opening morph: _SheetMorphScope.inMorph is true (morph path, not
        // the SlideTransition fallback).
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.byType(GlassModalSheet), findsOneWidget);
        expect(
          find.ancestor(
            of: find.byType(GlassModalSheet),
            matching: find.byType(SlideTransition),
          ),
          findsNothing,
        );

        openFieldNode.requestFocus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));

        expect(openFieldNode.hasPrimaryFocus, isTrue);
        expect(controller.currentState, GlassSheetState.half);

        // Let the opening morph finish; sheet must still rest at half.
        await tester.pumpAndSettle();
        expect(controller.currentState, GlassSheetState.half);

        // Now start a closing morph and request focus mid-close; must not snap.
        Navigator.of(hostContext).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));

        postMorphFieldNode.requestFocus();
        await tester.pump();
        expect(controller.currentState, isNot(GlassSheetState.full));

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

// ---------------------------------------------------------------------------
// Test helpers
// ---------------------------------------------------------------------------

class _SheetRouteObserver extends NavigatorObserver {
  final pushedRoutes = <Route<dynamic>>[];
  final poppedRoutes = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoutes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    poppedRoutes.add(route);
  }
}

/// A minimal StatefulWidget that calls [onInitState] each time its
/// [State.initState] runs. Used to detect spurious Element teardowns caused
/// by incorrect keys on ancestor widgets (e.g. GlobalObjectKey on the Focus
/// bridge in GlassModalSheet).
class _CountingWidget extends StatefulWidget {
  const _CountingWidget({required this.onInitState});
  final VoidCallback onInitState;

  @override
  State<_CountingWidget> createState() => _CountingWidgetState();
}

class _CountingWidgetState extends State<_CountingWidget> {
  @override
  void initState() {
    super.initState();
    widget.onInitState();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

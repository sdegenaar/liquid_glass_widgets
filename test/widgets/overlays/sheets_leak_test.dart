// ignore_for_file: deprecated_member_use_from_same_package

// Zero-defect memory & resource leak regression suite for Batch 2A: Sheets.
//
// Covers:
// - GlassSheet.show (barrier tap, drag dismiss, mid-entrance pop, unmount)
// - GlassModalSheet.show (slide path, morphFrom, morphFromRect, horizontal
//   chase, trigger unmount while open, direct GlassSheetMorphPresenter swaps)
// - GlassModalSheet with GlassSheetDetent.fitted (unmount before settle frame,
//   invalid detent initState assert)
// - Declarative GlassModalSheetScaffold (controller swap, surfaceStyle toggle,
//   metrics resize, mid-spring unmount)
// - showGlassActionSheet (ios27 and classic styles, action/cancel/barrier/pop)

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/overlays/glass_modal_sheet.dart'
    show GlassSheetMorphPresenter, SheetGeometry;
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

final _strictLeakTesting =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

Future<void> _tearDownTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

Widget _app(
  Widget home, {
  GlassStyle style = GlassStyle.ios27,
  Brightness brightness = Brightness.light,
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  return GlassTheme(
    data: GlassThemeData(style: style, brightness: brightness),
    child: CupertinoApp(
      navigatorKey: navigatorKey,
      theme: CupertinoThemeData(brightness: brightness),
      home: CupertinoPageScaffold(child: home),
    ),
  );
}

void main() {
  // Process-wide 1x1 stand-in images built once for the process lifetime.
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  group('GlassSheet leaks', () {
    testWidgets(
      'GlassSheet.show: barrier tap, drag dismiss, rebuild while open, mid-entrance pop, and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        late BuildContext hostContext;
        var brightness = Brightness.light;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                Builder(
                  builder: (ctx) {
                    hostContext = ctx;
                    return const Center(child: Text('Host'));
                  },
                ),
                brightness: brightness,
                navigatorKey: navKey,
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open, rebuild parent theme while open (re-invokes transitionBuilder),
        //    then dismiss via barrier tap — proves CurvedAnimation is cached & disposed.
        GlassSheet.show<void>(
          context: hostContext,
          builder: (_) => const SizedBox(
            height: 240,
            child: Center(child: Text('Sheet A')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        setHostState(() => brightness = Brightness.dark);
        await tester.pumpAndSettle();
        expect(find.text('Sheet A'), findsOneWidget);

        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.text('Sheet A'), findsNothing);

        // 2. Open, cancel a drag, then drag-dismiss (verifies cancel reset +
        //    _isDismissing single-pop guard).
        GlassSheet.show<void>(
          context: hostContext,
          builder: (_) => const SizedBox(
            height: 240,
            child: Center(child: Text('Sheet B')),
          ),
        );
        await tester.pumpAndSettle();
        final center = tester.getCenter(find.text('Sheet B'));
        final cancelGesture = await tester.startGesture(center);
        await cancelGesture.moveBy(const Offset(0, 30));
        await tester.pump();
        await cancelGesture.cancel();
        await tester.pumpAndSettle();
        expect(find.text('Sheet B'), findsOneWidget);

        await tester.fling(find.text('Sheet B'), const Offset(0, 220), 900);
        await tester.pumpAndSettle();
        expect(find.text('Sheet B'), findsNothing);

        // 3. Mid-entrance pop.
        GlassSheet.show<void>(
          context: hostContext,
          builder: (_) => const SizedBox(
            height: 200,
            child: Center(child: Text('Sheet C')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 4. Parent unmount while sliding open.
        GlassSheet.show<void>(
          context: hostContext,
          builder: (_) => const SizedBox(
            height: 200,
            child: Center(child: Text('Sheet D')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await _tearDownTree(tester);
      },
    );
  });

  group('GlassModalSheet leaks', () {
    testWidgets(
      'slide path: mid-entrance pop, top-fade drag, interrupted spring, and unmount mid-saturation',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        late BuildContext hostContext;

        await tester.pumpWidget(
          _app(
            Builder(
              builder: (ctx) {
                hostContext = ctx;
                return const Center(child: Text('Sheet Host'));
              },
            ),
            navigatorKey: navKey,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Mid-entrance pop.
        GlassModalSheet.show<void>(
          context: hostContext,
          enableTopFade: true,
          builder: (_) => const SizedBox(
            height: 300,
            child: Center(child: Text('Slide Sheet')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 2. Open with top-fade + scrollable content, drag upward past 0.8
        //    (mounts ShaderMask), start spring snap, interrupt with touch +
        //    cancel, then unmount mid-saturation glow.
        final sheetController = GlassModalSheetController();
        GlassModalSheet.show<void>(
          context: hostContext,
          controller: sheetController,
          enableTopFade: true,
          initialState: GlassSheetState.half,
          builder: (ctx) => ListView.builder(
            controller: ScrollControllerProvider.of(ctx)?.controller,
            itemCount: 30,
            itemBuilder: (_, i) => SizedBox(
              height: 44,
              child: Text('Row $i'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        sheetController.snapToState(GlassSheetState.full);
        await tester.pumpAndSettle();

        final sheetGesture = await tester.startGesture(
          tester.getCenter(find.text('Row 0')),
        );
        await sheetGesture.moveBy(const Offset(0, 120));
        await tester.pump(const Duration(milliseconds: 50));
        await sheetGesture.cancel();
        await tester.pump(const Duration(milliseconds: 40));

        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'morph path: morphFrom & morphFromRect open/close, mid-open pop, horizontal chase unmount, and trigger unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        GlassModalSheet.debugMorphSupportsBlending = true;
        addTearDown(() => GlassModalSheet.debugMorphSupportsBlending = null);

        final navKey = GlobalKey<NavigatorState>();
        var showTrigger = true;
        late StateSetter setHostState;
        GlassMorphAnchor? capturedAnchor;
        late BuildContext hostContext;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                Builder(
                  builder: (ctx) {
                    hostContext = ctx;
                    return Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: showTrigger
                            ? GlassMorphTrigger(
                                builder: (triggerCtx, anchor) {
                                  capturedAnchor = anchor;
                                  return GestureDetector(
                                    onTap: () => GlassModalSheet.show<void>(
                                      context: triggerCtx,
                                      morphFrom: anchor,
                                      useRootNavigator: true,
                                      builder: (_) => const SizedBox(
                                        height: 260,
                                        child: Center(
                                          child: Text('Morphed Sheet'),
                                        ),
                                      ),
                                    ),
                                    child: const SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: Center(child: Text('Trigger')),
                                    ),
                                  );
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                    );
                  },
                ),
                navigatorKey: navKey,
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // 1. Full open + barrier dismiss + trigger bounce settle.
        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(find.text('Morphed Sheet'), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.text('Morphed Sheet'), findsNothing);

        // 2. Mid-open pop before handoff.
        await tester.tap(find.text('Trigger'));
        await tester.pump(const Duration(milliseconds: 60));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 3. Swipe down + sideways (activates _horizontalTicker) then release
        //    short of dismiss -> unmount mid-return spring.
        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        final center = tester.getCenter(find.text('Morphed Sheet'));
        final swipe = await tester.startGesture(center);
        await swipe.moveBy(const Offset(0, 60));
        await tester.pump(const Duration(milliseconds: 16));
        await swipe.moveBy(const Offset(45, 30));
        await tester.pump(const Duration(milliseconds: 16));
        await swipe.up();
        await tester.pump(const Duration(milliseconds: 32));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 4. Open from trigger, unmount trigger while sheet is open, then dismiss.
        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        expect(capturedAnchor, isNotNull);
        setHostState(() => showTrigger = false);
        await tester.pump();
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 5. morphFromRect path + unmount mid-open.
        GlassModalSheet.show<void>(
          context: hostContext,
          morphFromRect: const Rect.fromLTWH(300, 40, 48, 48),
          builder: (_) => const SizedBox(
            height: 220,
            child: Center(child: Text('Rect Morph Sheet')),
          ),
        );
        await tester.pump(const Duration(milliseconds: 80));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'GlassSheetMorphPresenter didUpdateWidget swaps routeAnimation, anchor, and controller cleanly',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final animA = AnimationController(
          vsync: const TestVSync(),
          value: 1.0,
          duration: const Duration(milliseconds: 300),
        );
        final animB = AnimationController(
          vsync: const TestVSync(),
          value: 1.0,
          duration: const Duration(milliseconds: 300),
        );
        addTearDown(animA.dispose);
        addTearDown(animB.dispose);

        final ctrlA = GlassModalSheetController();
        final ctrlB = GlassModalSheetController();
        GlassMorphAnchor? anchorA;
        GlassMorphAnchor? anchorB;
        var useB = false;
        late StateSetter setHostState;

        const geometry = SheetGeometry(
          mode: GlassSheetMode.dismissible,
          halfSize: 0.5,
          fullSize: 600,
          peekSize: 90,
          enablePeek: false,
        );

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                Stack(
                  children: [
                    GlassMorphTrigger(
                      key: const Key('triggerA'),
                      builder: (_, a) {
                        anchorA = a;
                        return const SizedBox(width: 44, height: 44);
                      },
                    ),
                    GlassMorphTrigger(
                      key: const Key('triggerB'),
                      builder: (_, b) {
                        anchorB = b;
                        return const SizedBox(width: 44, height: 44);
                      },
                    ),
                    if (anchorA != null && anchorB != null)
                      GlassSheetMorphPresenter(
                        routeAnimation: useB ? animB : animA,
                        triggerRect: const Rect.fromLTWH(20, 20, 44, 44),
                        anchor: useB ? anchorB : anchorA,
                        speed: useB ? MorphSpeed.fast : MorphSpeed.normal,
                        followsFingerSideways: !useB,
                        restingState: GlassSheetState.half,
                        controller: useB ? ctrlB : ctrlA,
                        geometry: geometry,
                        horizontalMargin: 16,
                        bottomMargin: 16,
                        topBorderRadius: 34,
                        fullTopBorderRadius: 34,
                        bottomBorderRadius: 34,
                        fullBottomBorderRadius: 34,
                        settings: null,
                        peekSettings: null,
                        halfSettings: null,
                        fullSettings: null,
                        expandedColor: null,
                        quality: GlassQuality.standard,
                        peekHorizontalMargin: null,
                        peekBottomMargin: null,
                        peekWidth: null,
                        peekTopBorderRadius: null,
                        platformViewBackdrop: false,
                        child: Stack(
                          children: [
                            GlassModalSheet(
                              controller: useB ? ctrlB : ctrlA,
                              child: const SizedBox(
                                height: 200,
                                child: Center(child: Text('Swap Sheet')),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );
        // Trigger build once anchors are captured.
        setHostState(() {});
        await tester.pumpAndSettle();

        // Swap routeAnimation, anchor, controller, speed, followsFingerSideways.
        setHostState(() => useB = true);
        await tester.pumpAndSettle();

        // Unmount presenter and reverse old animA — must not crash or touch
        // disposed state.
        await _tearDownTree(tester);
        animA.reverse();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'fitted detent: unmount before settle frame leaves zero leaks',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        var boxHeight = 160.0;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                Stack(
                  children: [
                    GlassModalSheet(
                      detents: const {GlassSheetDetent.fitted},
                      child: SizedBox(
                        height: boxHeight,
                        child: const Center(child: Text('Fitted Content')),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Resize fitted content -> schedules transient settle frame callback
        // in _FittedSheet.scheduleSettle, then immediately unmount before it runs.
        setHostState(() => boxHeight = 280.0);
        await tester.pump();
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'invalid fitted detent assert in initState leaks zero ChangeNotifiers or ScrollControllers',
      // When State.initState throws an AssertionError, Flutter aborts
      // StatefulElement.mount before attaching it to the parent tree, leaving
      // those framework elements unmounted. Keep ChangeNotifier/ScrollController
      // strictly tracked so eager field leaks fail immediately.
      experimentalLeakTesting: _strictLeakTesting.withIgnored(
        classes: [
          'SingleChildRenderObjectElement',
          'MultiChildRenderObjectElement',
          'StatefulElement',
          'RenderPadding',
          'RenderStack',
          '_GlassModalSheetState',
        ],
      ),
      (tester) async {
        await tester.pumpWidget(
          _app(
            Stack(
              children: [
                GlassModalSheet(
                  detents: const {
                    GlassSheetDetent.fitted,
                    GlassSheetDetent.large,
                  },
                  child: const Text('Invalid Fitted'),
                ),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isA<AssertionError>());
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'GlassModalSheetScaffold: controller swap, surfaceStyle toggle mid-touch, and unmount mid-spring',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final ctrlA = GlassModalSheetController();
        final ctrlB = GlassModalSheetController();
        var useB = false;
        var surfaceStyle = GlassSurfaceStyle.glass;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                GlassModalSheetScaffold(
                  controller: useB ? ctrlB : ctrlA,
                  mode: GlassSheetMode.persistent,
                  surfaceStyle: surfaceStyle,
                  body: const Center(child: Text('Scaffold Body')),
                  sheet: const SizedBox(
                    height: 300,
                    child: Center(child: Text('Scaffold Sheet')),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Swap controller and toggle glass <-> solid mid-touch, then start
        // a snap spring and unmount mid-animation.
        final press = await tester.startGesture(
          tester.getCenter(find.text('Scaffold Sheet')),
        );
        await tester.pump(const Duration(milliseconds: 50));
        setHostState(() {
          useB = true;
          surfaceStyle = GlassSurfaceStyle.solid;
        });
        await tester.pump();
        await press.up();
        ctrlB.snapToState(GlassSheetState.full);
        await tester.pump(const Duration(milliseconds: 40));
        await _tearDownTree(tester);
      },
    );
  });

  group('showGlassActionSheet leaks', () {
    for (final style in [GlassStyle.ios27, GlassStyle.classic]) {
      testWidgets(
        'style=$style: action tap, cancel tap, barrier tap, mid-entrance pop, and unmount',
        experimentalLeakTesting: _strictLeakTesting,
        (tester) async {
          final navKey = GlobalKey<NavigatorState>();
          late BuildContext hostContext;

          await tester.pumpWidget(
            _app(
              Builder(
                builder: (ctx) {
                  hostContext = ctx;
                  return const Center(child: Text('Action Host'));
                },
              ),
              style: style,
              navigatorKey: navKey,
            ),
          );
          await tester.pumpAndSettle();

          void openSheet() {
            showGlassActionSheet<void>(
              context: hostContext,
              title: 'Choose',
              message: 'Select an option',
              actions: [
                GlassActionSheetAction(
                  label: 'Save',
                  onPressed: () {},
                ),
                GlassActionSheetAction(
                  label: 'Delete',
                  style: GlassActionSheetStyle.destructive,
                  onPressed: () {},
                ),
              ],
            );
          }

          // 1. Tap action.
          openSheet();
          await tester.pumpAndSettle();
          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();

          // 2. Tap cancel.
          openSheet();
          await tester.pumpAndSettle();
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          // 3. Barrier tap.
          openSheet();
          await tester.pumpAndSettle();
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();

          // 4. Mid-entrance pop.
          openSheet();
          await tester.pump(const Duration(milliseconds: 80));
          navKey.currentState!.pop();
          await tester.pumpAndSettle();

          // 5. Unmount while open mid-entrance.
          openSheet();
          await tester.pump(const Duration(milliseconds: 80));
          await _tearDownTree(tester);
        },
      );
    }
  });
}

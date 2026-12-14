import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Widget _wrapApp(
  Widget home, {
  Brightness brightness = Brightness.light,
  TextDirection textDirection = TextDirection.ltr,
  bool disableAnimations = false,
  bool highContrast = false,
}) {
  return CupertinoApp(
    theme: CupertinoThemeData(brightness: brightness),
    home: Directionality(
      textDirection: textDirection,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(402, 874),
          padding: const EdgeInsets.only(top: 62, bottom: 34),
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoPageScaffold(
            child: home,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('GlassTip popover lifecycle & controls', () {
    testWidgets(
        'shows on initial isVisible: true and dismisses via close button',
        (tester) async {
      bool dismissed = false;
      bool visible = true;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _wrapApp(
            Center(
              child: GlassTip(
                isVisible: visible,
                icon: const Icon(CupertinoIcons.star_fill),
                title: 'Tap to Favorite',
                message: 'Keep your most used items pinned at the top.',
                onDismiss: () {
                  dismissed = true;
                  setState(() => visible = false);
                },
                child: const SizedBox(width: 44, height: 44),
              ),
            ),
          ),
        ),
      );

      // Post-frame show + Offstage measure + spring open.
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Tap to Favorite'), findsOneWidget);
      expect(
        find.text('Keep your most used items pinned at the top.'),
        findsOneWidget,
      );
      expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);

      await tester.tap(find.byIcon(CupertinoIcons.xmark));
      await tester.pumpAndSettle();

      expect(dismissed, isTrue);
      expect(find.text('Tap to Favorite'), findsNothing);
    });

    testWidgets('GlassTipController show / dismiss / toggle work imperatively',
        (tester) async {
      final controller = GlassTipController();
      int dismissCount = 0;

      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: GlassTip(
              controller: controller,
              title: 'Controller Tip',
              message: 'Controlled programmatically.',
              onDismiss: () => dismissCount++,
              child: const SizedBox(width: 44, height: 44),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(controller.isVisible, isFalse);
      expect(find.text('Controller Tip'), findsNothing);

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(controller.isVisible, isTrue);
      expect(find.text('Controller Tip'), findsOneWidget);

      controller.toggle();
      await tester.pumpAndSettle();
      expect(controller.isVisible, isFalse);
      expect(dismissCount, 1);
      expect(find.text('Controller Tip'), findsNothing);

      // Double dismiss is a safe no-op.
      controller.dismiss();
      await tester.pumpAndSettle();
      expect(dismissCount, 1);
    });

    testWidgets('actions fire onPressed and honor dismissOnTap flag',
        (tester) async {
      int primaryTaps = 0;
      int stayTaps = 0;
      int dismissCount = 0;
      final controller = GlassTipController();

      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: GlassTip(
              controller: controller,
              title: 'Actions Tip',
              actions: [
                GlassTipAction(
                  label: 'Keep Open',
                  dismissOnTap: false,
                  onPressed: () => stayTaps++,
                ),
                GlassTipAction(
                  label: 'Got It',
                  isPrimary: true,
                  onPressed: () => primaryTaps++,
                ),
              ],
              onDismiss: () => dismissCount++,
              child: const SizedBox(width: 44, height: 44),
            ),
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Keep Open'));
      await tester.pumpAndSettle();
      expect(stayTaps, 1);
      expect(dismissCount, 0);
      expect(find.text('Actions Tip'), findsOneWidget);

      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();
      expect(primaryTaps, 1);
      expect(dismissCount, 1);
      expect(find.text('Actions Tip'), findsNothing);
    });

    testWidgets('Escape key dismisses popover tip', (tester) async {
      final controller = GlassTipController();
      bool dismissed = false;

      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: GlassTip(
              controller: controller,
              title: 'Escape Tip',
              onDismiss: () => dismissed = true,
              child: const SizedBox(width: 44, height: 44),
            ),
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Escape Tip'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dismissed, isTrue);
      expect(find.text('Escape Tip'), findsNothing);
    });
  });

  group('GlassTip non-blocking hit-through vs blocking barrier', () {
    testWidgets(
        'enabled backgroundInteraction passes taps through AND dismisses on outside tap',
        (tester) async {
      int outsideButtonTaps = 0;
      int dismissCount = 0;
      final controller = GlassTipController();

      await tester.pumpWidget(
        _wrapApp(
          Stack(
            children: [
              Positioned(
                left: 24,
                bottom: 80,
                child: CupertinoButton(
                  onPressed: () => outsideButtonTaps++,
                  child: const Text('Underlying Action'),
                ),
              ),
              Center(
                child: GlassTip(
                  controller: controller,
                  title: 'Non-Blocking Tip',
                  backgroundInteraction: GlassTipBackgroundInteraction.enabled,
                  dismissOnOutsideTap: true,
                  onDismiss: () => dismissCount++,
                  child: const SizedBox(width: 44, height: 44),
                ),
              ),
            ],
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Non-Blocking Tip'), findsOneWidget);

      // Single tap hits the underlying button AND dismisses the tip.
      await tester.tap(find.text('Underlying Action'));
      await tester.pumpAndSettle();
      expect(outsideButtonTaps, 1);
      expect(dismissCount, 1);
      expect(find.text('Non-Blocking Tip'), findsNothing);
    });

    testWidgets(
        'enabled backgroundInteraction with dismissOnOutsideTap: false keeps tip open while passing taps through',
        (tester) async {
      int outsideButtonTaps = 0;
      int dismissCount = 0;
      final controller = GlassTipController();

      await tester.pumpWidget(
        _wrapApp(
          Stack(
            children: [
              Positioned(
                left: 24,
                bottom: 80,
                child: CupertinoButton(
                  onPressed: () => outsideButtonTaps++,
                  child: const Text('Underlying Action'),
                ),
              ),
              Center(
                child: GlassTip(
                  controller: controller,
                  title: 'Persistent Hint',
                  backgroundInteraction: GlassTipBackgroundInteraction.enabled,
                  dismissOnOutsideTap: false,
                  onDismiss: () => dismissCount++,
                  child: const SizedBox(width: 44, height: 44),
                ),
              ),
            ],
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Underlying Action'));
      await tester.pumpAndSettle();
      expect(outsideButtonTaps, 1);
      expect(dismissCount, 0);
      expect(find.text('Persistent Hint'), findsOneWidget);
    });

    testWidgets(
        'disabled backgroundInteraction blocks underlying button and dismisses tip',
        (tester) async {
      int outsideButtonTaps = 0;
      int dismissCount = 0;
      final controller = GlassTipController();

      await tester.pumpWidget(
        _wrapApp(
          Stack(
            children: [
              Positioned(
                left: 24,
                bottom: 80,
                child: CupertinoButton(
                  onPressed: () => outsideButtonTaps++,
                  child: const Text('Blocked Action'),
                ),
              ),
              Center(
                child: GlassTip(
                  controller: controller,
                  title: 'Modal Tip',
                  backgroundInteraction: GlassTipBackgroundInteraction.disabled,
                  dismissOnOutsideTap: true,
                  onDismiss: () => dismissCount++,
                  child: const SizedBox(width: 44, height: 44),
                ),
              ),
            ],
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Blocked Action'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(outsideButtonTaps, 0);
      expect(dismissCount, 1);
      expect(find.text('Modal Tip'), findsNothing);
    });
  });

  group('GlassTip placement, root overlay, RTL & quality tiers', () {
    testWidgets('renders in root overlay above nested Navigator chrome (#516)',
        (tester) async {
      final controller = GlassTipController();

      await tester.pumpWidget(
        _wrapApp(
          Stack(
            children: [
              Positioned.fill(
                child: Navigator(
                  onGenerateRoute: (_) => CupertinoPageRoute<void>(
                    builder: (_) => Center(
                      child: GlassTip(
                        controller: controller,
                        useRootOverlay: true,
                        title: 'Above Chrome Tip',
                        child: const SizedBox(width: 44, height: 44),
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 80,
                child: ColoredBox(color: Color(0xFF000000)),
              ),
            ],
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Above Chrome Tip'), findsOneWidget);
      final portal = tester.widget<OverlayPortal>(find.byType(OverlayPortal));
      expect(portal.overlayLocation, OverlayChildLocation.rootOverlay);
    });

    testWidgets('mirrors leading/trailing arrowEdge in RTL', (tester) async {
      final controller = GlassTipController();

      await tester.pumpWidget(
        _wrapApp(
          textDirection: TextDirection.rtl,
          Center(
            child: GlassTip(
              controller: controller,
              arrowEdge: GlassPopoverArrowEdge.leading,
              maxWidth: 160,
              title: 'RTL Tip',
              child: const SizedBox(width: 44, height: 44),
            ),
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();

      final container = tester.widget<GlassContainer>(
        find.byType(GlassContainer),
      );
      expect(container.shape, isA<LiquidArrowedRoundedSuperellipse>());
      final arrowed = container.shape as LiquidArrowedRoundedSuperellipse;
      // In RTL, leading edge is physical right.
      expect(arrowed.arrowDirection, AxisDirection.right);
    });

    testWidgets(
        'renders across all quality tiers, dark mode, and reduce motion',
        (tester) async {
      for (final quality in GlassQuality.values) {
        for (final brightness in Brightness.values) {
          final controller = GlassTipController();
          await tester.pumpWidget(
            _wrapApp(
              brightness: brightness,
              disableAnimations: quality == GlassQuality.minimal,
              highContrast: quality == GlassQuality.minimal,
              Center(
                child: GlassTip(
                  controller: controller,
                  quality: quality,
                  title: 'Tier $quality',
                  message: 'Brightness $brightness',
                  actions: [
                    GlassTipAction(label: 'OK', onPressed: () {}),
                  ],
                  child: const SizedBox(width: 44, height: 44),
                ),
              ),
            ),
          );

          controller.show();
          await tester.pump();
          await tester.pump();
          await tester.pumpAndSettle();

          expect(find.text('Tier $quality'), findsOneWidget);
          expect(tester.takeException(), isNull);

          controller.dismiss();
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets('dismisses immediately when enclosing route pushes a new page',
        (tester) async {
      final controller = GlassTipController();
      late BuildContext pageContext;
      bool dismissed = false;

      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) {
              pageContext = context;
              return Center(
                child: GlassTip(
                  controller: controller,
                  title: 'Route Tip',
                  onDismiss: () => dismissed = true,
                  child: const SizedBox(width: 44, height: 44),
                ),
              );
            },
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Route Tip'), findsOneWidget);

      Navigator.of(pageContext).push(
        CupertinoPageRoute<void>(
          builder: (_) => const CupertinoPageScaffold(
            child: Center(child: Text('Next Route')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(dismissed, isTrue);
      expect(find.text('Route Tip'), findsNothing);
    });
  });

  group('GlassTip.inline (TipView)', () {
    testWidgets(
        'renders inline card in glass and inherited solid surface styles',
        (tester) async {
      bool dismissed = false;
      int actionTaps = 0;

      await tester.pumpWidget(
        _wrapApp(
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                GlassTip.inline(
                  icon: const Icon(CupertinoIcons.tag_fill),
                  title: 'Organize with Tags',
                  message: 'Group related items together.',
                  actions: [
                    GlassTipAction(
                      label: 'Add Tag',
                      onPressed: () => actionTaps++,
                    ),
                  ],
                  onDismiss: () => dismissed = true,
                ),
                const SizedBox(height: 16),
                InheritedGlassSurfaceStyle(
                  surfaceStyle: GlassSurfaceStyle.solid,
                  child: const GlassTip.inline(
                    title: 'Solid Inherited Tip',
                    arrowEdge: GlassPopoverArrowEdge.bottom,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Organize with Tags'), findsOneWidget);
      expect(find.text('Solid Inherited Tip'), findsOneWidget);
      // Only the glass inline tip creates a GlassContainer; solid tip uses zero shaders.
      expect(find.byType(GlassContainer), findsOneWidget);

      await tester.tap(find.text('Add Tag'));
      await tester.pumpAndSettle();
      expect(actionTaps, 1);
      expect(dismissed, isTrue);
      expect(find.text('Organize with Tags'), findsNothing);
    });

    testWidgets('inline tip supports optional arrowEdge in glass mode',
        (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const Padding(
            padding: EdgeInsets.all(16),
            child: GlassTip.inline(
              title: 'Arrowed Inline Tip',
              message: 'Points to control below.',
              arrowEdge: GlassPopoverArrowEdge.bottom,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = tester.widget<GlassContainer>(
        find.byType(GlassContainer),
      );
      expect(container.shape, isA<LiquidArrowedRoundedSuperellipse>());
      final shape = container.shape as LiquidArrowedRoundedSuperellipse;
      expect(shape.arrowDirection, AxisDirection.down);
    });

    testWidgets('close button exposes 44x44 minimum hit target',
        (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const Padding(
            padding: EdgeInsets.all(16),
            child: GlassTip.inline(
              title: 'Accessible Tip',
              closeSemanticLabel: 'Dismiss tip',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final closeFinder = find.bySemanticsLabel('Dismiss tip');
      expect(closeFinder, findsOneWidget);
      final size = tester.getSize(closeFinder);
      expect(size.width, greaterThanOrEqualTo(44.0));
      expect(size.height, greaterThanOrEqualTo(44.0));
    });
  });

  group('GlassTipAction value equality', () {
    test('equality and hashCode match fields', () {
      void cb() {}
      final a =
          GlassTipAction(label: 'Learn More', onPressed: cb, isPrimary: true);
      final b =
          GlassTipAction(label: 'Learn More', onPressed: cb, isPrimary: true);
      final c = GlassTipAction(label: 'Other', onPressed: cb);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });
}

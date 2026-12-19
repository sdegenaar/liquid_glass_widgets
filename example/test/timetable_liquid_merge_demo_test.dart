import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets_example/demos/timetable_liquid_merge_demo.dart';

void main() {
  void setPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  /// Advances frames smoothly without blocking on the repeating ambient aurora
  /// animation controller.
  Future<void> pumpFrames(
    WidgetTester tester, [
    Duration total = const Duration(milliseconds: 650),
  ]) async {
    const step = Duration(milliseconds: 25);
    final count = (total.inMilliseconds / step.inMilliseconds).ceil();
    for (var i = 0; i < count; i++) {
      await tester.pump(step);
    }
  }

  Widget buildApp({
    TimetableSurfaceMode initialMode = TimetableSurfaceMode.glassDark,
  }) {
    return LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: TimetableLiquidMergeApp(initialSurfaceMode: initialMode),
    );
  }

  testWidgets(
      'mounts in Dark Liquid Glass mode with Monday schedule and hero banner',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 300));

    expect(find.text('Timetable'), findsOneWidget);
    expect(find.text('Next upcoming class'), findsOneWidget);
    expect(find.text('Product Design'), findsNWidgets(2)); // hero pill + row
    expect(find.text('8-9AM'), findsOneWidget);
    expect(find.text('Room 304'), findsOneWidget);
    expect(find.text('Product Management'), findsOneWidget);
    expect(find.text('BREAK 15M'), findsOneWidget);
    expect(find.text('Human Computer Interaction'), findsOneWidget);
  });

  testWidgets(
      'scroll merges slabs, condenses calendar into header pill, and restores rest cleanly',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 200));

    expect(find.text('Next upcoming class'), findsOneWidget);
    expect(find.text('MON 5'), findsNothing);

    // Stage 1 + Stage 2: drag through liquid merge AND calendar condense (>228 pt).
    final gesture = await tester.startGesture(const Offset(195, 520));
    await gesture.moveBy(const Offset(0, -90)); // mid-merge meniscus/teardrops
    await tester.pump(const Duration(milliseconds: 50));
    await gesture
        .moveBy(const Offset(0, -180)); // past merge + condensed header
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await pumpFrames(tester);

    // Hero banner is hidden and condensed active-day pill appears in nav bar.
    expect(find.text('Next upcoming class'), findsNothing);
    expect(find.text('MON 5'), findsOneWidget);
    expect(find.text('Usability Testing'), findsOneWidget);

    // Scroll all the way back down to rest — must NOT remount or lose hero!
    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, 380),
    );
    await pumpFrames(tester);

    expect(find.text('Next upcoming class'), findsOneWidget);
    expect(find.text('MON 5'), findsNothing);
    expect(find.text('New Class'), findsOneWidget);
  });

  testWidgets('tapping another weekday switches the schedule and hero entry',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 200));

    await tester.tap(find.text('TUE'));
    await pumpFrames(tester);

    expect(find.text('Visual Systems'), findsNWidgets(2));
    expect(find.text('Creative Coding'), findsOneWidget);
    expect(find.text('Product Management'), findsNothing);
  });

  testWidgets('swiping a row right pins it as Next upcoming class',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 200));

    // Swipe right on Product Management to reveal leading actions.
    await tester.drag(
      find.text('Product Management'),
      const Offset(180, 0),
    );
    await pumpFrames(tester);

    expect(find.text('Next Up'), findsOneWidget);
    await tester.tap(find.text('Next Up'));
    await pumpFrames(tester);

    // Hero banner now displays Product Management with PINNED indicator.
    expect(find.text('PINNED'), findsOneWidget);
    expect(find.text('Product Management'), findsNWidgets(2));
    expect(find.text('Room 210'), findsOneWidget);
  });

  testWidgets('swiping a row left skips it and Undo restores it',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 200));

    // Swipe left on Product Management to reveal trailing actions.
    await tester.drag(
      find.text('Product Management'),
      const Offset(-180, 0),
    );
    await pumpFrames(tester);

    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await pumpFrames(tester);

    expect(find.text('Product Management'), findsNothing);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await pumpFrames(tester);

    expect(find.text('Product Management'), findsOneWidget);
  });

  testWidgets(
      'studio GlassMenu morphs open, switches modes and viscosity submenu cleanly',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 200));

    final menuTrigger = find.ancestor(
      of: find.byIcon(CupertinoIcons.sparkles),
      matching: find.byType(GlassButton),
    );

    await tester.tap(menuTrigger);
    await pumpFrames(tester);

    expect(find.text('Ambient Backdrop'), findsOneWidget);
    expect(find.text('SURFACE MATERIAL'), findsOneWidget);
    expect(find.text('Dark Glass'), findsOneWidget);
    expect(find.text('Clear Crystal'), findsOneWidget);
    expect(find.text('Light Glass'), findsOneWidget);
    expect(find.text('Matte Editorial'), findsOneWidget);
    expect(find.text('Liquid Viscosity'), findsOneWidget);
    expect(find.text('Snap to Detents'), findsOneWidget);

    // Switch to Clear crystal Liquid Glass (menu collapses cleanly back to trigger).
    await tester.tap(find.text('Clear Crystal'));
    await pumpFrames(tester);
    expect(find.text('Clear Crystal'), findsNothing);

    // Re-open menu and open the receding Liquid Viscosity submenu card.
    await tester.tap(menuTrigger);
    await pumpFrames(tester);
    await tester.tap(find.text('Liquid Viscosity'));
    await pumpFrames(tester);
    expect(find.text('Crisp'), findsOneWidget);
    expect(find.text('Syrupy'), findsOneWidget);
    await tester.tap(find.text('Syrupy'));
    await pumpFrames(tester);

    // Switch to Matte Editorial, then to Light Glass.
    await tester.tap(menuTrigger);
    await pumpFrames(tester);
    await tester.tap(find.text('Matte Editorial'));
    await pumpFrames(tester);

    await tester.tap(menuTrigger);
    await pumpFrames(tester);
    await tester.tap(find.text('Light Glass'));
    await pumpFrames(tester);

    // Scrub through the real Liquid Glass merge in Light mode.
    final gesture = await tester.startGesture(const Offset(195, 520));
    await gesture.moveBy(const Offset(0, -68));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await pumpFrames(tester);

    expect(find.text('Timetable'), findsOneWidget);
  });

  testWidgets('floating + trigger morphs open Add Class sheet and adds entry',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(buildApp());
    await pumpFrames(tester, const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(CupertinoIcons.add));
    await pumpFrames(tester, const Duration(milliseconds: 800));

    expect(find.text('Add to Timetable'), findsOneWidget);

    // Verify pinned iOS 27 sheet header: concentric 44×44 Liquid Glass close
    // button with native press growth (inflates rather than shrinking).
    final closeFinder = find.ancestor(
      of: find.byIcon(CupertinoIcons.xmark),
      matching: find.byType(GlassIconButton),
    );
    expect(closeFinder, findsOneWidget);
    expect(tester.getSize(closeFinder), equals(const Size(44, 44)));
    final closeButton = tester.widget<GlassIconButton>(closeFinder);
    expect(closeButton.surfaceStyle, equals(GlassSurfaceStyle.glass));
    expect(closeButton.interactionScale, isNull);
    expect(find.byIcon(CupertinoIcons.checkmark_alt), findsOneWidget);

    await tester.tap(find.text('Add to Timetable'));
    await pumpFrames(tester, const Duration(milliseconds: 800));

    // Scroll down to verify the newly added custom class is in the schedule.
    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, -320),
    );
    await pumpFrames(tester);

    expect(find.text('Liquid Optics Studio'), findsOneWidget);
  });

  testWidgets(
      'TimetableLiquidMergeDemo mounts inside existing CupertinoApp, closes sheet cleanly, and pauses ticker in Matte mode',
      (tester) async {
    setPhoneViewport(tester);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        theme: const GlassThemeData.ios27(),
        child: CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoPageScaffold(
              child: Center(
                child: CupertinoButton(
                  onPressed: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => const TimetableLiquidMergeDemo(
                        initialSurfaceMode: TimetableSurfaceMode.editorialMatte,
                      ),
                    ),
                  ),
                  child: const Text('Launch Timetable'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Launch Timetable'));
    // In Matte Editorial mode, the ambient aurora ticker is paused so
    // pumpAndSettle completes cleanly without hanging!
    await tester.pumpAndSettle();
    expect(find.text('Timetable'), findsOneWidget);

    // Open Add Class sheet, dismiss via × — TextEditingControllers stay alive
    // through the closing morph and dispose cleanly on unmount.
    await tester.tap(find.byIcon(CupertinoIcons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    expect(find.text('Add to Timetable'), findsNothing);

    // Top-left back button at rest pops cleanly back to the launcher.
    await tester.tap(find.byIcon(CupertinoIcons.back));
    await tester.pumpAndSettle();
    expect(find.text('Launch Timetable'), findsOneWidget);
  });
}

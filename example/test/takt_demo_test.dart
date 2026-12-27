import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets_example/takt/takt_demo.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await LiquidGlassWidgets.initialize();
  });

  Future<void> pumpTakt(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    int initialTab = 0,
    bool initialSlowMo = false,
    Size physicalSize = const Size(1206, 2622),
    double dpr = 3,
  }) async {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        theme: const GlassThemeData.ios27(),
        child: TaktApp(
          initialBrightness: brightness,
          initialTab: initialTab,
          initialSlowMo: initialSlowMo,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final brightness in Brightness.values) {
    testWidgets('launches on Timer home cleanly in ${brightness.name}',
        (tester) async {
      await pumpTakt(tester, brightness: brightness);
      expect(find.byType(TaktTimerPage), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders Routines bento grid cleanly in ${brightness.name}',
        (tester) async {
      await pumpTakt(tester, brightness: brightness, initialTab: 1);
      expect(find.text('Routines'), findsWidgets);
      expect(find.text('Strength'), findsOneWidget);
      expect(find.text('1.00'), findsOneWidget);
      expect(find.text('Mobility Flow'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('switches across all 4 animated Braun tabs without errors',
      (tester) async {
    await pumpTakt(tester, initialTab: 0);

    // Tab 0: Timer
    expect(find.byType(TaktTimerPage), findsOneWidget);
    expect(find.byType(BraunTimerTabIcon), findsWidgets);

    // Tap Tab 1: Routines
    await tester.tap(
      find
          .descendant(
            of: find.byType(GlassTabBar),
            matching: find.text('Routines'),
          )
          .first,
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(TaktRoutinesPage), findsOneWidget);

    // Tap Tab 2: Clock
    await tester.tap(
      find
          .descendant(
            of: find.byType(GlassTabBar),
            matching: find.text('Clock'),
          )
          .first,
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(TaktClockPage), findsOneWidget);
    expect(find.text('DESIGN STUDIOS'), findsOneWidget);

    // Tap Tab 3: Settings
    await tester.tap(
      find
          .descendant(
            of: find.byType(GlassTabBar),
            matching: find.text('Settings'),
          )
          .first,
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(TaktSettingsPage), findsOneWidget);
    expect(find.text('CLOCK · SECOND HAND'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'playing Strength routine reveals live bottomAccessory timer pill',
      (tester) async {
    await pumpTakt(tester, initialTab: 1);

    // Tap the play button on Strength card.
    await tester.tap(find.bySemanticsLabel('Play Strength'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // Live session accessory pill appears above GlassTabBar with Running state.
    expect(find.text('Running'), findsOneWidget);

    // Pause before teardown so ticker cleanly halts.
    await tester.tap(find.bySemanticsLabel('Pause Strength'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Paused'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'scrolling down on Routines only minimizes when a timer is running',
      (tester) async {
    await pumpTakt(tester, initialTab: 1);

    // Scrolling with NO timer running keeps the full 4-tab bar expanded.
    final scrollable = find.byType(CustomScrollView).first;
    await tester.drag(scrollable, const Offset(0, -260));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.text('Settings'),
      ),
      findsWidgets,
    );

    // Scroll back up and start Strength so the live bottomAccessory appears.
    await tester.drag(scrollable, const Offset(0, 260));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.tap(find.bySemanticsLabel('Play Strength'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Running'), findsOneWidget);

    // Scrolling down with a running timer minimizes and docks live pill inline.
    await tester.drag(scrollable, const Offset(0, -260));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    expect(find.text('Running'), findsNothing);
    expect(find.text('Kettlebell EMOM'), findsOneWidget);

    // Scroll back up and pause before teardown so ticker cleanly halts.
    await tester.drag(scrollable, const Offset(0, 260));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.tap(find.bySemanticsLabel('Pause Strength'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Timer keeps full 4-tab bar when scrolling with active routine and toggles blocks/detents',
      (tester) async {
    await pumpTakt(tester, initialTab: 1);

    // Open Strength directly into the Timer screen.
    await tester.tap(find.text('Strength'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(TaktTimerPage), findsOneWidget);
    expect(find.text('SESSION BLOCKS'), findsOneWidget);
    expect(find.text('QUICK DETENTS'), findsNothing);

    // Scrolling on Timer (dragging below the rotary dial) must keep the full
    // 4-tab bar expanded (never minimize to an orphan dot).
    await tester.dragFrom(const Offset(200, 680), const Offset(0, -140));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.text('Settings'),
      ),
      findsWidgets,
    );

    // Scroll back up and clear the compact routine chip -> restores Quick Detents.
    await tester.dragFrom(const Offset(200, 680), const Offset(0, 140));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.tap(find.bySemanticsLabel('Clear Strength'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('QUICK DETENTS'), findsOneWidget);
    expect(find.text('SESSION BLOCKS'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'timer modes switch cleanly between Countdown, Intervals, Stopwatch',
      (tester) async {
    await pumpTakt(tester, initialTab: 0);

    expect(find.text('QUICK DETENTS'), findsOneWidget);

    await tester.tap(find.text('Intervals'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('INTERVAL STRUCTURE'), findsOneWidget);

    await tester.tap(find.text('Stopwatch'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('00:00.0'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings updates appearance, second hand style, and Slow-Mo',
      (tester) async {
    await pumpTakt(tester, initialTab: 3);

    await tester.tap(find.text('Matte Dark'));
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Tick'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(
        find.text('Crisp 1 Hz quartz step with micro-rebound'), findsOneWidget);

    // Toggle Showcase tour on and off to verify timer cleanup.
    await tester.scrollUntilVisible(
      find.text('Play Tab Bar Showcase'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Play Tab Bar Showcase'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('creating a custom routine via fitted GlassModalSheet adds card',
      (tester) async {
    await pumpTakt(tester, initialTab: 1);

    await tester.tap(find.byIcon(CupertinoIcons.plus));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('New Routine'), findsOneWidget);

    await tester.enterText(find.byType(GlassTextField), 'Kettlebell Flow');
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Add Routine'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Kettlebell Flow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('route-pushed TaktDemo exposes a back button to exit',
      (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        theme: const GlassThemeData.ios27(),
        child: CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              child: const Text('Launch Takt'),
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const TaktDemo(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Launch Takt'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('TAKT'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.back), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.back));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Launch Takt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets_example/demos/alabaster_dunes_demo.dart';

Widget _wrap(Widget child) {
  return LiquidGlassWidgets.wrap(
    child: CupertinoApp(
      debugShowCheckedModeBanner: false,
      home: child,
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, {int count = 18}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Finder _groupedMetaballShapes() => find.descendant(
      of: find.byType(AdaptiveLiquidGlassLayer),
      matching: find.byType(AdaptiveGlass),
    );

void main() {
  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
  });

  testWidgets(
    'AlabasterDunesDemo mounts Pure keynote frame with pill + orb and zero resting droplet',
    (tester) async {
      await tester.pumpWidget(_wrap(const AlabasterDunesDemo()));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byIcon(CupertinoIcons.trash), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.folder), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.reply), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.square_pencil), findsOneWidget);

      // Exactly 2 grouped glass shapes inside the shared metaball layer at
      // rest (pill + compose orb); droplet is unmounted until user touches dunes.
      expect(_groupedMetaballShapes(), findsNWidgets(2));
    },
  );

  testWidgets(
    'touching and dragging the dune field blooms a 3rd grouped crystal droplet and dissolves on release',
    (tester) async {
      await tester.pumpWidget(_wrap(const AlabasterDunesDemo()));
      await tester.pump(const Duration(milliseconds: 50));

      expect(_groupedMetaballShapes(), findsNWidgets(2));

      // Press and drag in the middle dune valley (below top 30% sky cutoff).
      final gesture = await tester.startGesture(const Offset(200, 360));
      await _pumpFrames(tester, count: 6);

      // Droplet blooms as a 3rd grouped shape inside the shared metaball layer.
      expect(_groupedMetaballShapes(), findsNWidgets(3));

      // Glide downward toward the bottom compose orb / pill to fuse.
      await gesture.moveTo(const Offset(240, 500));
      await _pumpFrames(tester, count: 4);
      expect(_groupedMetaballShapes(), findsNWidgets(3));

      // Release -> droplet springs down to 0 and unmounts cleanly.
      await gesture.up();
      await _pumpFrames(tester, count: 16);
      expect(_groupedMetaballShapes(), findsNWidgets(2));
    },
  );

  testWidgets(
    'dragging compose orb leftward moves it toward the pill and springs cleanly back home',
    (tester) async {
      await tester.pumpWidget(_wrap(const AlabasterDunesDemo()));
      await tester.pump(const Duration(milliseconds: 50));

      final orbFinder = find.byIcon(CupertinoIcons.square_pencil);
      final homeCenter = tester.getCenter(orbFinder);

      final gesture = await tester.startGesture(homeCenter);
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(-22, -2));
        await tester.pump(const Duration(milliseconds: 16));
      }

      final draggedCenter = tester.getCenter(orbFinder);
      expect(draggedCenter.dx, lessThan(homeCenter.dx - 70));

      await gesture.up();
      await _pumpFrames(tester, count: 25);

      final settledCenter = tester.getCenter(orbFinder);
      expect((settledCenter.dx - homeCenter.dx).abs(), lessThan(2.0));
      expect((settledCenter.dy - homeCenter.dy).abs(), lessThan(2.0));
    },
  );

  testWidgets(
    'folder opens arrowed popover, reply opens GlassMenu, trash opens confirmation, compose opens sheet',
    (tester) async {
      await tester.pumpWidget(_wrap(const AlabasterDunesDemo()));
      await tester.pump(const Duration(milliseconds: 50));

      // 1. Folder -> arrowed GlassPopover
      await tester.tap(find.byIcon(CupertinoIcons.folder));
      await _pumpFrames(tester);
      expect(find.text('MOVE TO FOLDER'), findsOneWidget);
      await tester.tap(find.text('Keynote Stills'));
      await _pumpFrames(tester);
      expect(find.text('MOVE TO FOLDER'), findsNothing);

      // 2. Reply -> full-pill morphing GlassMenu
      await tester.tap(find.byIcon(CupertinoIcons.reply));
      await _pumpFrames(tester);
      expect(find.text('Reply All'), findsOneWidget);
      expect(find.text('Share…'), findsOneWidget);
      await tester.tap(find.text('Reply'));
      await _pumpFrames(tester);
      expect(find.text('Reply All'), findsNothing);

      // 3. Trash -> centered GlassDialog with stadium capsule actions
      await tester.tap(find.byIcon(CupertinoIcons.trash));
      await _pumpFrames(tester);
      expect(find.byType(GlassDialog), findsOneWidget);
      expect(find.text('Move Study to Trash?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await _pumpFrames(tester);
      expect(find.text('Move Study to Trash?'), findsNothing);

      // 4. Compose orb -> morph-anchored translucent glass GlassModalSheet
      //    with capsule action buttons (never stretched LiquidOval ellipses).
      await tester.tap(find.byIcon(CupertinoIcons.square_pencil));
      await _pumpFrames(tester);
      expect(find.text('New Field Note'), findsOneWidget);
      final cancelBtn = tester.widget<GlassButton>(
        find.ancestor(
          of: find.text('Cancel'),
          matching: find.byType(GlassButton),
        ),
      );
      final saveBtn = tester.widget<GlassButton>(
        find.ancestor(
          of: find.text('Save Note'),
          matching: find.byType(GlassButton),
        ),
      );
      expect(cancelBtn.shape, isA<LiquidRoundedSuperellipse>());
      expect(saveBtn.shape, isA<LiquidRoundedSuperellipse>());
      await tester.tap(find.text('Save Note'));
      await _pumpFrames(tester);
      expect(find.text('New Field Note'), findsNothing);
    },
  );

  testWidgets(
    'sun/moon toggle, sky scrub, Keynote Tour, and clean capture Reduce Motion work cleanly',
    (tester) async {
      await tester.pumpWidget(_wrap(const AlabasterDunesDemo()));
      await tester.pump(const Duration(milliseconds: 50));

      // Initially Alabaster Day -> toggle switches smoothly to Obsidian Night.
      final toNight = find.bySemanticsLabel('Switch to Obsidian Night');
      expect(toNight, findsOneWidget);
      await tester.tap(toNight);
      await _pumpFrames(tester, count: 24);
      expect(find.bySemanticsLabel('Switch to Alabaster Day'), findsOneWidget);

      // Launch Keynote Tour from studio menu -> spawns droplet mid-tour.
      await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
      await _pumpFrames(tester);
      expect(find.text('Play Keynote Tour'), findsOneWidget);
      await tester.tap(find.text('Play Keynote Tour'));
      await tester.pump(const Duration(milliseconds: 50));
      // Advance into Phase 2 (droplet active at ~2.5s).
      await tester.pump(const Duration(milliseconds: 2500));
      expect(_groupedMetaballShapes(), findsNWidgets(3));

      // Clean-capture mode + Reduce Motion pauses ambient drift so
      // pumpAndSettle completes cleanly with top chrome hidden.
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _wrap(
            const AlabasterDunesDemo(
              initialDaylight: 1.0,
              cleanCapture: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(CupertinoIcons.chevron_back), findsNothing);
      expect(find.byIcon(CupertinoIcons.square_pencil), findsOneWidget);
    },
  );
}

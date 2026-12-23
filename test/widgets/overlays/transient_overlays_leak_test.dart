// Batch 1 zero-defect memory & resource leak regression suite for transient
// overlays: GlassPopover (standard & arrowed), GlassMenu (root, layered
// submenus, closeDelay, keyboard activation), GlassContextMenu, GlassTip
// (popover & inline), GlassEditMenu, GlassDialog & showGlassConfirmationDialog
// (unanchored & morph-anchored), GlassFullScreenCover (imperative &
// declarative), GlassTextMagnifier, and GlassToast.
//
// Every test opts into strict leak tracking (`allNotDisposed: true`) with zero
// ignored classes and exercises normal open/close, mid-animation dismiss,
// route pop while open, and parent unmount while open.

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

LeakTesting get _strictLeakTesting =>
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

Widget _app(
  Widget home, {
  GlassThemeData? theme,
  Brightness brightness = Brightness.light,
}) {
  return GlassTheme(
    data: theme ?? const GlassThemeData.ios27(),
    child: CupertinoApp(
      theme: CupertinoThemeData(brightness: brightness),
      home: CupertinoPageScaffold(child: home),
    ),
  );
}

Future<void> _tearDownTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  // Process-wide 1x1 stand-in images, built once for the app's life. Built
  // here, before any test is tracked, so they are not counted as leaks.
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  // ===========================================================================
  // 1. GlassPopover (standard + arrowed)
  // ===========================================================================
  group('GlassPopover leaks', () {
    testWidgets(
      'standard popover: open/close, mid-open dismiss, mid-close reopen, and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final controller = GlassPopoverController();

        await tester.pumpWidget(
          _app(
            Center(
              child: GlassPopover(
                controller: controller,
                trigger: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(child: Text('Open')),
                ),
                contentBuilder: (_, close) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Popover Body'),
                      CupertinoButton(
                        onPressed: close,
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Normal open -> barrier dismiss.
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Popover Body'), findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Popover Body'), findsNothing);

        // Open -> mid-open dismiss -> mid-close reopen -> close.
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        controller.close();
        await tester.pump(const Duration(milliseconds: 60));
        controller.open();
        await tester.pump(const Duration(milliseconds: 80));
        controller.close();
        await tester.pumpAndSettle();

        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'standard popover: route pop while open and parent unmount mid-open',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final controller = GlassPopoverController();

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              home: CupertinoPageScaffold(
                child: Builder(
                  builder: (context) => Center(
                    child: CupertinoButton(
                      onPressed: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => CupertinoPageScaffold(
                            child: Center(
                              child: GlassPopover(
                                controller: controller,
                                trigger: const Text('Trigger'),
                                contentBuilder: (_, __) => const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text('Route Popover'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      child: const Text('Push'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();

        // Open popover and pop its hosting route mid-animation.
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.text('Route Popover'), findsNothing);

        // Push again, open popover, and tear down whole tree pre-measurement.
        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();
        controller.open();
        await tester.pump();
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'arrowed popover: open/close, mid-open dismiss, route pop, and parent unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final controller = GlassPopoverController();

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              home: CupertinoPageScaffold(
                child: Builder(
                  builder: (context) => Center(
                    child: CupertinoButton(
                      onPressed: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => CupertinoPageScaffold(
                            child: Center(
                              child: GlassPopover(
                                controller: controller,
                                showArrow: true,
                                arrowEdge: GlassPopoverArrowEdge.bottom,
                                trigger: const Text('ArrowTrigger'),
                                contentBuilder: (_, __) => const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text('Arrowed Body'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      child: const Text('Push'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();

        // Normal open -> settle -> dismiss.
        await tester.tap(find.text('ArrowTrigger'));
        await tester.pumpAndSettle();
        expect(find.text('Arrowed Body'), findsOneWidget);
        controller.close();
        await tester.pumpAndSettle();
        expect(find.text('Arrowed Body'), findsNothing);

        // Mid-open dismiss, then route pop while open.
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        controller.close();
        await tester.pump(const Duration(milliseconds: 30));
        controller.open();
        await tester.pump(const Duration(milliseconds: 50));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // Push again, open arrowed popover, and unmount parent mid-spring.
        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        await _tearDownTree(tester);
      },
    );
  });

  // ===========================================================================
  // 2. GlassMenu (root, layered submenus, closeDelay, keyboard activation)
  // ===========================================================================
  group('GlassMenu leaks', () {
    testWidgets(
      'root menu: open/close, mid-open dismiss, route pop, and parent unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final controller = GlassMenuController();

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              home: CupertinoPageScaffold(
                child: Builder(
                  builder: (context) => Center(
                    child: CupertinoButton(
                      onPressed: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => CupertinoPageScaffold(
                            child: Center(
                              child: GlassMenu(
                                controller: controller,
                                trigger: const Text('MenuTrigger'),
                                items: [
                                  GlassMenuItem(
                                    title: 'Action 1',
                                    onTap: () {},
                                  ),
                                  GlassMenuItem(
                                    title: 'Action 2',
                                    onTap: () {},
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      child: const Text('Push'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();

        // Open -> settle -> barrier dismiss.
        await tester.tap(find.text('MenuTrigger'));
        await tester.pumpAndSettle();
        expect(find.text('Action 1'), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Mid-open dismiss -> mid-close reopen -> route pop.
        controller.open();
        await tester.pump(const Duration(milliseconds: 50));
        controller.close();
        await tester.pump(const Duration(milliseconds: 40));
        controller.open();
        await tester.pump(const Duration(milliseconds: 60));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // Push again, open menu, and unmount parent mid-open.
        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();
        controller.open();
        await tester.pump(const Duration(milliseconds: 60));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'layered submenus: depth-2 push/pop and parent unmount mid-submenu morph',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final controller = GlassMenuController();

        await tester.pumpWidget(
          _app(
            Center(
              child: GlassMenu(
                controller: controller,
                trigger: const Text('OpenSubmenu'),
                items: [
                  GlassMenuItem(
                    title: 'Level 1',
                    onTap: () {},
                    submenu: [
                      GlassMenuItem(
                        title: 'Level 2',
                        onTap: () {},
                        submenu: [
                          GlassMenuItem(title: 'Leaf Action', onTap: () {}),
                        ],
                      ),
                    ],
                  ),
                  GlassMenuItem(title: 'Other', onTap: () {}),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        controller.open();
        await tester.pumpAndSettle();

        // Push depth 1 and depth 2 submenus.
        await tester.tap(find.text('Level 1'));
        await tester.pumpAndSettle();
        expect(controller.submenuDepth, 1);

        await tester.tap(find.text('Level 2').last);
        await tester.pumpAndSettle();
        expect(controller.submenuDepth, 2);
        expect(find.text('Leaf Action'), findsOneWidget);

        // Pop depth 2 via Escape, then unmount mid-pop of depth 1.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(controller.submenuDepth, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 80));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'closeDelay and keyboard activation leave zero pending timers on unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final controller = GlassMenuController();
        var tapped = false;

        await tester.pumpWidget(
          _app(
            Center(
              child: GlassMenu(
                controller: controller,
                trigger: const Text('DelayedMenu'),
                items: [
                  GlassMenuItem(
                    title: 'Delayed Item',
                    closeDelay: const Duration(milliseconds: 400),
                    onTap: () => tapped = true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        controller.open();
        await tester.pumpAndSettle();

        // Tap item with closeDelay, then immediately unmount before 400 ms.
        await tester.tap(find.text('Delayed Item'));
        await tester.pump(const Duration(milliseconds: 20));
        expect(tapped, isTrue);
        await _tearDownTree(tester);

        // Keyboard activate a GlassMenuItem, then immediately unmount before
        // the 100 ms press-pulse timer fires.
        var keyActivated = false;
        await tester.pumpWidget(
          _app(
            Center(
              child: GlassMenuItem(
                title: 'Keyboard Item',
                onTap: () => keyActivated = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(keyActivated, isTrue);
        await _tearDownTree(tester);
      },
    );
  });

  // ===========================================================================
  // 3. GlassContextMenu & showGlassContextMenu
  // ===========================================================================
  group('GlassContextMenu leaks', () {
    testWidgets(
      'secondary-tap open/close, mid-open pop, and parent unmount while open',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              home: CupertinoPageScaffold(
                child: Center(
                  child: GlassContextMenu(
                    actions: [
                      GlassContextMenuAction(
                        icon: const Icon(CupertinoIcons.share),
                        onPressed: () {},
                        child: const Text('Share'),
                      ),
                      GlassContextMenuAction(
                        icon: const Icon(CupertinoIcons.trash),
                        isDestructive: true,
                        onPressed: () {},
                        child: const Text('Delete'),
                      ),
                    ],
                    child: const SizedBox(
                      width: 180,
                      height: 48,
                      child: Center(child: Text('Row Target')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Right-click (secondary tap) -> settle -> dismiss via action.
        final center = tester.getCenter(find.text('Row Target'));
        final secondary = await tester.startGesture(
          center,
          buttons: kSecondaryMouseButton,
        );
        await secondary.up();
        await tester.pumpAndSettle();
        expect(find.text('Share'), findsOneWidget);

        await tester.tap(find.text('Share'));
        await tester.pumpAndSettle();
        expect(find.text('Share'), findsNothing);

        // Open again, pop mid-open animation.
        final secondary2 = await tester.startGesture(
          center,
          buttons: kSecondaryMouseButton,
        );
        await secondary2.up();
        await tester.pump(const Duration(milliseconds: 120));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // Open again and unmount whole tree while route is mid-animation.
        final secondary3 = await tester.startGesture(
          center,
          buttons: kSecondaryMouseButton,
        );
        await secondary3.up();
        await tester.pump(const Duration(milliseconds: 120));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'interactive long-press: cancel before commit timer and unmount mid-lift',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        var openedCount = 0;
        var dismissedCount = 0;

        await tester.pumpWidget(
          _app(
            Center(
              child: GlassContextMenu(
                onOpened: () => openedCount++,
                onDismissed: () => dismissedCount++,
                actions: [
                  GlassContextMenuAction(
                    onPressed: () {},
                    child: const Text('Copy'),
                  ),
                ],
                child: const SizedBox(
                  width: 180,
                  height: 48,
                  child: Center(child: Text('Hold Target')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Start interactive long-press lift (~200 ms) then release before the
        // 700 ms commit timer fires -> cancels _commitTimer and pops cleanly.
        final center = tester.getCenter(find.text('Hold Target'));
        final gesture = await tester.startGesture(center);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 50));
        expect(openedCount, 1);
        final earlyRelease = await tester.startGesture(center);
        await earlyRelease.up();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(dismissedCount, 1);
        expect(find.text('Copy'), findsNothing);

        // Start interactive long-press again, let it commit past 700 ms,
        // start dismiss via barrier tap, then unmount mid-close.
        final gestureCommit = await tester.startGesture(center);
        await tester.pump(const Duration(milliseconds: 200));
        expect(openedCount, 2);
        await tester.pump(const Duration(milliseconds: 600));
        await gestureCommit.up();
        await tester.pumpAndSettle();
        expect(dismissedCount, 1);
        expect(find.text('Copy'), findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 120));
        await _tearDownTree(tester);

        // Start interactive long-press with a custom previewBuilder and
        // unmount while _commitTimer is still active (verifies timer & route
        // cancellation on navigator teardown).
        await tester.pumpWidget(
          _app(
            Center(
              child: GlassContextMenu(
                previewBuilder: (_) => const SizedBox(
                  width: 220,
                  height: 140,
                  child: Center(child: Text('Custom Preview')),
                ),
                actions: [
                  GlassContextMenuAction(
                    onPressed: () {},
                    child: const Text('Copy'),
                  ),
                ],
                child: const SizedBox(
                  width: 180,
                  height: 48,
                  child: Center(child: Text('Hold Target 2')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final gesture2 = await tester.startGesture(
          tester.getCenter(find.text('Hold Target 2')),
        );
        await tester.pump(const Duration(milliseconds: 220));
        await _tearDownTree(tester);
        await gesture2.cancel();
      },
    );
  });

  // ===========================================================================
  // 4. GlassTip & GlassTip.inline
  // ===========================================================================
  group('GlassTip leaks', () {
    testWidgets(
      'popover tip (non-blocking in ScrollView + blocking): close, route pop, and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final controller = GlassTipController();
        final scrollController = ScrollController();

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              home: CupertinoPageScaffold(
                child: Builder(
                  builder: (context) => Center(
                    child: CupertinoButton(
                      onPressed: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => CupertinoPageScaffold(
                            child: SingleChildScrollView(
                              controller: scrollController,
                              child: SizedBox(
                                height: 1200,
                                child: Center(
                                  child: GlassTip(
                                    controller: controller,
                                    title: 'Tip Title',
                                    message: 'Tip body text',
                                    actions: [
                                      GlassTipAction(
                                        label: 'Got It',
                                        onPressed: () {},
                                      ),
                                    ],
                                    child: const Text('TipAnchor'),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      child: const Text('Push'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();

        // Show non-blocking hit-through tip -> scroll -> dismiss via action.
        controller.show();
        await tester.pumpAndSettle();
        expect(find.text('Tip Title'), findsOneWidget);

        scrollController.jumpTo(40);
        await tester.pump();
        await tester.tap(find.text('Got It'));
        await tester.pumpAndSettle();
        expect(find.text('Tip Title'), findsNothing);

        // Mid-open dismiss, then route pop while open.
        controller.show();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        controller.dismiss();
        await tester.pumpAndSettle();

        controller.show();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // Blocking tip unmounted while open mid-spring.
        await tester.pumpWidget(
          _app(
            Center(
              child: GlassTip(
                isVisible: true,
                backgroundInteraction: GlassTipBackgroundInteraction.disabled,
                title: 'Blocking Tip',
                child: const Text('Anchor'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _tearDownTree(tester);
        scrollController.dispose();
      },
    );

    testWidgets(
      'GlassTip.inline (plain & arrowed, glass & solid): toggle mid-AnimatedSize and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final controller = GlassTipController();

        await tester.pumpWidget(
          _app(
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassTip.inline(
                    controller: controller,
                    arrowEdge: GlassPopoverArrowEdge.top,
                    title: 'Inline Glass Tip',
                    message: 'Embedded tip copy',
                    actions: [
                      GlassTipAction(label: 'Action', onPressed: () {}),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GlassTip.inline(
                    surfaceStyle: GlassSurfaceStyle.solid,
                    title: 'Inline Solid Tip',
                    actions: [
                      GlassTipAction(label: 'OK', onPressed: () {}),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Inline Glass Tip'), findsOneWidget);

        // Dismiss mid-AnimatedSize and tear down.
        controller.dismiss();
        await tester.pump(const Duration(milliseconds: 60));
        await _tearDownTree(tester);
      },
    );
  });

  // ===========================================================================
  // 5. GlassEditMenu
  // ===========================================================================
  group('GlassEditMenu leaks', () {
    testWidgets(
      'open, overflow expand/collapse, paginate mode, and unmount mid-spring',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final items = [
          GlassEditMenuItem(label: 'Cut', onPressed: () {}),
          GlassEditMenuItem(label: 'Copy', onPressed: () {}),
          GlassEditMenuItem(label: 'Paste', onPressed: () {}),
          GlassEditMenuItem(label: 'Select All', onPressed: () {}),
          GlassEditMenuItem(label: 'Look Up', onPressed: () {}),
          GlassEditMenuItem(label: 'Translate', onPressed: () {}),
          GlassEditMenuItem(
            label: 'Delete',
            isDestructive: true,
            onPressed: () {},
          ),
        ];

        await tester.pumpWidget(
          _app(
            GlassEditMenu(
              anchors: const TextSelectionToolbarAnchors(
                primaryAnchor: Offset(200, 400),
              ),
              maxWidth: 240,
              items: items,
              onDismiss: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Expand into vertical overflow menu and collapse via Escape.
        await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
        await tester.pumpAndSettle();
        expect(find.text('Translate'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 60));

        // Swap to paginate mode mid-collapse, then unmount mid-open spring.
        await tester.pumpWidget(
          _app(
            GlassEditMenu(
              anchors: const TextSelectionToolbarAnchors(
                primaryAnchor: Offset(200, 400),
              ),
              maxWidth: 220,
              overflowMode: GlassEditMenuOverflowMode.paginate,
              items: items,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 40));
        await _tearDownTree(tester);
      },
    );
  });

  // ===========================================================================
  // 6. GlassDialog & showGlassConfirmationDialog
  // ===========================================================================
  group('GlassDialog & showGlassConfirmationDialog leaks', () {
    testWidgets(
      'GlassDialog.show (ios27 & classic): settle, mid-entrance pop, and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        for (final theme in const [
          GlassThemeData.ios27(),
          GlassThemeData.classic(),
        ]) {
          final navKey = GlobalKey<NavigatorState>();
          await tester.pumpWidget(
            GlassTheme(
              data: theme,
              child: CupertinoApp(
                navigatorKey: navKey,
                home: CupertinoPageScaffold(
                  child: Builder(
                    builder: (context) => Center(
                      child: CupertinoButton(
                        onPressed: () => GlassDialog.show<void>(
                          context: context,
                          title: 'Delete Item?',
                          message: 'Cannot be undone.',
                          barrierDismissible: true,
                          actions: [
                            GlassDialogAction(
                              label: 'Cancel',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            GlassDialogAction(
                              label: 'Delete',
                              isPrimary: true,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        child: const Text('ShowDialog'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Open -> settle -> close via button.
          await tester.tap(find.text('ShowDialog'));
          await tester.pumpAndSettle();
          expect(find.text('Delete Item?'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          // Open -> activate primary action via Return key (exercises
          // GlassDialogDefaultActionScope FocusScopeNode).
          await tester.tap(find.text('ShowDialog'));
          await tester.pumpAndSettle();
          expect(find.text('Delete Item?'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('Delete Item?'), findsNothing);

          // Open -> mid-entrance pop.
          await tester.tap(find.text('ShowDialog'));
          await tester.pump(const Duration(milliseconds: 60));
          navKey.currentState!.pop();
          await tester.pumpAndSettle();

          // Open -> tear down whole app mid-entrance.
          await tester.tap(find.text('ShowDialog'));
          await tester.pump(const Duration(milliseconds: 60));
          await _tearDownTree(tester);
        }
      },
    );

    testWidgets(
      'showGlassConfirmationDialog (unanchored & morph-anchored): settle, mid-open pop, and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              home: CupertinoPageScaffold(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Builder(
                      builder: (context) => CupertinoButton(
                        onPressed: () => showGlassConfirmationDialog<void>(
                          context: context,
                          title: 'Unanchored Confirm',
                          actions: [
                            GlassConfirmationDialogAction(
                              label: 'Proceed',
                              isPrimary: true,
                              onPressed: () {},
                            ),
                          ],
                        ),
                        child: const Text('OpenUnanchored'),
                      ),
                    ),
                    GlassMorphTrigger(
                      builder: (context, anchor) => CupertinoButton(
                        onPressed: () => showGlassConfirmationDialog<void>(
                          context: context,
                          morphFrom: anchor,
                          title: 'Anchored Confirm',
                          actions: [
                            GlassConfirmationDialogAction(
                              label: 'Discard',
                              isDestructive: true,
                              onPressed: () {},
                            ),
                          ],
                        ),
                        child: const Text('OpenAnchored'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Unanchored: open -> mid-entrance pop.
        await tester.tap(find.text('OpenUnanchored'));
        await tester.pump(const Duration(milliseconds: 60));
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 2. Anchored: open -> settle -> dismiss via action -> mid-bounce unmount.
        await tester.tap(find.text('OpenAnchored'));
        await tester.pumpAndSettle();
        expect(find.text('Anchored Confirm'), findsOneWidget);
        await tester.tap(find.text('Discard'));
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();

        // 3. Anchored: pop before frame-1 measurement completes.
        await tester.tap(find.text('OpenAnchored'));
        await tester.pump();
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 4. Anchored: unmount whole app mid-open morph.
        await tester.tap(find.text('OpenAnchored'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await _tearDownTree(tester);
      },
    );
  });

  // ===========================================================================
  // 7. GlassFullScreenCover (imperative & declarative)
  // ===========================================================================
  group('GlassFullScreenCover leaks', () {
    testWidgets(
      'showGlassFullScreenCover: open/close, spring-back, interrupted drag, swipe dismiss, and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => Center(
                child: CupertinoButton(
                  onPressed: () => showGlassFullScreenCover<void>(
                    context: context,
                    builder: (_) => const GlassFullScreenCover(
                      title: Text('Cover Title'),
                      dismissThreshold: 120.0,
                      child: Center(child: Text('Cover Content')),
                    ),
                  ),
                  child: const Text('OpenCover'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open -> close via xmark (disposes route slide CurvedAnimation).
        await tester.tap(find.text('OpenCover'));
        await tester.pumpAndSettle();
        expect(find.text('Cover Content'), findsOneWidget);
        await tester.tap(find.byIcon(CupertinoIcons.xmark));
        await tester.pumpAndSettle();
        expect(find.text('Cover Content'), findsNothing);

        // 2. Open -> swipe below threshold (spring-back) -> interrupt spring-back
        // with another drag -> swipe past threshold (dismissWithAnimation).
        await tester.tap(find.text('OpenCover'));
        await tester.pumpAndSettle();
        final center = tester.getCenter(find.text('Cover Title'));
        final g1 = await tester.startGesture(center);
        await g1.moveBy(const Offset(0, 40));
        await tester.pump();
        await g1.up();
        await tester.pump(const Duration(milliseconds: 50));

        // Interrupt mid-spring-back and swipe past threshold to dismiss.
        final g2 = await tester.startGesture(center);
        await g2.moveBy(const Offset(0, 180));
        await tester.pump();
        await g2.up();
        await tester.pumpAndSettle();
        expect(find.text('Cover Content'), findsNothing);

        // 3. Open -> start swipe dismiss -> unmount whole tree mid-animation.
        await tester.tap(find.text('OpenCover'));
        await tester.pumpAndSettle();
        final g3 = await tester.startGesture(center);
        await g3.moveBy(const Offset(0, 180));
        await tester.pump();
        await g3.up();
        await tester.pump(const Duration(milliseconds: 50));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'declarative .glassFullScreenCover: present/dismiss, same-frame cancel, and host unmount while Navigator stays mounted',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        var dismissCount = 0;

        Widget buildHarness({
          required bool mountHost,
          required bool isPresented,
        }) {
          return _app(
            mountHost
                ? const Center(child: Text('Host')).glassFullScreenCover(
                    isPresented: isPresented,
                    onDismiss: () => dismissCount++,
                    content: (_) => const Center(child: Text('Declarative')),
                  )
                : const Center(child: Text('Host Removed')),
          );
        }

        // 1. Flip isPresented true -> false before post-frame callback runs.
        await tester
            .pumpWidget(buildHarness(mountHost: true, isPresented: true));
        await tester.pumpWidget(
          buildHarness(mountHost: true, isPresented: false),
        );
        await tester.pumpAndSettle();
        expect(find.text('Declarative'), findsNothing);

        // 2. Present declaratively, then unmount ONLY the host while the root
        // Navigator stays mounted: the orphaned route must be removed & disposed.
        await tester
            .pumpWidget(buildHarness(mountHost: true, isPresented: true));
        await tester.pumpAndSettle();
        expect(find.text('Declarative'), findsOneWidget);

        await tester.pumpWidget(
          buildHarness(mountHost: false, isPresented: true),
        );
        await tester.pumpAndSettle();
        expect(find.text('Declarative'), findsNothing);
        expect(find.text('Host Removed'), findsOneWidget);
        expect(dismissCount, 0);

        await _tearDownTree(tester);
      },
    );
  });

  // ===========================================================================
  // 8. GlassTextMagnifier
  // ===========================================================================
  group('GlassTextMagnifier leaks', () {
    MagnifierInfo infoAt(Offset gesture, {Offset? caret}) {
      final c = caret ?? gesture;
      return MagnifierInfo(
        globalGesturePosition: gesture,
        caretRect: Rect.fromCenter(center: c, width: 2.0, height: 20.0),
        fieldBounds: const Rect.fromLTWH(20, 260, 360, 56),
        currentLineBoundaries:
            Rect.fromCenter(center: c, width: 320, height: 22),
      );
    }

    testWidgets(
      'MagnifierController show/hide, hideBelowThreshold, mid-entrance remove, and GlassTextField unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          final controller = MagnifierController();
          final info = ValueNotifier<MagnifierInfo>(
            infoAt(const Offset(200, 400)),
          );

          await tester.pumpWidget(
            _app(
              Builder(
                builder: (context) => Center(
                  child: CupertinoButton(
                    onPressed: () {
                      controller.show(
                        context: context,
                        builder: (_) => GlassTextMagnifier(
                          controller: controller,
                          magnifierInfo: info,
                        ),
                      );
                    },
                    child: const Text('ShowMagnifier'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Show -> settle -> drag past hideBelowThreshold -> hide & remove.
          await tester.tap(find.text('ShowMagnifier'));
          await tester.pumpAndSettle();
          expect(find.byType(RawMagnifier), findsOneWidget);

          info.value = infoAt(
            const Offset(200, 480),
            caret: const Offset(200, 400),
          );
          await tester.pumpAndSettle();
          expect(find.byType(RawMagnifier), findsNothing);
          controller.removeFromOverlay();
          await tester.pumpAndSettle();

          // Show again and abruptly removeFromOverlay mid-entrance.
          info.value = infoAt(const Offset(200, 400));
          await tester.tap(find.text('ShowMagnifier'));
          await tester.pump(const Duration(milliseconds: 50));
          controller.removeFromOverlay();
          await tester.pumpAndSettle();

          // Swap controller and magnifierInfo in didUpdateWidget, then unmount
          // mid-animation.
          final controller2 = MagnifierController();
          final info2 = ValueNotifier<MagnifierInfo>(
            infoAt(const Offset(180, 380)),
          );
          await tester.pumpWidget(
            _app(
              Stack(
                children: [
                  GlassTextMagnifier(
                    controller: controller,
                    magnifierInfo: info,
                  ),
                ],
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));
          await tester.pumpWidget(
            _app(
              Stack(
                children: [
                  GlassTextMagnifier(
                    controller: controller2,
                    magnifierInfo: info2,
                  ),
                ],
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));

          // Integrated GlassTextField with adaptiveConfiguration unmounted cleanly.
          final textController = TextEditingController(text: 'Hello Glass');
          await tester.pumpWidget(
            _app(
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassTextField(controller: textController),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await _tearDownTree(tester);
          textController.dispose();
          info2.dispose();
          info.dispose();
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  });

  // ===========================================================================
  // 9. GlassToast
  // ===========================================================================
  group('GlassToast leaks', () {
    testWidgets(
      'auto-dismiss, manual dismiss mid-entrance + double-call, swipe dismiss, and host Overlay unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        VoidCallback? lastDismiss;

        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CupertinoButton(
                    onPressed: () {
                      lastDismiss = GlassToast.show(
                        context,
                        message: 'Auto Toast',
                        duration: const Duration(milliseconds: 300),
                      );
                    },
                    child: const Text('ShowAuto'),
                  ),
                  CupertinoButton(
                    onPressed: () {
                      lastDismiss = GlassToast.show(
                        context,
                        message: 'Manual Toast',
                        duration: const Duration(seconds: 5),
                      );
                    },
                    child: const Text('ShowManual'),
                  ),
                  CupertinoButton(
                    onPressed: () {
                      lastDismiss = GlassToast.show(
                        context,
                        message: 'Swipe Toast',
                        position: GlassToastPosition.top,
                        duration: const Duration(seconds: 5),
                      );
                    },
                    child: const Text('ShowSwipe'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Auto-dismiss disposes OverlayEntry, curves, controller, and timer.
        await tester.tap(find.text('ShowAuto'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Auto Toast'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.text('Auto Toast'), findsNothing);
        // Calling dismiss() after auto-dismiss must be an idempotent no-op.
        lastDismiss!();

        // 2. Manual dismiss mid-entrance + idempotent second call.
        await tester.tap(find.text('ShowManual'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(find.text('Manual Toast'), findsOneWidget);
        lastDismiss!();
        lastDismiss!();
        await tester.pumpAndSettle();
        expect(find.text('Manual Toast'), findsNothing);

        // 3. Swipe-to-dismiss via Dismissible before timer expires.
        await tester.tap(find.text('ShowSwipe'));
        await tester.pumpAndSettle();
        expect(find.text('Swipe Toast'), findsOneWidget);
        await tester.fling(
          find.text('Swipe Toast'),
          const Offset(0, -300),
          1000.0,
        );
        await tester.pumpAndSettle();
        expect(find.text('Swipe Toast'), findsNothing);

        // 4. Host Overlay/app unmounts while toast is still visible mid-exit.
        await tester.tap(find.text('ShowAuto'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await _tearDownTree(tester);

        // 5. Host Overlay/app unmounts while toast is still visible mid-entrance.
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => Center(
                child: CupertinoButton(
                  onPressed: () {
                    GlassToast.show(
                      context,
                      message: 'Mid Entrance Toast',
                      duration: const Duration(seconds: 5),
                    );
                  },
                  child: const Text('ShowMidEntrance'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('ShowMidEntrance'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(find.text('Mid Entrance Toast'), findsOneWidget);
        await _tearDownTree(tester);
      },
    );
  });
}

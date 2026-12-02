import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart';

/// The `_RenderTheater` of every [Overlay] above [child], innermost first.
///
/// A menu portaled to the nearest overlay sits in a deeper theater than one
/// portaled to the root overlay, which is what [GlassMenu.useRootOverlay]
/// selects. Element ancestry does not answer this: the portal child's element
/// stays under its trigger and only its render object is reparented into the
/// target theater.
List<RenderObject> _ancestorTheaters(RenderObject child) {
  final found = <RenderObject>[];
  RenderObject? node = child;
  while (node != null) {
    if (node.runtimeType.toString() == '_RenderTheater') found.add(node);
    final parent = node.parent;
    node = parent is RenderObject ? parent : null;
  }
  return found;
}

/// A menu whose nearest [Overlay] is a nested one, as a sidebar pane or a
/// hosted route gives it.
///
/// [bounds] places and clips that nested [Overlay] away from the viewport's
/// origin, the way a split-view pane does.
Widget _menuInNestedOverlay({
  required bool useRootOverlay,
  required Key nestedOverlayKey,
  Rect? bounds,
}) {
  Widget menu = Center(
    child: GlassMenu(
      useRootOverlay: useRootOverlay,
      trigger: const SizedBox(width: 80, height: 40, child: Text('Open')),
      items: [
        GlassMenuItem(title: 'Action', onTap: () {}),
      ],
    ),
  );
  if (bounds != null) {
    // The trigger sits at the pane's top-left so an opening menu has room
    // inside the pane, and the pane clips it as a split-view pane does.
    menu = Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: menu,
      ),
    );
  }
  final nested = Overlay.wrap(key: nestedOverlayKey, child: menu);
  return MaterialApp(
    home: Scaffold(
      body: bounds == null
          ? nested
          : Stack(
              children: [
                Positioned.fromRect(
                  rect: bounds,
                  child: ClipRect(child: nested),
                ),
              ],
            ),
    ),
  );
}

void main() {
  setUp(() {
    // Headless test runs report no shader support; force the gate open so the
    // pinned path is exercised.
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  group('GlassMenu.useRootOverlay', () {
    testWidgets('keeps the menu in the nearest Overlay by default',
        (tester) async {
      final nestedOverlayKey = GlobalKey();
      await tester.pumpWidget(_menuInNestedOverlay(
        useRootOverlay: false,
        nestedOverlayKey: nestedOverlayKey,
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Action'), findsOneWidget);
      final theaters =
          _ancestorTheaters(tester.renderObject(find.text('Action')));
      expect(theaters, hasLength(2));
      expect(theaters,
          contains(tester.renderObject(find.byKey(nestedOverlayKey))));
    });

    testWidgets('renders the menu in the root Overlay', (tester) async {
      final nestedOverlayKey = GlobalKey();
      await tester.pumpWidget(_menuInNestedOverlay(
        useRootOverlay: true,
        nestedOverlayKey: nestedOverlayKey,
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Action'), findsOneWidget);
      final theaters =
          _ancestorTheaters(tester.renderObject(find.text('Action')));
      expect(theaters, hasLength(1));
      expect(
        theaters,
        isNot(contains(tester.renderObject(find.byKey(nestedOverlayKey)))),
      );
    });

    testWidgets('measures against the overlay it lands in, not the pane',
        (tester) async {
      const bounds = Rect.fromLTWH(120, 90, 260, 220);

      Future<Rect> openIn(bool useRootOverlay) async {
        final nestedOverlayKey = GlobalKey();
        await tester.pumpWidget(_menuInNestedOverlay(
          useRootOverlay: useRootOverlay,
          nestedOverlayKey: nestedOverlayKey,
          bounds: bounds,
        ));
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.text('Action'));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        return rect;
      }

      final inPane = await openIn(false);
      final inRoot = await openIn(true);

      // The pane's Overlay is offset, but the panel grows out of the capsule
      // on screen either way. Measuring in the nearest Overlay's space while
      // rendering in the root one would shift it by the pane's origin.
      expect(inRoot.left, moreOrLessEquals(inPane.left, epsilon: 0.5));
      expect(inRoot.top, moreOrLessEquals(inPane.top, epsilon: 0.5));
      expect(inRoot.size, inPane.size);
    });

    testWidgets(
        'clamps against root MediaQuery rather than a split-view pane override',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: 220,
                  height: 300,
                  child: Builder(
                    builder: (context) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(size: const Size(220, 300)),
                      child: Overlay.wrap(
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 16, right: 12),
                            child: GlassMenu(
                              useRootOverlay: true,
                              menuWidth: 250,
                              menuAlignment: GlassMenuAlignment.topLeft,
                              trigger: const SizedBox(
                                width: 44,
                                height: 44,
                                child: Text('Open'),
                              ),
                              items: [
                                GlassMenuItem(
                                    title: 'Wide Action', onTap: () {}),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Trigger starts at x = 220 - 12 - 44 = 164; topLeft menu extends right
      // past the 220 pt split-view pane into the 800 pt root overlay without
      // getting clamped back to x = 220.
      final itemRect = tester.getRect(find.text('Wide Action'));
      expect(itemRect.right, greaterThan(220));
    });

    testWidgets(
        'survives nested Overlay replacement after closing without stale '
        'BuildContext errors', (tester) async {
      final menuKey = GlobalKey();
      final controller = GlassMenuController();

      Widget buildHost(Key overlayKey) => MaterialApp(
            home: Scaffold(
              body: Overlay.wrap(
                key: overlayKey,
                child: Center(
                  child: GlassMenu(
                    key: menuKey,
                    controller: controller,
                    useRootOverlay: false,
                    trigger: const SizedBox(
                      width: 80,
                      height: 40,
                      child: Text('Open'),
                    ),
                    items: [
                      GlassMenuItem(title: 'Action', onTap: () {}),
                    ],
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(buildHost(const ValueKey('overlay-1')));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Action'), findsOneWidget);

      controller.close();
      await tester.pumpAndSettle();
      expect(find.text('Action'), findsNothing);

      // Replace the nested Overlay while preserving the GlobalKey'd GlassMenu:
      // rebuilding must never touch the unmounted previous Overlay's context.
      await tester.pumpWidget(buildHost(const ValueKey('overlay-2')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('forwarding', () {
    testWidgets('GlassBarItem.menu hands the flag to the pinned bar',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => GlassNavigationShell(child: child!),
          home: GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Inbox'),
              actions: [
                GlassBarItem.menu(
                  icon: const Icon(CupertinoIcons.ellipsis),
                  useRootOverlay: true,
                  menuItems: [
                    GlassMenuItem(title: 'Action', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final menu = tester.widget<GlassMenu>(
        find.descendant(
          of: find.byType(GlassNavPinnedHost),
          matching: find.byType(GlassMenu),
        ),
      );
      expect(menu.useRootOverlay, isTrue);
    });

    testWidgets('an in-route GlassAppBar.pinned forwards it too',
        (tester) async {
      // No GlassNavigationShell: the bar draws its own chrome through
      // GlassPinnedBarChrome → GlassButtonGroupItem.menu.
      await tester.pumpWidget(
        MaterialApp(
          home: GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Inbox'),
              actions: [
                GlassBarItem.menu(
                  icon: const Icon(CupertinoIcons.ellipsis),
                  useRootOverlay: true,
                  menuItems: [
                    GlassMenuItem(title: 'Action', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final menu = tester.widget<GlassMenu>(
        find.descendant(
          of: find.byType(GlassPinnedBarChrome),
          matching: find.byType(GlassMenu),
        ),
      );
      expect(menu.useRootOverlay, isTrue);
    });

    testWidgets('GlassPullDownButton hands the flag to its menu',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: GlassPullDownButton(
                useRootOverlay: true,
                items: [
                  GlassMenuItem(title: 'Action', onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.widget<GlassMenu>(find.byType(GlassMenu)).useRootOverlay,
          isTrue);
    });
  });
}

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
Widget _menuInNestedOverlay({
  required bool useRootOverlay,
  required Key nestedOverlayKey,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Overlay.wrap(
        key: nestedOverlayKey,
        child: Center(
          child: GlassMenu(
            useRootOverlay: useRootOverlay,
            trigger: const SizedBox(width: 80, height: 40, child: Text('Open')),
            items: [
              GlassMenuItem(title: 'Action', onTap: () {}),
            ],
          ),
        ),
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

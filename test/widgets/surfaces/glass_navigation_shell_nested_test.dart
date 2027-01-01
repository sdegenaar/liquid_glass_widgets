import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart';

void main() {
  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump();
  }

  Finder inHost(Finder matching) => find.descendant(
        of: find.byType(GlassNavPinnedHost),
        matching: matching,
      );

  group('GlassNavigationShell — nested navigators & root presentations', () {
    testWidgets(
      'switching between IndexedStack tabs with independent nested Navigators '
      'swaps chrome cleanly and never cross-pairs from/to across navigators',
      (tester) async {
        final tabIndex = ValueNotifier<int>(0);
        addTearDown(tabIndex.dispose);
        final tab0Nav = GlobalKey<NavigatorState>();
        final tab1Nav = GlobalKey<NavigatorState>();

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: ValueListenableBuilder<int>(
              valueListenable: tabIndex,
              builder: (context, idx, _) => IndexedStack(
                index: idx,
                children: [
                  Navigator(
                    key: tab0Nav,
                    onGenerateRoute: (_) => CupertinoPageRoute<void>(
                      builder: (_) => GlassScaffold(
                        appBar: GlassAppBar.pinned(
                          title: const Text('Tab 0 Root'),
                          actions: [
                            GlassBarItem.icon(
                              id: 't0-root',
                              icon: const Icon(CupertinoIcons.house),
                              onTap: () {},
                            ),
                          ],
                        ),
                        body: const Center(child: Text('Tab 0 Root Body')),
                      ),
                    ),
                  ),
                  Navigator(
                    key: tab1Nav,
                    onGenerateRoute: (_) => CupertinoPageRoute<void>(
                      builder: (_) => GlassScaffold(
                        appBar: GlassAppBar.pinned(
                          title: const Text('Tab 1 Root'),
                          actions: [
                            GlassBarItem.icon(
                              id: 't1-root',
                              icon: const Icon(CupertinoIcons.search),
                              onTap: () {},
                            ),
                          ],
                        ),
                        body: const Center(child: Text('Tab 1 Root Body')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await settle(tester);

        expect(inHost(find.byIcon(CupertinoIcons.house)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.search)), findsNothing);

        // Push a detail route inside Tab 0's nested Navigator.
        tab0Nav.currentState!.push(
          CupertinoPageRoute<void>(
            builder: (_) => GlassScaffold(
              appBar: GlassAppBar.pinned(
                title: const Text('Tab 0 Detail'),
                actions: [
                  GlassBarItem.icon(
                    id: 't0-detail',
                    icon: const Icon(CupertinoIcons.star),
                    onTap: () {},
                  ),
                ],
              ),
              body: const Center(child: Text('Tab 0 Detail Body')),
            ),
          ),
        );
        await settle(tester);

        expect(inHost(find.byIcon(CupertinoIcons.star)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.back)), findsOneWidget);

        // Switch to Tab 1: Tab 1's root has no back button and shows Search.
        tabIndex.value = 1;
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.search)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.star)), findsNothing);
        expect(inHost(find.byIcon(CupertinoIcons.back)), findsNothing);

        // Switch back to Tab 0: Tab 0's Detail chrome returns intact.
        tabIndex.value = 0;
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.star)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.back)), findsOneWidget);

        // Pop inside Tab 0 via the pinned back button.
        await tester.tap(inHost(find.byIcon(CupertinoIcons.back)));
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.house)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.back)), findsNothing);
      },
    );

    testWidgets(
      'presenting a useRootNavigator: true GlassDialog over a nested Navigator '
      'hands pinned chrome back to the route and re-hoists on dismiss',
      (tester) async {
        final nestedNav = GlobalKey<NavigatorState>();
        late BuildContext nestedPageContext;

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: Navigator(
              key: nestedNav,
              onGenerateRoute: (_) => CupertinoPageRoute<void>(
                builder: (ctx) {
                  nestedPageContext = ctx;
                  return GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Nested Home'),
                      actions: [
                        GlassBarItem.icon(
                          id: 'nested-add',
                          icon: const Icon(CupertinoIcons.add),
                          onTap: () {},
                        ),
                      ],
                    ),
                    body: const Center(child: Text('Nested Body')),
                  );
                },
              ),
            ),
          ),
        );
        await settle(tester);

        expect(find.byType(GlassNavPinnedHost), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.add)), findsOneWidget);

        // Present a GlassDialog (always routes onto the ROOT navigator) above
        // the nested stack.
        GlassDialog.show<void>(
          context: nestedPageContext,
          title: 'Root Alert',
          actions: [
            GlassDialogAction(
              label: 'OK',
              onPressed: () =>
                  Navigator.of(nestedPageContext, rootNavigator: true).pop(),
            ),
          ],
        );
        await settle(tester);

        // Shell must stand down so the pinned chrome does not paint above the
        // root modal dialog barrier.
        expect(find.byType(GlassNavPinnedHost), findsNothing);
        expect(
          find.descendant(
            of: find.byType(GlassAppBar),
            matching: find.byIcon(CupertinoIcons.add),
          ),
          findsOneWidget,
        );

        // Dismiss the dialog → pinned chrome re-hoists cleanly.
        await tester.tap(find.text('OK'));
        await settle(tester);
        expect(find.byType(GlassNavPinnedHost), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.add)), findsOneWidget);
      },
    );

    testWidgets(
      'presenting a useRootNavigator: true GlassModalSheet over a nested '
      'Navigator hands pinned chrome back and restores on dismiss',
      (tester) async {
        late BuildContext nestedPageContext;

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: Navigator(
              onGenerateRoute: (_) => CupertinoPageRoute<void>(
                builder: (ctx) {
                  nestedPageContext = ctx;
                  return GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Tab Feed'),
                      actions: [
                        GlassBarItem.icon(
                          id: 'filter',
                          icon: const Icon(CupertinoIcons.slider_horizontal_3),
                          onTap: () {},
                        ),
                      ],
                    ),
                    body: const Center(child: Text('Feed Body')),
                  );
                },
              ),
            ),
          ),
        );
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.slider_horizontal_3)),
            findsOneWidget);

        GlassModalSheet.show<void>(
          context: nestedPageContext,
          useRootNavigator: true,
          builder: (sheetCtx) => Center(
            child: CupertinoButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              child: const Text('Close Sheet'),
            ),
          ),
        );
        await settle(tester);

        expect(find.byType(GlassNavPinnedHost), findsNothing);

        await tester.tap(find.text('Close Sheet'));
        await settle(tester);

        expect(find.byType(GlassNavPinnedHost), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.slider_horizontal_3)),
            findsOneWidget);
      },
    );

    testWidgets(
      'pushing an unregistered route onto the root Navigator drives coverage '
      'retreat on nested pinned chrome and restores on pop',
      (tester) async {
        late BuildContext nestedPageContext;
        final shellKey = GlobalKey<GlassNavigationShellState>();

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: Navigator(
              onGenerateRoute: (_) => CupertinoPageRoute<void>(
                builder: (ctx) {
                  nestedPageContext = ctx;
                  return GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Nested'),
                      actions: [
                        GlassBarItem.icon(
                          id: 'share',
                          icon: const Icon(CupertinoIcons.share),
                          onTap: () {},
                        ),
                      ],
                    ),
                    body: const Center(child: Text('Nested Body')),
                  );
                },
              ),
            ),
          ),
        );
        await settle(tester);
        expect(shellKey.currentState!.resolveState()?.coverage, 0.0);

        // Push a plain (unregistered) route onto the root Navigator.
        Navigator.of(nestedPageContext, rootNavigator: true).push(
          CupertinoPageRoute<void>(
            builder: (_) => const CupertinoPageScaffold(
              child: Center(child: Text('Plain Root Page')),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final midCoverage = shellKey.currentState!.resolveState()?.coverage;
        expect(midCoverage, isNotNull);
        expect(midCoverage!, greaterThan(0.0));

        await settle(tester);
        // Once the opaque root route finishes pushing, the nested navigator's
        // enclosing branch goes offstage so no pinned chrome paints above it.
        expect(find.byType(GlassNavPinnedHost), findsNothing);

        // Pop the plain root route → nested chrome returns with coverage 0.
        Navigator.of(nestedPageContext, rootNavigator: true).pop();
        await settle(tester);
        expect(shellKey.currentState!.resolveState()?.coverage, 0.0);
        expect(inHost(find.byIcon(CupertinoIcons.share)), findsOneWidget);
      },
    );

    testWidgets(
      'pushing a registered route onto the root Navigator outranks an active '
      'nested Navigator route and never cross-pairs them as from/to',
      (tester) async {
        late BuildContext nestedPageContext;
        final shellKey = GlobalKey<GlassNavigationShellState>();

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: Navigator(
              onGenerateRoute: (_) => CupertinoPageRoute<void>(
                builder: (ctx) {
                  nestedPageContext = ctx;
                  return GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Tab Home'),
                      actions: [
                        GlassBarItem.icon(
                          id: 'tab-action',
                          icon: const Icon(CupertinoIcons.bell),
                          onTap: () {},
                        ),
                      ],
                    ),
                    body: const Center(child: Text('Tab Body')),
                  );
                },
              ),
            ),
          ),
        );
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.bell)), findsOneWidget);

        // Push a registered full-screen route onto the root Navigator.
        Navigator.of(nestedPageContext, rootNavigator: true).push(
          CupertinoPageRoute<void>(
            builder: (_) => GlassScaffold(
              appBar: GlassAppBar.pinned(
                title: const Text('Root Detail'),
                actions: [
                  GlassBarItem.icon(
                    id: 'root-action',
                    icon: const Icon(CupertinoIcons.bookmark),
                    onTap: () {},
                  ),
                ],
              ),
              body: const Center(child: Text('Root Detail Body')),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // The root detail route must NOT pair `from` with the nested tab route.
        final state = shellKey.currentState!.resolveState()!;
        expect(state.to.actionItems.single.id, 'root-action');
        expect(state.from.actionItems, isEmpty);

        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.bookmark)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.bell)), findsNothing);

        // Pop back → nested tab chrome returns cleanly.
        await tester.tap(inHost(find.byIcon(CupertinoIcons.back)));
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.bell)), findsOneWidget);
      },
    );

    testWidgets(
      'GlassBarItem.sheet inside a nested Navigator presenting a '
      'useRootNavigator: true GlassModalSheet holds its capsule and restores '
      'cleanly on dismiss',
      (tester) async {
        late BuildContext nestedPageContext;

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: Navigator(
              onGenerateRoute: (_) => CupertinoPageRoute<void>(
                builder: (ctx) {
                  nestedPageContext = ctx;
                  return GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Compose Host'),
                      actions: [
                        GlassBarItem.icon(
                          id: 'other',
                          icon: const Icon(CupertinoIcons.search),
                          background: GlassBarItemBackground.separate,
                          onTap: () {},
                        ),
                        GlassBarItem.sheet(
                          id: 'compose',
                          icon: const Icon(CupertinoIcons.square_pencil),
                          background: GlassBarItemBackground.separate,
                          onPresent: (anchor) {
                            GlassModalSheet.show<void>(
                              context: nestedPageContext,
                              useRootNavigator: true,
                              morphFrom: anchor,
                              builder: (sheetCtx) => Center(
                                child: CupertinoButton(
                                  onPressed: () => Navigator.of(sheetCtx).pop(),
                                  child: const Text('Dismiss Compose'),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    body: const Center(child: Text('Host Body')),
                  );
                },
              ),
            ),
          ),
        );
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.search)), findsOneWidget);
        expect(
            inHost(find.byIcon(CupertinoIcons.square_pencil)), findsOneWidget);

        await tester.tap(inHost(find.byIcon(CupertinoIcons.square_pencil)));
        await settle(tester);

        // The sibling `search` button must be handed back to the route under
        // the root sheet barrier, never painted above the sheet.
        expect(inHost(find.byIcon(CupertinoIcons.search)), findsNothing);
        expect(find.text('Dismiss Compose'), findsOneWidget);

        await tester.tap(find.text('Dismiss Compose'));
        await settle(tester);

        expect(inHost(find.byIcon(CupertinoIcons.search)), findsOneWidget);
        expect(
            inHost(find.byIcon(CupertinoIcons.square_pencil)), findsOneWidget);
      },
    );
  });
}

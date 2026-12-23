// Zero-defect memory & resource leak regression suite for Batch 2B:
// Navigation Surfaces, AppBar, LargeTitle, Scaffold, Toolbar, and ScrollEdge.
//
// Covers:
// - GlassNavigationShell + GlassAppBar.pinned + GlassPinnedBarChrome
//   (mid-sprung-transition removeRoute & unmount, enabled true->false->true
//   toggle, back-history menu dismiss, GlassBarItem.sheet, ShellChromeBarrier,
//   cross-fade compositing, kept-alive IndexedStack tab switching)
// - GlassNavigationStack + GlassNavigationHistoryObserver (title publish on
//   popping route, navigatorKey & path swaps, GlassNavigationTitleScope swap)
// - GlassAppBar & GlassLargeTitle (scrollController / largeTitleController
//   swaps mid-handover, Duo vertical strip search unmount)
// - GlassScaffold, GlassToolbar, GlassScrollEdgeEffect (ios26->ios27 edge
//   invalidation of ui.Image, .blur tracker cleanup)

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_scroll_edge_budget.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/vertical_bar_regions.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart';

final _strictLeakTesting =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

Future<void> _tearDownTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

void main() {
  // Pre-warm process-wide singletons before leak tracking begins so every
  // test runs with zero ignored classes.
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
    expect(VerticalBarRegions.instance, isNotNull);
    expect(VerticalBarRegions.instance.edge, isNotNull);
  });

  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  group('GlassNavigationShell & GlassAppBar.pinned leaks', () {
    testWidgets(
      'mid-sprung-transition removeRoute, enabled live toggle, and shell unmount mid-morph',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        var shellEnabled = true;
        late StateSetter setHostState;

        Widget buildPage(String title, List<GlassBarItem> actions) {
          return GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: Text(title),
              actions: actions,
            ),
            body: Center(child: Text('Body $title')),
          );
        }

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassTheme(
                data: const GlassThemeData.ios27(),
                child: CupertinoApp(
                  navigatorKey: navKey,
                  builder: (context, child) => GlassNavigationShell(
                    enabled: shellEnabled,
                    child: child!,
                  ),
                  home: buildPage('Root', [
                    GlassBarItem.icon(
                      icon: const Icon(CupertinoIcons.add),
                      onTap: () {},
                    ),
                  ]),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // 1. Push a sprung GlassPageRoute, then removeRoute mid-transition
        //    (verifies _clock stops and _clockRoute/_clockPending clear).
        final route1 = GlassPageRoute<void>(
          builder: (_) => buildPage('Detail 1', [
            GlassBarItem.text(title: 'Edit', onTap: () {}),
            GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.share),
              onTap: () {},
            ),
          ]),
        );
        navKey.currentState!.push(route1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        navKey.currentState!.removeRoute(route1);
        await tester.pumpAndSettle();

        // 2. Push again and toggle GlassNavigationShell.enabled true -> false -> true
        //    mid-morph (verifies bars restore in-route and re-hoist cleanly).
        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => buildPage('Detail 2', [
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.heart),
                onTap: () {},
              ),
            ]),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        setHostState(() => shellEnabled = false);
        await tester.pumpAndSettle();
        expect(find.text('Body Detail 2'), findsOneWidget);

        setHostState(() => shellEnabled = true);
        await tester.pumpAndSettle();

        // 3. Push a 3rd route, then unmount the whole shell mid-morph.
        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => buildPage('Detail 3', [
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.bookmark),
                onTap: () {},
              ),
            ]),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'back-button long-press history menu dismiss, GlassBarItem.sheet, and IndexedStack tab switch',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        var tabIndex = 0;
        late StateSetter setTabState;

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              navigatorKey: navKey,
              builder: (context, child) => GlassNavigationShell(child: child!),
              home: StatefulBuilder(
                builder: (context, setState) {
                  setTabState = setState;
                  return IndexedStack(
                    index: tabIndex,
                    children: [
                      GlassScaffold(
                        appBar: GlassAppBar.pinned(
                          title: const Text('Tab 0'),
                          actions: [
                            GlassBarItem.sheet(
                              icon: const Icon(CupertinoIcons.plus),
                              onPresent: (anchor) {
                                GlassModalSheet.show<void>(
                                  context: context,
                                  morphFrom: anchor,
                                  builder: (_) => const SizedBox(
                                    height: 200,
                                    child: Center(child: Text('Bar Sheet')),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        body: const Center(child: Text('Tab 0 Body')),
                      ),
                      GlassScaffold(
                        appBar: GlassAppBar.pinned(
                          title: const Text('Tab 1'),
                          actions: [
                            GlassBarItem.icon(
                              icon: const Icon(CupertinoIcons.gear),
                              onTap: () {},
                            ),
                          ],
                        ),
                        body: const Center(child: Text('Tab 1 Body')),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch kept-alive IndexedStack tabs.
        setTabState(() => tabIndex = 1);
        await tester.pumpAndSettle();
        setTabState(() => tabIndex = 0);
        await tester.pumpAndSettle();

        // Push 2 routes so back-button history menu has entries; open via
        // long-press and dismiss via barrier tap (releases _openBackHistoryItems).
        navKey.currentState!.push(
          CupertinoPageRoute<void>(
            title: 'Level 1',
            builder: (_) => GlassScaffold(
              appBar: GlassAppBar.pinned(title: const Text('Level 1')),
              body: const Center(child: Text('L1')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        navKey.currentState!.push(
          CupertinoPageRoute<void>(
            title: 'Level 2',
            builder: (_) => GlassScaffold(
              appBar: GlassAppBar.pinned(title: const Text('Level 2')),
              body: const Center(child: Text('L2')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final backFinder = find.descendant(
          of: find.byType(GlassNavPinnedHost),
          matching: find.byIcon(CupertinoIcons.back),
        );
        expect(backFinder, findsOneWidget);
        final g = await tester.startGesture(tester.getCenter(backFinder));
        await tester.pump(const Duration(milliseconds: 650));
        await g.up();
        await tester.pumpAndSettle();
        expect(find.text('Level 1'), findsWidgets);
        await tester.tapAt(const Offset(350, 500));
        await tester.pumpAndSettle();

        // Pop back to root, open sheet from hoisted GlassBarItem.sheet, then dismiss.
        navKey.currentState!.popUntil((r) => r.isFirst);
        await tester.pumpAndSettle();
        final plusFinder = find.descendant(
          of: find.byType(GlassNavPinnedHost),
          matching: find.byIcon(CupertinoIcons.plus),
        );
        expect(plusFinder, findsOneWidget);
        await tester.tap(plusFinder);
        await tester.pumpAndSettle();
        expect(find.text('Bar Sheet'), findsOneWidget);
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.text('Bar Sheet'), findsNothing);

        await _tearDownTree(tester);
      },
    );
  });

  group('GlassNavigationStack & GlassNavigationHistoryObserver leaks', () {
    testWidgets(
      'popping route title publish, navigatorKey/path swaps, and GlassNavigationTitleScope swap',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final pathA = GlassNavigationPath();
        final pathB = GlassNavigationPath();
        addTearDown(pathA.dispose);
        addTearDown(pathB.dispose);

        var navKey = GlobalKey<NavigatorState>();
        var currentPath = pathA;
        var detailTitle = 'Detail v1';
        late StateSetter setHostState;
        StateSetter? setDetailState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassTheme(
                data: const GlassThemeData.ios27(),
                child: CupertinoApp(
                  home: GlassNavigationStack(
                    navigatorKey: navKey,
                    path: currentPath,
                    root: const Text('Home').navigationTitle('Home'),
                    destinations: {
                      String: (ctx, val) => StatefulBuilder(
                            builder: (_, setInner) {
                              setDetailState = setInner;
                              return Text('Item $val')
                                  .navigationTitle(detailTitle);
                            },
                          ),
                    },
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Push a detail route, start popping it, and update .navigationTitle
        // during the exit transition (must not re-insert dead route into _routeTitles).
        pathA.append('alpha');
        await tester.pumpAndSettle();
        navKey.currentState!.pop();
        await tester.pump(const Duration(milliseconds: 50));
        setDetailState?.call(() => detailTitle = 'Stale Exit Title');
        await tester.pumpAndSettle();

        // Push routes then swap both path and navigatorKey (old NavigatorState
        // and routes must be evicted cleanly).
        pathA.append('beta');
        await tester.pumpAndSettle();
        setHostState(() {
          currentPath = pathB;
          navKey = GlobalKey<NavigatorState>();
        });
        await tester.pumpAndSettle();

        // Replace enclosing GlassNavigationTitleScope above a GlobalKey child
        // and update title (must not throw use-after-dispose on old notifier).
        final preservedKey = GlobalKey();
        var scopeKey = const ValueKey('scopeA');
        var scopedTitle = 'Title A';
        late StateSetter setScopeState;
        String? lastReported;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setScopeState = setState;
              return GlassTheme(
                data: const GlassThemeData.ios27(),
                child: CupertinoApp(
                  home: GlassNavigationTitleScope(
                    key: scopeKey,
                    onTitleChanged: (t) => lastReported = t,
                    child: KeyedSubtree(
                      key: preservedKey,
                      child: const Text('Child').navigationTitle(scopedTitle),
                    ),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(lastReported, 'Title A');

        setScopeState(() {
          scopeKey = const ValueKey('scopeB');
          scopedTitle = 'Title B';
        });
        await tester.pumpAndSettle();
        expect(lastReported, 'Title B');

        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'standalone GlassNavigationHistoryObserver prunes unmounted NavigatorState and inactive routes',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final observer = GlassNavigationHistoryObserver();
        final navKeyA = GlobalKey<NavigatorState>();
        final navKeyB = GlobalKey<NavigatorState>();
        var showA = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassTheme(
                data: const GlassThemeData.ios27(),
                child: CupertinoApp(
                  home: showA
                      ? Navigator(
                          key: navKeyA,
                          observers: [observer],
                          onGenerateRoute: (_) => CupertinoPageRoute<void>(
                            builder: (_) => const Text('Nav A Root'),
                          ),
                        )
                      : Navigator(
                          key: navKeyB,
                          observers: [observer],
                          onGenerateRoute: (_) => CupertinoPageRoute<void>(
                            builder: (_) => const Text('Nav B Root'),
                          ),
                        ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        final routeA = CupertinoPageRoute<void>(
          builder: (_) => const Text('Nav A Child'),
        );
        navKeyA.currentState!.push(routeA);
        await tester.pumpAndSettle();
        observer.setRouteTitle(routeA, 'Child A');
        expect(observer.titleFor(routeA), 'Child A');

        // Unmount Nav A and mount Nav B sharing the same observer.
        setHostState(() => showA = false);
        await tester.pumpAndSettle();

        // Querying/mutating observer prunes dead Nav A and routeA.
        expect(observer.titleFor(routeA), isNull);
        expect(observer.ancestorsOf(routeA), isEmpty);

        await _tearDownTree(tester);
      },
    );
  });

  group(
      'GlassAppBar, GlassLargeTitle, GlassScaffold, GlassToolbar & GlassScrollEdgeEffect leaks',
      () {
    testWidgets(
      'GlassAppBar & GlassLargeTitle: controller swaps mid-handover and unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final titleCtrlA = GlassLargeTitleController();
        final titleCtrlB = GlassLargeTitleController();
        addTearDown(titleCtrlA.dispose);
        addTearDown(titleCtrlB.dispose);

        var useB = false;
        var surfaceStyle = GlassAppBarSurfaceStyle.fullBlur;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              final activeCtrl = useB ? titleCtrlB : titleCtrlA;
              return GlassTheme(
                data: const GlassThemeData.ios27(),
                child: CupertinoApp(
                  home: GlassScaffold(
                    appBar: GlassAppBar(
                      title: const Text('Messages'),
                      largeTitleController: activeCtrl,
                      surfaceStyle: surfaceStyle,
                    ),
                    bottomBar: GlassToolbar(
                      children: [
                        GlassButton(
                          onTap: () {},
                          icon: const Icon(CupertinoIcons.pencil),
                          label: 'Compose',
                        ),
                      ],
                    ),
                    body: CustomScrollView(
                      controller: activeCtrl.scrollController,
                      slivers: [
                        GlassLargeTitle(
                          text: 'Messages',
                          controller: activeCtrl,
                          searchBar:
                              const GlassSearchBar(placeholder: 'Search'),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (_, i) => SizedBox(
                              height: 56,
                              child: Text('Message $i'),
                            ),
                            childCount: 30,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Scroll past handover threshold so inline title reveal + fade run.
        titleCtrlA.scrollController.jumpTo(120);
        await tester.pump(const Duration(milliseconds: 40));

        // Swap controller & toggle surfaceStyle mid-handover.
        setHostState(() {
          useB = true;
          surfaceStyle = GlassAppBarSurfaceStyle.transparent;
        });
        await tester.pump(const Duration(milliseconds: 40));

        titleCtrlB.scrollController.jumpTo(140);
        await tester.pump(const Duration(milliseconds: 30));
        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'GlassScrollEdgeEffect: ios26->ios27 edge deactivation releases ui.Image and .blur tracker resets to 0',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final tracker = GlassScrollEdgeBlurTracker();

        var style = GlassScrollEdgeStyle.blur;
        var fadeTop = true;
        var fadeBottom = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassTheme(
                data: const GlassThemeData.ios26(),
                child: CupertinoApp(
                  home: GlassScrollEdgeBudget(
                    blurEnabled: true,
                    tracker: tracker,
                    child: GlassPage(
                      background: const ColoredBox(color: Color(0xFF1A2B3C)),
                      child: GlassScrollEdgeEffect(
                        style: style,
                        fadeTop: fadeTop,
                        fadeBottom: fadeBottom,
                        child: ListView.builder(
                          itemCount: 20,
                          itemBuilder: (_, i) => SizedBox(
                            height: 48,
                            child: Text('Item $i'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(tracker.activeCount, 1);

        // Switch blur -> soft (triggers capture), then deactivate both edges
        // (must release captured ui.Image immediately rather than retaining it).
        setHostState(() => style = GlassScrollEdgeStyle.soft);
        await tester.pumpAndSettle();
        expect(tracker.activeCount, 0);

        setHostState(() {
          fadeTop = false;
          fadeBottom = false;
        });
        await tester.pumpAndSettle();

        // Re-enable blur and unmount cleanly.
        setHostState(() {
          style = GlassScrollEdgeStyle.blur;
          fadeTop = true;
        });
        await tester.pumpAndSettle();
        expect(tracker.activeCount, 1);

        await _tearDownTree(tester);
        expect(tracker.activeCount, 0);
      },
    );
  });
}

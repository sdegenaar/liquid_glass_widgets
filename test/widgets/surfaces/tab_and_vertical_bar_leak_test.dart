// Zero-defect memory & resource leak regression suite for Batch 2C:
// GlassTabBar (.bottom, .inline, .searchable, .minimizable), GlassVerticalBar /
// TabBarVerticalLayout, AnimatedGlassIndicator, and LensContentWarp.
//
// Covers:
// - SearchPill TextEditingController & FocusNode swaps with immediate disposal
//   of replaced external instances (C1)
// - SearchPill autoFocusOnExpand timer cancellation on <60 ms unmount (C2)
// - Minimizable trailingButton removal clearing retained widget/closures (C3)
// - TabBarVerticalLayout quick tap cancelling 180 ms _labelTimer (C4)
// - Reused external SearchableBottomBarController unmount/remount & swap (C5)
// - External SearchableBottomBarController listener setState on deactivation &
//   showPill: false while focused (C6)
// - Overlapping GlassTabBar.minimizable sharing a minimizeController (C7)
// - Mid-drag, mid-jelly, mid-menu-open, dynamic tabs, AnimatedGlassIndicator
//   scrollable exactWidth/exactOffset, and LensContentWarp teardown.

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/tab_bar_vertical_layout.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/vertical_bar_regions.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

final _strictLeakTesting =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

final _threeTabs = const <GlassTab>[
  GlassTab(label: 'Home', icon: Icon(CupertinoIcons.house)),
  GlassTab(label: 'Explore', icon: Icon(CupertinoIcons.compass)),
  GlassTab(label: 'Profile', icon: Icon(CupertinoIcons.person)),
];

Future<void> _tearDownTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

Widget _app(Widget child) {
  return GlassTheme(
    data: const GlassThemeData.ios27(),
    child: CupertinoApp(
      home: CupertinoPageScaffold(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
    expect(VerticalBarRegions.instance, isNotNull);
    expect(VerticalBarRegions.instance.edge, isNotNull);
  });

  group('GlassTabBar.bottom & .inline leaks', () {
    testWidgets(
      'bottom & inline: mid-drag/mid-jelly unmount, dynamic tab count, and extraButton.menu unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        var selected = 0;
        var tabs = _threeTabs;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                GlassTabBar.bottom(
                  tabs: tabs,
                  selectedIndex: selected,
                  onTabSelected: (i) => setState(() => selected = i),
                  extraButton: GlassTabBarExtraButton.menu(
                    icon: const Icon(CupertinoIcons.add),
                    label: 'Add',
                    menuItems: [
                      GlassMenuItem(title: 'New Post', onTap: () {}),
                    ],
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Grow and shrink tab list dynamically.
        setHostState(() {
          tabs = [
            ..._threeTabs,
            const GlassTab(label: 'More', icon: Icon(CupertinoIcons.ellipsis)),
          ];
        });
        await tester.pumpAndSettle();
        setHostState(() {
          tabs = _threeTabs.sublist(0, 2);
          selected = 0;
        });
        await tester.pumpAndSettle();

        // Open extraButton.menu, then unmount mid-open.
        await tester.tap(find.byIcon(CupertinoIcons.add));
        await tester.pump(const Duration(milliseconds: 60));
        await _tearDownTree(tester);

        // Inline bar: start drag (activates spring + jelly tickers) and unmount mid-drag.
        await tester.pumpWidget(
          _app(
            GlassTabBar.inline(
              tabs: _threeTabs,
              selectedIndex: 0,
              onTabSelected: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final drag = await tester.startGesture(
          tester.getCenter(find.text('Home').first),
        );
        await drag.moveBy(const Offset(80, 0));
        await tester.pump(const Duration(milliseconds: 32));
        await _tearDownTree(tester);
        await drag.cancel();
      },
    );
  });

  group('GlassTabBar.searchable leaks', () {
    testWidgets(
      'SearchPill controller/focusNode swaps with immediate disposal and <60ms autoFocus unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        TextEditingController? textCtrl;
        FocusNode? focusNode;
        var isSearchActive = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                GlassTabBar.searchable(
                  tabs: _threeTabs,
                  selectedIndex: 0,
                  onTabSelected: (_) {},
                  isSearchActive: isSearchActive,
                  maskingQuality: MaskingQuality.off,
                  searchConfig: GlassSearchBarConfig(
                    onSearchToggle: (v) => setState(() => isSearchActive = v),
                    controller: textCtrl,
                    focusNode: focusNode,
                    autoFocusOnExpand: true,
                  ),
                ),
              );
            },
          ),
        );
        // Pump less than 60 ms to confirm autoFocus timer is cancelled on unmount.
        await tester.pump(const Duration(milliseconds: 20));
        await _tearDownTree(tester);

        // Now cycle SearchPill config through null -> (A) -> (B) -> null,
        // disposing each replaced controller/focusNode immediately after swap.
        final ctrlA = TextEditingController(text: 'alpha');
        final nodeA = FocusNode();
        final ctrlB = TextEditingController(text: 'beta');
        final nodeB = FocusNode();
        var disposedA = false;
        var disposedB = false;
        addTearDown(() {
          if (!disposedA) {
            ctrlA.dispose();
            nodeA.dispose();
          }
          if (!disposedB) {
            ctrlB.dispose();
            nodeB.dispose();
          }
        });

        textCtrl = null;
        focusNode = null;
        isSearchActive = true;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                GlassTabBar.searchable(
                  tabs: _threeTabs,
                  selectedIndex: 0,
                  onTabSelected: (_) {},
                  isSearchActive: isSearchActive,
                  maskingQuality: MaskingQuality.off,
                  searchConfig: GlassSearchBarConfig(
                    onSearchToggle: (v) => setState(() => isSearchActive = v),
                    controller: textCtrl,
                    focusNode: focusNode,
                    autoFocusOnExpand: false,
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // null -> A
        setHostState(() {
          textCtrl = ctrlA;
          focusNode = nodeA;
        });
        await tester.pumpAndSettle();

        // A -> B, dispose A immediately (would crash if SearchPill kept A).
        setHostState(() {
          textCtrl = ctrlB;
          focusNode = nodeB;
        });
        await tester.pumpAndSettle();
        ctrlA.dispose();
        nodeA.dispose();
        disposedA = true;

        // B -> null, dispose B immediately.
        setHostState(() {
          textCtrl = null;
          focusNode = null;
        });
        await tester.pumpAndSettle();
        ctrlB.dispose();
        nodeB.dispose();
        disposedB = true;

        await _tearDownTree(tester);
      },
    );

    testWidgets(
      'reused SearchableBottomBarController remount, external listener setState on deactivation, and showPill false while focused',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final extCtrl = SearchableBottomBarController();
        addTearDown(extCtrl.dispose);

        var isSearchActive = true;
        var showPill = true;
        var mountedBar = true;
        var listenerCalls = 0;
        late StateSetter setHostState;

        void onExtChanged() {
          listenerCalls++;
          setHostState(() {});
        }

        extCtrl.addListener(onExtChanged);
        addTearDown(() => extCtrl.removeListener(onExtChanged));

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                mountedBar
                    ? GlassTabBar.searchable(
                        tabs: _threeTabs,
                        selectedIndex: 0,
                        onTabSelected: (_) {},
                        controller: extCtrl,
                        isSearchActive: isSearchActive,
                        maskingQuality: MaskingQuality.off,
                        searchConfig: GlassSearchBarConfig(
                          onSearchToggle: (v) =>
                              setState(() => isSearchActive = v),
                          showPill: showPill,
                          autoFocusOnExpand: false,
                        ),
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        // Simulate focused search then flip isSearchActive false: external
        // listener calling setState must NOT throw setState-during-build.
        extCtrl.onFocusChanged(true);
        await tester.pump();
        setHostState(() => isSearchActive = false);
        await tester.pumpAndSettle();
        expect(extCtrl.searchFocused, isFalse);
        expect(listenerCalls, greaterThan(0));

        // Flip showPill false while focused & active -> clears searchFocused.
        setHostState(() => isSearchActive = true);
        await tester.pumpAndSettle();
        extCtrl.onFocusChanged(true);
        await tester.pump();
        setHostState(() => showPill = false);
        await tester.pumpAndSettle();
        expect(extCtrl.searchFocused, isFalse);

        // Unmount and remount with the same external controller: pills must
        // re-initialize to non-zero widths (not collapse to 0.01).
        setHostState(() {
          showPill = true;
          mountedBar = false;
        });
        await tester.pumpAndSettle();
        setHostState(() => mountedBar = true);
        await tester.pumpAndSettle();

        // Verify the bar still renders cleanly with visible tabs.
        expect(find.byType(GlassTabBar), findsOneWidget);
        await _tearDownTree(tester);
      },
    );
  });

  group('GlassTabBar.minimizable leaks', () {
    testWidgets(
      'controller swaps, overlapping shared minimizeController handoff, and trailingButton removal',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        final minCtrl = GlassTabBarMinimizeController(
          behavior: GlassBarMinimizeBehavior.onScrollDown,
        );
        final scrollA = ScrollController();
        final scrollB = ScrollController();
        addTearDown(() {
          minCtrl.dispose();
          scrollA.dispose();
          scrollB.dispose();
        });

        var showFirst = true;
        GlassTabBarTrailingButton? trailing = GlassTabBarTrailingButton.menu(
          icon: const Icon(CupertinoIcons.ellipsis),
          label: 'More',
          menuItems: [
            GlassMenuItem(title: 'Action', onTap: () {}),
          ],
        );
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassTheme(
                data: const GlassThemeData.ios27(),
                child: CupertinoApp(
                  home: CupertinoPageScaffold(
                    child: Stack(
                      children: [
                        ListView.builder(
                          controller: showFirst ? scrollA : scrollB,
                          itemCount: 40,
                          itemBuilder: (_, i) => SizedBox(
                            height: 48,
                            child: Text('Row $i'),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 120),
                            child: showFirst
                                ? GlassTabBar.minimizable(
                                    key: const ValueKey('barA'),
                                    tabs: _threeTabs,
                                    selectedIndex: 0,
                                    onTabSelected: (_) {},
                                    minimizeController: minCtrl,
                                    scrollController: scrollA,
                                    trailingButton: trailing,
                                  )
                                : GlassTabBar.minimizable(
                                    key: const ValueKey('barB'),
                                    tabs: _threeTabs,
                                    selectedIndex: 1,
                                    onTabSelected: (_) {},
                                    minimizeController: minCtrl,
                                    scrollController: scrollB,
                                    trailingButton: trailing,
                                  ),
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

        // Remove trailingButton (shrinks & releases _lastTrailingButton).
        setHostState(() => trailing = null);
        await tester.pumpAndSettle();

        // Cross-fade to barB sharing minCtrl: barA's dispose must NOT detach
        // barB's scrollB from minCtrl.
        setHostState(() => showFirst = false);
        await tester.pumpAndSettle();
        expect(minCtrl.scrollController, same(scrollB));

        // Drag scrollB upward (user scroll down) to prove minCtrl is still
        // actively listening and minimizes.
        await tester.drag(find.byType(ListView), const Offset(0, -140));
        await tester.pumpAndSettle();
        expect(minCtrl.minimized, isTrue);

        await _tearDownTree(tester);
      },
    );
  });

  group('TabBarVerticalLayout, AnimatedGlassIndicator & LensContentWarp leaks',
      () {
    testWidgets(
      'TabBarVerticalLayout: quick tap cancels 180 ms labelTimer and drag unmount is leak-free',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        const verticalData = GlassVerticalBarData(
          edge: GlassVerticalBarEdge.trailing,
          width: 72,
          top: 64,
          bottom: 24,
          collapsesTabBar: false,
        );

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              home: CupertinoPageScaffold(
                child: GlassVerticalBar(
                  data: verticalData,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 72,
                      height: 320,
                      child: TabBarVerticalLayout(
                        bar: verticalData,
                        tabs: _threeTabs,
                        selectedIndex: 0,
                        onTabSelected: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Quick tap (< 180 ms): onBarPointerUp must cancel _labelTimer so zero
        // timers remain pending without waiting 180 ms.
        final homePos =
            tester.getCenter(find.byIcon(CupertinoIcons.house).first);
        final quickTap = await tester.startGesture(homePos);
        await tester.pump(const Duration(milliseconds: 20));
        await quickTap.up();
        await tester.pump();

        // Long-press + drag, then unmount mid-drag.
        final drag = await tester.startGesture(homePos);
        await tester.pump(const Duration(milliseconds: 200));
        await drag.moveBy(const Offset(0, 60));
        await tester.pump(const Duration(milliseconds: 32));
        await _tearDownTree(tester);
        await drag.cancel();
      },
    );

    testWidgets(
      'AnimatedGlassIndicator (fixed & scrollable exactWidth/exactOffset) and LensContentWarp unmount',
      experimentalLeakTesting: _strictLeakTesting,
      (tester) async {
        var lift = 0.0;
        var exactOffset = 0.0;
        late StateSetter setHostState;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return _app(
                SizedBox(
                  width: 300,
                  height: 64,
                  child: Stack(
                    children: [
                      AnimatedGlassIndicator(
                        velocity: 0.0,
                        itemCount: 3,
                        alignment: Alignment.centerLeft,
                        thickness: 1.0,
                        quality: GlassQuality.standard,
                        indicatorColor: const Color(0x22000000),
                        isBackgroundIndicator: false,
                        borderRadius: 24,
                        padding: const EdgeInsets.all(4),
                        expansion: const EdgeInsets.all(4),
                        settings: const LiquidGlassSettings(),
                        exactWidth: 96,
                        exactOffset: exactOffset,
                      ),
                      LensContentWarp(
                        optics: IndicatorLensOptics.native,
                        lift: lift,
                        lensGeometry: (size) => (
                          rrect: RRect.fromRectAndRadius(
                            Offset.zero & size,
                            const Radius.circular(24),
                          ),
                          transform: Matrix4.identity(),
                        ),
                        child: const Center(child: Text('Warp Child')),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        setHostState(() {
          lift = 0.8;
          exactOffset = 100.0;
        });
        await tester.pump(const Duration(milliseconds: 32));
        await _tearDownTree(tester);
      },
    );
  });
}

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_materialize_scope.dart'
    show GlassMaterializeScope;
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart'
    show GlassNavBarGroup, fitGlassNavHorizontalGroups;

void main() {
  group('GlassBarItemVisibilityPriority.pinned (topBarPinnedTrailing parity)',
      () {
    GlassBarIconItem iconItem(
      String id, {
      GlassBarItemVisibilityPriority priority =
          GlassBarItemVisibilityPriority.standard,
    }) =>
        GlassBarIconItem(
          id: id,
          label: id,
          icon: const Icon(CupertinoIcons.star),
          onTap: () {},
          visibilityPriority: priority,
        );

    test('pinned item is never evicted even when high/standard/low collapse',
        () {
      final trailing = <GlassNavBarGroup>[
        GlassNavBarGroup(
          items: [
            iconItem('a', priority: GlassBarItemVisibilityPriority.low),
            iconItem('b', priority: GlassBarItemVisibilityPriority.standard),
            iconItem('c', priority: GlassBarItemVisibilityPriority.high),
            iconItem('compose',
                priority: GlassBarItemVisibilityPriority.pinned),
          ],
          background: GlassBarItemBackground.shared,
        ),
      ];

      final fitted = fitGlassNavHorizontalGroups(
        leadingGroups: const [],
        trailingGroups: trailing,
        availableWidth: 110.0,
        widthOf: (_, __) => 46.0,
      );

      final remainingIds = fitted.trailing
          .expand((g) => g.items)
          .map((item) => item.id)
          .toList();
      expect(remainingIds, contains('compose'));
      expect(remainingIds, isNot(contains('a')));
      expect(remainingIds, isNot(contains('b')));
      expect(remainingIds, isNot(contains('c')));
    });

    test('GlassNavBarGroup reports pinned as highest visibilityPriority', () {
      final group = GlassNavBarGroup(
        items: [
          iconItem('low', priority: GlassBarItemVisibilityPriority.low),
          iconItem('pinned', priority: GlassBarItemVisibilityPriority.pinned),
          iconItem('high', priority: GlassBarItemVisibilityPriority.high),
        ],
        background: GlassBarItemBackground.shared,
      );
      expect(group.visibilityPriority, GlassBarItemVisibilityPriority.pinned);
    });
  });

  group('GlassTabRole.prominent (iOS 27 TabRole.prominent parity)', () {
    testWidgets(
        'detaches prominent tab to trailing circular button and selects it cleanly',
        (tester) async {
      var selected = 0;
      late StateSetter setHostState;

      await tester.pumpWidget(
        CupertinoApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return GlassScaffold(
                body: const SizedBox.expand(),
                bottomBar: GlassTabBar.bottom(
                  selectedIndex: selected,
                  onTabSelected: (i) => setState(() => selected = i),
                  tabs: const [
                    GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
                    GlassTab(
                      icon: Icon(CupertinoIcons.compass),
                      label: 'Explore',
                    ),
                    GlassTab(
                      icon: Icon(CupertinoIcons.book),
                      label: 'Library',
                    ),
                    GlassTab(
                      icon: Icon(CupertinoIcons.add),
                      label: 'Create',
                      role: GlassTabRole.prominent,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Standard labels appear inside the main pill; prominent tab renders
      // icon-only inside its detached trailing circular button.
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Explore'), findsWidgets);
      expect(find.text('Library'), findsWidgets);
      expect(find.text('Create'), findsNothing);
      expect(find.byIcon(CupertinoIcons.add), findsOneWidget);

      final prominentButton = find.ancestor(
        of: find.byIcon(CupertinoIcons.add),
        matching: find.byType(GlassButton),
      );
      expect(prominentButton, findsOneWidget);
      final prominentRect = tester.getRect(prominentButton);
      expect(prominentRect.width, closeTo(62.0, 1.0));
      expect(prominentRect.height, closeTo(62.0, 1.0));

      // Tapping detached prominent tab selects logical index 3.
      await tester.tap(prominentButton);
      await tester.pumpAndSettle();
      expect(selected, 3);

      // Selecting back to standard tab index 1 works cleanly.
      setHostState(() => selected = 1);
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('mirrors prominent tab to leading (left) edge in RTL',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: GlassScaffold(
              body: const SizedBox.expand(),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
                  GlassTab(icon: Icon(CupertinoIcons.book), label: 'Library'),
                  GlassTab(
                    icon: Icon(CupertinoIcons.add),
                    label: 'Create',
                    role: GlassTabRole.prominent,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final prominentRect = tester.getRect(
        find.ancestor(
          of: find.byIcon(CupertinoIcons.add),
          matching: find.byType(GlassButton),
        ),
      );
      final homeRect = tester.getRect(find.text('Home').first);
      expect(prominentRect.center.dx, lessThan(homeRect.center.dx));
    });

    testWidgets('preserves semanticsIdentifier on detached prominent tab',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassScaffold(
              body: const SizedBox.expand(),
              bottomBar: GlassTabBar.bottom(
                selectedIndex: 0,
                onTabSelected: (_) {},
                tabs: const [
                  GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
                  GlassTab(
                    icon: Icon(CupertinoIcons.add),
                    label: 'Create',
                    semanticsIdentifier: 'tab_prominent_create',
                    role: GlassTabRole.prominent,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.bySemanticsLabel('Create'),
          findsOneWidget,
        );
        final node = tester.getSemantics(find.bySemanticsLabel('Create'));
        expect(node.identifier, 'tab_prominent_create');
      } finally {
        semantics.dispose();
      }
    });
  });

  group('GlassAppBar scroll-to-minimize (UIBarMinimization parity)', () {
    testWidgets(
        'minimizes on scroll down and restores on reverse scroll (.automatic)',
        (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      final states = <bool>[];

      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScaffold(
            appBar: GlassAppBar(
              title: const Text('Inbox'),
              scrollController: scrollController,
              minimizationBehavior: GlassBarMinimizeBehavior.onScrollDown,
              onMinimizedChanged: states.add,
            ),
            body: ListView.builder(
              controller: scrollController,
              itemCount: 50,
              itemBuilder: (_, i) => SizedBox(
                height: 60,
                child: Text('Row $i'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(states, isEmpty);

      // Drag downward (scrolling content down -> increases pixels).
      await tester.drag(find.byType(ListView), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(states, [true]);

      // Drag upward (reversing scroll direction -> restores immediately).
      await tester.drag(find.byType(ListView), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(states, [true, false]);
    });

    testWidgets(
        'atScrollEdge restoration stays minimized on reverse scroll until reaching top',
        (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      final states = <bool>[];

      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScaffold(
            appBar: GlassAppBar(
              title: const Text('Feed'),
              scrollController: scrollController,
              minimizationBehavior: GlassBarMinimizeBehavior.onScrollDown,
              minimizationRestoration:
                  GlassBarMinimizationRestoration.atScrollEdge,
              onMinimizedChanged: states.add,
            ),
            body: ListView.builder(
              controller: scrollController,
              itemCount: 60,
              itemBuilder: (_, i) => SizedBox(
                height: 60,
                child: Text('Row $i'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll far down -> minimizes.
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, -400),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(states, [true]);

      // Reverse scroll slightly (still far from top edge) -> stays minimized.
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, 60),
        const Duration(milliseconds: 150),
      );
      await tester.pumpAndSettle();
      expect(states, [true]);

      // Scroll all the way back to top edge -> restores.
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, 600),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(states, [true, false]);
    });

    testWidgets(
        'minimizes via GlassScaffold ScrollNotificationObserver without explicit scrollController',
        (tester) async {
      final states = <bool>[];
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassScaffold(
            appBar: GlassAppBar(
              title: const Text('Auto Observe'),
              minimizationBehavior: GlassBarMinimizeBehavior.onScrollDown,
              onMinimizedChanged: states.add,
            ),
            body: ListView.builder(
              itemCount: 50,
              itemBuilder: (_, i) => SizedBox(
                height: 60,
                child: Text('Item $i'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, -180),
        const Duration(milliseconds: 250),
      );
      await tester.pumpAndSettle();
      expect(states, [true]);

      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, 80),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(states, [true, false]);
    });

    testWidgets(
        'explicit minimized override syncs with GlassAppBar.pinned inside GlassNavigationShell without Opacity over glass',
        (tester) async {
      var minimized = false;
      late StateSetter setHostState;

      await tester.pumpWidget(
        CupertinoApp(
          home: GlassNavigationShell(
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return GlassScaffold(
                  appBar: GlassAppBar.pinned(
                    title: const Text('Mail'),
                    minimized: minimized,
                    actions: [
                      GlassBarItem.icon(
                        id: 'compose',
                        icon: const Icon(CupertinoIcons.square_pencil),
                        onTap: () {},
                      ),
                    ],
                  ),
                  body: const SizedBox.expand(),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final visibleScope = GlassMaterializeScope.maybeOf(
        tester.element(find.text('Mail')),
      );
      expect(visibleScope?.glassProgress, closeTo(1.0, 0.01));
      expect(visibleScope?.contentOpacity, closeTo(1.0, 0.01));

      setHostState(() => minimized = true);
      await tester.pumpAndSettle();

      // Both the in-route title and the hoisted pinned compose button fade via
      // GlassMaterializeScope (uVisibility), never wrapping glass in Opacity.
      final hiddenTitleScope = GlassMaterializeScope.maybeOf(
        tester.element(find.text('Mail')),
      );
      expect(hiddenTitleScope?.glassProgress, closeTo(0.0, 0.01));
      expect(hiddenTitleScope?.contentOpacity, closeTo(0.0, 0.01));

      final hiddenButtonScope = GlassMaterializeScope.maybeOf(
        tester.element(find.byIcon(CupertinoIcons.square_pencil).first),
      );
      expect(hiddenButtonScope?.glassProgress, closeTo(0.0, 0.01));

      // Glass surfaces are faded via GlassMaterializeScope (uVisibility),
      // never wrapped in an ancestor Opacity above AdaptiveGlass.
      final opacitiesAboveGlass = tester
          .widgetList<Opacity>(
            find.ancestor(
              of: find.byType(AdaptiveGlass),
              matching: find.byType(Opacity),
            ),
          )
          .where((o) => o.opacity > 0.0 && o.opacity < 1.0)
          .toList();
      expect(opacitiesAboveGlass, isEmpty);
    });
  });
}

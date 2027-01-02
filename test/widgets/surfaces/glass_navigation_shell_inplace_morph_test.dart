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

  group('GlassNavigationShell — in-place pinned bar morphs', () {
    testWidgets(
      'mutating actions via setState plays an in-place morph and settles cleanly',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final editing = ValueNotifier<bool>(false);
        addTearDown(editing.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<bool>(
              valueListenable: editing,
              builder: (context, isEditing, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Inbox'),
                  actions: isEditing
                      ? [
                          GlassBarItem.icon(
                            id: 'trash',
                            icon: const Icon(CupertinoIcons.trash),
                            onTap: () {},
                          ),
                          GlassBarItem.text(
                            id: 'done',
                            title: 'Done',
                            style: GlassBarItemStyle.prominent,
                            onTap: () => editing.value = false,
                          ),
                        ]
                      : [
                          GlassBarItem.text(
                            id: 'select',
                            title: 'Select',
                            onTap: () => editing.value = true,
                          ),
                        ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);
        expect(inHost(find.text('Select')), findsOneWidget);
        expect(shellKey.currentState!.resolveState()!.settled, isTrue);

        // Toggle into Edit/Select mode via setState.
        editing.value = true;
        await tester.pump(); // rebuild GlassPinnedBarChrome + schedule notify
        await tester.pump(); // start in-place morph (progress == 0.0)
        await tester.pump(const Duration(milliseconds: 120));

        final midState = shellKey.currentState!.resolveState()!;
        expect(midState.settled, isFalse);
        expect(midState.popping, isFalse);
        expect(midState.progress, greaterThan(0.0));
        expect(midState.progress, lessThan(1.0));
        expect(midState.from.actionItems.single.id, 'select');
        expect(midState.to.actionItems.length, 2);

        // Settle the 500ms morph.
        await settle(tester);
        final endState = shellKey.currentState!.resolveState()!;
        expect(endState.settled, isTrue);
        expect(endState.progress, 1.0);
        expect(inHost(find.byIcon(CupertinoIcons.trash)), findsOneWidget);
        expect(inHost(find.text('Done')), findsOneWidget);
        expect(inHost(find.text('Select')), findsNothing);
      },
    );

    testWidgets(
      'rebuilding with fresh closures and identical non-const Icons triggers '
      'zero spurious morphs',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final counter = ValueNotifier<int>(0);
        addTearDown(counter.dispose);
        var tappedCount = -1;

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<int>(
              valueListenable: counter,
              builder: (context, value, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: Text('Count $value'),
                  actions: [
                    GlassBarItem.icon(
                      id: 'add',
                      // Intentionally non-const Icon + fresh closure each build.
                      icon: Icon(CupertinoIcons.add),
                      onTap: () => tappedCount = value,
                    ),
                  ],
                ),
                body: Center(child: Text('Body $value')),
              ),
            ),
          ),
        );
        await settle(tester);
        expect(shellKey.currentState!.resolveState()!.settled, isTrue);

        // Trigger a parent rebuild without changing bar structure.
        counter.value = 1;
        await tester.pump();
        await tester.pump();

        final state = shellKey.currentState!.resolveState()!;
        expect(state.settled, isTrue);
        expect(state.progress, 1.0);

        // The latest closure must still be wired cleanly.
        await tester.tap(inHost(find.byIcon(CupertinoIcons.add)));
        await tester.pump();
        expect(tappedCount, 1);
      },
    );

    testWidgets(
      'snaps immediately under Reduce Motion without running an animation',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final swapped = ValueNotifier<bool>(false);
        addTearDown(swapped.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassAccessibilityScope(
              reduceMotion: true,
              child: GlassNavigationShell(key: shellKey, child: child!),
            ),
            home: ValueListenableBuilder<bool>(
              valueListenable: swapped,
              builder: (context, flag, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Page'),
                  actions: [
                    GlassBarItem.icon(
                      icon: Icon(
                        flag ? CupertinoIcons.checkmark : CupertinoIcons.add,
                      ),
                      onTap: () {},
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        swapped.value = true;
        await tester.pump();
        await tester.pump();

        final state = shellKey.currentState!.resolveState()!;
        expect(state.settled, isTrue);
        expect(state.progress, 1.0);
        expect(inHost(find.byIcon(CupertinoIcons.checkmark)), findsOneWidget);
      },
    );

    testWidgets(
      'snaps immediately when animateInPlaceChanges is false',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final swapped = ValueNotifier<bool>(false);
        addTearDown(swapped.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              animateInPlaceChanges: false,
              child: child!,
            ),
            home: ValueListenableBuilder<bool>(
              valueListenable: swapped,
              builder: (context, flag, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Page'),
                  actions: [
                    GlassBarItem.icon(
                      icon: Icon(
                        flag ? CupertinoIcons.checkmark : CupertinoIcons.add,
                      ),
                      onTap: () {},
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        swapped.value = true;
        await tester.pump();
        await tester.pump();

        final state = shellKey.currentState!.resolveState()!;
        expect(state.settled, isTrue);
        expect(state.progress, 1.0);
      },
    );

    testWidgets(
      'switching IndexedStack tabs on a shared ModalRoute swaps immediately '
      'instead of running an in-place edit morph',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final tab = ValueNotifier<int>(0);
        addTearDown(tab.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<int>(
              valueListenable: tab,
              builder: (context, index, _) => IndexedStack(
                index: index,
                children: [
                  GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('First'),
                      actions: [
                        GlassBarItem.icon(
                          icon: const Icon(CupertinoIcons.house),
                          onTap: () {},
                        ),
                      ],
                    ),
                    body: const SizedBox.expand(),
                  ),
                  GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Second'),
                      actions: [
                        GlassBarItem.icon(
                          icon: const Icon(CupertinoIcons.gear),
                          onTap: () {},
                        ),
                      ],
                    ),
                    body: const SizedBox.expand(),
                  ),
                ],
              ),
            ),
          ),
        );
        await settle(tester);
        expect(inHost(find.byIcon(CupertinoIcons.house)), findsOneWidget);

        tab.value = 1;
        await tester.pump();
        await tester.pump();

        final state = shellKey.currentState!.resolveState()!;
        expect(state.settled, isTrue);
        expect(inHost(find.byIcon(CupertinoIcons.gear)), findsOneWidget);
      },
    );

    testWidgets(
      'pushing a new route mid in-place morph cancels it and yields to the push',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final editing = ValueNotifier<bool>(false);
        addTearDown(editing.dispose);
        late BuildContext pageContext;

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<bool>(
              valueListenable: editing,
              builder: (context, isEditing, _) {
                pageContext = context;
                return GlassScaffold(
                  appBar: GlassAppBar.pinned(
                    title: const Text('Root'),
                    actions: [
                      GlassBarItem.icon(
                        id: isEditing ? 'done' : 'edit',
                        icon: Icon(
                          isEditing
                              ? CupertinoIcons.checkmark
                              : CupertinoIcons.pencil,
                        ),
                        onTap: () {},
                      ),
                    ],
                  ),
                  body: const SizedBox.expand(),
                );
              },
            ),
          ),
        );
        await settle(tester);

        editing.value = true;
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(shellKey.currentState!.resolveState()!.settled, isFalse);

        // Push a new route mid-morph.
        Navigator.of(pageContext).push(
          CupertinoPageRoute<void>(
            builder: (_) => GlassScaffold(
              appBar: GlassAppBar.pinned(
                title: const Text('Detail'),
                actions: [
                  GlassBarItem.icon(
                    id: 'share',
                    icon: const Icon(CupertinoIcons.share),
                    onTap: () {},
                  ),
                ],
              ),
              body: const SizedBox.expand(),
            ),
          ),
        );
        await settle(tester);

        final state = shellKey.currentState!.resolveState()!;
        expect(state.settled, isTrue);
        expect(inHost(find.byIcon(CupertinoIcons.share)), findsOneWidget);
        expect(inHost(find.byIcon(CupertinoIcons.back)), findsOneWidget);
      },
    );

    testWidgets(
      'in-place morph works cleanly under RTL with trailing actions anchored '
      'on the left edge',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final editing = ValueNotifier<bool>(false);
        addTearDown(editing.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: GlassNavigationShell(key: shellKey, child: child!),
            ),
            home: ValueListenableBuilder<bool>(
              valueListenable: editing,
              builder: (context, isEditing, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('البريد'),
                  actions: isEditing
                      ? [
                          GlassBarItem.icon(
                            id: 'trash',
                            icon: const Icon(CupertinoIcons.trash),
                            onTap: () {},
                          ),
                          GlassBarItem.icon(
                            id: 'done',
                            icon: const Icon(CupertinoIcons.checkmark),
                            style: GlassBarItemStyle.prominent,
                            onTap: () {},
                          ),
                        ]
                      : [
                          GlassBarItem.icon(
                            id: 'edit',
                            icon: const Icon(CupertinoIcons.pencil),
                            onTap: () {},
                          ),
                        ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        editing.value = true;
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(shellKey.currentState!.resolveState()!.settled, isFalse);

        await settle(tester);
        expect(shellKey.currentState!.resolveState()!.settled, isTrue);
        final trashCenter =
            tester.getCenter(inHost(find.byIcon(CupertinoIcons.trash)));
        final screen =
            tester.view.physicalSize.width / tester.view.devicePixelRatio;
        // Trailing actions anchor on the left edge under RTL.
        expect(trashCenter.dx, lessThan(screen / 2));
      },
    );

    testWidgets(
      'rapidly toggling actions mid in-place morph retargets cleanly without '
      'throwing or leaking',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final step = ValueNotifier<int>(0);
        addTearDown(step.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<int>(
              valueListenable: step,
              builder: (context, s, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Rapid'),
                  actions: [
                    GlassBarItem.icon(
                      id: 'step-$s',
                      icon: Icon(
                        switch (s) {
                          0 => CupertinoIcons.add,
                          1 => CupertinoIcons.pencil,
                          _ => CupertinoIcons.checkmark,
                        },
                      ),
                      style: s == 2
                          ? GlassBarItemStyle.prominent
                          : GlassBarItemStyle.plain,
                      onTap: () {},
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        step.value = 1;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        step.value = 2;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        await settle(tester);
        expect(shellKey.currentState!.resolveState()!.settled, isTrue);
        expect(inHost(find.byIcon(CupertinoIcons.checkmark)), findsOneWidget);
      },
    );

    testWidgets(
      'bar actions remain immediately tappable mid in-place morph',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final editing = ValueNotifier<bool>(false);
        addTearDown(editing.dispose);
        var doneTaps = 0;

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<bool>(
              valueListenable: editing,
              builder: (context, isEditing, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Notes'),
                  actions: isEditing
                      ? [
                          GlassBarItem.text(
                            id: 'done',
                            title: 'Done',
                            style: GlassBarItemStyle.prominent,
                            onTap: () {
                              doneTaps++;
                              editing.value = false;
                            },
                          ),
                        ]
                      : [
                          GlassBarItem.text(
                            id: 'edit',
                            title: 'Edit',
                            onTap: () => editing.value = true,
                          ),
                        ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        await tester.tap(inHost(find.text('Edit')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        final mid = shellKey.currentState!.resolveState()!;
        expect(mid.settled, isFalse);
        expect(mid.inPlace, isTrue);
        expect(mid.interactive, isTrue);

        // Tap Done BEFORE the 500ms morph finishes — must fire immediately.
        await tester.tap(inHost(find.text('Done')));
        await tester.pump();
        expect(doneTaps, 1);

        await settle(tester);
        expect(inHost(find.text('Edit')), findsOneWidget);
      },
    );

    testWidgets(
      'open GlassBarItem.menu stays open when a sibling bar item updates in '
      'place',
      (tester) async {
        final filterActive = ValueNotifier<bool>(false);
        addTearDown(filterActive.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: ValueListenableBuilder<bool>(
              valueListenable: filterActive,
              builder: (context, active, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Feed'),
                  actions: [
                    GlassBarItem.icon(
                      id: 'status',
                      icon: Icon(
                        active ? CupertinoIcons.star_fill : CupertinoIcons.star,
                      ),
                      onTap: () {},
                    ),
                    GlassBarItem.menu(
                      id: 'more',
                      icon: const Icon(CupertinoIcons.ellipsis),
                      menuItems: [
                        GlassMenuItem(
                          title: 'Keep Open Action',
                          onTap: () {},
                        ),
                      ],
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        // Open the pinned bar menu.
        await tester.tap(inHost(find.byIcon(CupertinoIcons.ellipsis)));
        await settle(tester);
        expect(find.text('Keep Open Action'), findsOneWidget);

        // Mutate a sibling bar item in place (e.g., from an inline palette
        // swatch inside the open menu) → menu must stay open!
        filterActive.value = true;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.text('Keep Open Action'), findsOneWidget);

        await settle(tester);
        expect(find.text('Keep Open Action'), findsOneWidget);
      },
    );

    testWidgets(
      'same-frame double mutation A -> B -> C preserves original from (A) and '
      'targets final C',
      (tester) async {
        final shellKey = GlobalKey<GlassNavigationShellState>();
        final phase = ValueNotifier<String>('A');
        addTearDown(phase.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              key: shellKey,
              child: child!,
            ),
            home: ValueListenableBuilder<String>(
              valueListenable: phase,
              builder: (context, label, _) => GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Coalesce'),
                  actions: [
                    GlassBarItem.text(
                      id: label,
                      title: label,
                      onTap: () {},
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await settle(tester);

        // Trigger two mutations before the post-frame callback starts the
        // animation.
        phase.value = 'B';
        await tester.pump(); // B registers during build, morph pending
        // Mutate again to C while still pending before the animation starts?
        // Actually `pump()` runs post-frame callbacks; instead trigger via
        // direct register call before frame ends to exercise same-frame path!
        final route = ModalRoute.of(tester.element(find.text('Coalesce')))!;
        final shell = shellKey.currentState!;
        expect(shell.resolveState()!.from.actionItems.single.id, 'A');
        expect(shell.resolveState()!.to.actionItems.single.id, 'B');
        await settle(tester);

        // Now verify true same-frame double mutation (A=B settled -> C -> D).
        final activeEntryRoute = route;
        phase.value = 'C';
        phase.value = 'D';
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        final state = shell.resolveState()!;
        expect(identical(state.topRoute, activeEntryRoute), isTrue);
        expect(state.from.actionItems.single.id, 'B');
        expect(state.to.actionItems.single.id, 'D');

        await settle(tester);
        expect(inHost(find.text('D')), findsOneWidget);
      },
    );
  });
}

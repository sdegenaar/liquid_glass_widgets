import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart';

/// iPhone Duo's outer display in portrait (iOS 27.1 simulator metrics).
const _duoOuterPortrait = Size(466, 678);
const _duoOuterPortraitPadding = EdgeInsets.fromLTRB(0, 0, 84, 34);

void main() {
  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  Widget cupertinoShellApp(
    Widget home, {
    bool shell = true,
    Brightness brightness = Brightness.light,
    Color? primaryColor,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    return CupertinoApp(
      theme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: primaryColor,
      ),
      builder: (context, child) {
        final content = shell ? GlassNavigationShell(child: child!) : child!;
        return Directionality(
          textDirection: textDirection,
          child: content,
        );
      },
      home: home,
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump();
  }

  Finder inHost(Finder matching) => find.descendant(
        of: find.byType(GlassNavPinnedHost),
        matching: matching,
      );

  Finder inBar(Finder matching) => find.descendant(
        of: find.byType(GlassAppBar),
        matching: matching,
      );

  Widget modelTrigger(String model, {Key? rowKey}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          key: rowKey,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.sparkles, size: 16),
            const SizedBox(width: 6),
            Text(model),
            const SizedBox(width: 4),
            const Icon(CupertinoIcons.chevron_down, size: 14),
          ],
        ),
      );

  Widget buildHost({
    required double barWidth,
    required GlassNavBarRegistration to,
    GlassNavBarRegistration? from,
    double progress = 1.0,
    bool settled = true,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    return Directionality(
      textDirection: textDirection,
      child: CupertinoApp(
        builder: (context, child) => Directionality(
          textDirection: textDirection,
          child: child!,
        ),
        home: Builder(
          builder: (context) {
            final route = ModalRoute.of(context)!;
            final state = GlassNavPinnedState(
              from: from ?? to,
              to: to,
              progress: progress,
              coverage: 0.0,
              settled: settled,
              topRoute: route,
            );
            return Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: barWidth,
                height: 400,
                child: Stack(
                  children: [
                    GlassNavPinnedHost(state: state),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void setDuoScreen(WidgetTester tester) {
    const dpr = 3.0;
    tester.view
      ..devicePixelRatio = dpr
      ..physicalSize = _duoOuterPortrait * dpr
      ..viewPadding = FakeViewPadding(
        left: _duoOuterPortraitPadding.left * dpr,
        top: _duoOuterPortraitPadding.top * dpr,
        right: _duoOuterPortraitPadding.right * dpr,
        bottom: _duoOuterPortraitPadding.bottom * dpr,
      )
      ..padding = FakeViewPadding(
        left: _duoOuterPortraitPadding.left * dpr,
        top: _duoOuterPortraitPadding.top * dpr,
        right: _duoOuterPortraitPadding.right * dpr,
        bottom: _duoOuterPortraitPadding.bottom * dpr,
      );
    addTearDown(tester.view.reset);
  }

  // ===========================================================================
  // 1. API construction, assertions, defaults & group metrics
  // ===========================================================================
  group('GlassBarItem.menu(child:) API construction and defaults', () {
    test('icon-only menu preserves exact defaults, goesVertical, and stretch',
        () {
      const icon = Icon(CupertinoIcons.ellipsis);
      final item = const GlassBarItem.menu(
        icon: icon,
        menuItems: [],
        background: GlassBarItemBackground.separate,
      ) as GlassBarMenuItem;

      expect(item.icon, same(icon));
      expect(item.child, isNull);
      expect(item.content, same(icon));
      expect(item.hasTap, isTrue);
      expect(item.goesVertical, isTrue);

      final group = groupGlassNavBarItems([item]).single;
      expect(group.stretch, GlassNavPinnedMetrics.buttonStretch);
    });

    test('child-backed menu sets content, horizontal default, and pill stretch',
        () {
      const trigger = Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(CupertinoIcons.sparkles), Text('Gemini 3')],
      );
      final item = const GlassBarItem.menu(
        child: trigger,
        id: 'model',
        menuItems: [],
        background: GlassBarItemBackground.separate,
      ) as GlassBarMenuItem;

      expect(item.icon, isNull);
      expect(item.child, same(trigger));
      expect(item.content, same(trigger));
      expect(item.id, 'model');
      expect(item.hasTap, isTrue);
      expect(item.goesVertical, isFalse);

      final group = groupGlassNavBarItems([item]).single;
      expect(group.stretch, GlassNavPinnedMetrics.capsuleStretch);
    });

    test('child-backed menu respects explicit axisBehavior overrides', () {
      final vertical = const GlassBarItem.menu(
        child: Text('AI'),
        menuItems: [],
        axisBehavior: GlassBarItemAxisBehavior.verticalPreferred,
      ) as GlassBarMenuItem;
      final horizontal = const GlassBarItem.menu(
        child: Text('AI'),
        menuItems: [],
        axisBehavior: GlassBarItemAxisBehavior.horizontalOnly,
      ) as GlassBarMenuItem;

      expect(vertical.goesVertical, isTrue);
      expect(horizontal.goesVertical, isFalse);
    });

    test('asserts when neither icon nor child is provided', () {
      expect(
        () => GlassBarItem.menu(menuItems: const []),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => GlassBarMenuItem(menuItems: const []),
        throwsA(isA<AssertionError>()),
      );
    });

    test('asserts when both icon and child are provided', () {
      expect(
        () => GlassBarItem.menu(
          icon: const Icon(CupertinoIcons.ellipsis),
          child: const Text('More'),
          menuItems: const [],
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => GlassBarMenuItem(
          icon: const Icon(CupertinoIcons.ellipsis),
          child: const Text('More'),
          menuItems: const [],
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('prominent child-backed menu defaults to separate and rejects shared',
        () {
      final prominent = const GlassBarItem.menu(
        child: Text('Select'),
        menuItems: [],
        style: GlassBarItemStyle.prominent,
      ) as GlassBarMenuItem;
      expect(prominent.background, GlassBarItemBackground.separate);
      expect(prominent.goesVertical, isFalse);

      expect(
        () => GlassBarItem.menu(
          child: const Text('Select'),
          menuItems: const [],
          style: GlassBarItemStyle.prominent,
          background: GlassBarItemBackground.shared,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  // ===========================================================================
  // 2. Layout, intrinsic width, vertical centering & in-route / hoisted parity
  // ===========================================================================
  group('layout, intrinsic sizing, and hoisted/in-route parity', () {
    for (final useShell in [true, false]) {
      testWidgets(
          'complex Row trigger sizes intrinsically wider than icon slot with zero overflow (shell: $useShell)',
          (tester) async {
        const rowKey = Key('model_trigger_row');
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Chat'),
              actions: [
                GlassBarItem.menu(
                  id: 'model_selector',
                  child: modelTrigger('Gemini 3 Pro', rowKey: rowKey),
                  menuItems: [
                    GlassMenuItem(title: 'Gemini 3', onTap: () {}),
                    GlassMenuItem(title: 'Gemini 3 Pro', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        final rowRect = tester.getRect(scope(find.byKey(rowKey)));
        final textRect = tester.getRect(scope(find.text('Gemini 3 Pro')));
        final capsuleButton = scope(find.byType(GlassButton));
        final capsuleRect = tester.getRect(capsuleButton);

        expect(rowRect.width, greaterThan(GlassNavPinnedMetrics.slot));
        // Capsule encloses the Row plus its 12pt horizontal padding on both sides.
        expect(capsuleRect.width, closeTo(rowRect.width + 24, 1.0));
        expect(capsuleRect.height, closeTo(GlassNavPinnedMetrics.slot, 0.5));
        expect(textRect.center.dy, closeTo(capsuleRect.center.dy, 1.0));
      });

      testWidgets(
          'bare Text child is vertically centered inside glass capsule (shell: $useShell)',
          (tester) async {
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Chat'),
              actions: [
                GlassBarItem.menu(
                  background: GlassBarItemBackground.separate,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('Model'),
                  ),
                  menuItems: [
                    GlassMenuItem(title: 'Model A', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        final textRect = tester.getRect(scope(find.text('Model')));
        final capsuleRect = tester.getRect(scope(find.byType(GlassButton)));
        expect(textRect.center.dy, closeTo(capsuleRect.center.dy, 1.0));
      });

      testWidgets(
          'icon-backed GlassBarItem.menu keeps fixed square slot (shell: $useShell)',
          (tester) async {
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Notes'),
              actions: [
                GlassBarItem.menu(
                  icon: const Icon(CupertinoIcons.ellipsis),
                  background: GlassBarItemBackground.separate,
                  menuItems: [
                    GlassMenuItem(title: 'Share', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        final capsuleRect = tester.getRect(scope(find.byType(GlassButton)));
        expect(capsuleRect.width,
            closeTo(GlassNavPinnedMetrics.backDiameter, 0.5));
        expect(capsuleRect.height,
            closeTo(GlassNavPinnedMetrics.backDiameter, 0.5));
      });

      testWidgets(
          'shared capsule combines icon item and custom-child menu item cleanly (shell: $useShell)',
          (tester) async {
        var searchTapped = 0;
        var picked = '';
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Workspace'),
              actions: [
                GlassBarItem.icon(
                  icon: const Icon(CupertinoIcons.search),
                  label: 'Search',
                  onTap: () => searchTapped++,
                ),
                GlassBarItem.menu(
                  child: modelTrigger('Gemini 3'),
                  menuItems: [
                    GlassMenuItem(
                      title: 'Flash',
                      onTap: () => picked = 'Flash',
                    ),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        // Both items share one glass capsule.
        expect(scope(find.byType(GlassButton)), findsOneWidget);

        await tester.tap(scope(find.byIcon(CupertinoIcons.search)));
        await tester.pump();
        expect(searchTapped, 1);
        expect(find.text('Flash'), findsNothing);

        await tester.tap(scope(find.text('Gemini 3')));
        await tester.pumpAndSettle();
        expect(find.text('Flash'), findsOneWidget);

        await tester.tap(find.text('Flash'));
        await tester.pumpAndSettle();
        expect(picked, 'Flash');
      });

      testWidgets(
          'background: none custom-child menu renders bare and opens GlassMenu (shell: $useShell)',
          (tester) async {
        var picked = '';
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Studio'),
              actions: [
                GlassBarItem.menu(
                  background: GlassBarItemBackground.none,
                  child: const SizedBox(
                    height: 32,
                    child: Center(child: Text('Bare Trigger')),
                  ),
                  menuItems: [
                    GlassMenuItem(
                      title: 'Option One',
                      onTap: () => picked = 'Option One',
                    ),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        expect(scope(find.byType(GlassButton)), findsNothing);

        await tester.tap(scope(find.text('Bare Trigger')));
        await tester.pumpAndSettle();
        expect(find.text('Option One'), findsOneWidget);

        await tester.tap(find.text('Option One'));
        await tester.pumpAndSettle();
        expect(picked, 'Option One');
      });
    }
  });

  // ===========================================================================
  // 3. Dynamic state updates, menu selection & useRootOverlay
  // ===========================================================================
  group('interaction, dynamic trigger resizing, and useRootOverlay', () {
    for (final useShell in [true, false]) {
      testWidgets(
          'selecting a menu item updates child label and resizes capsule cleanly (shell: $useShell)',
          (tester) async {
        var selected = 'AI';

        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          StatefulBuilder(
            builder: (context, setState) {
              return GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Chat'),
                  actions: [
                    GlassBarItem.menu(
                      id: 'model',
                      child: modelTrigger(selected),
                      menuItems: [
                        GlassMenuItem(
                          title: 'AI',
                          onTap: () => setState(() => selected = 'AI'),
                        ),
                        GlassMenuItem(
                          title: 'Gemini 2.5 Pro',
                          onTap: () =>
                              setState(() => selected = 'Gemini 2.5 Pro'),
                        ),
                      ],
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              );
            },
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        final initialWidth =
            tester.getSize(scope(find.byType(GlassButton))).width;

        await tester.tap(scope(find.text('AI')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gemini 2.5 Pro'));
        await settle(tester);

        final updatedWidth =
            tester.getSize(scope(find.byType(GlassButton))).width;
        expect(updatedWidth, greaterThan(initialWidth + 40));
      });
    }

    testWidgets(
        'useRootOverlay: true portals custom-child menu above a clipped nested Navigator',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 320,
              height: 120,
              child: Navigator(
                onGenerateRoute: (_) => CupertinoPageRoute<void>(
                  builder: (_) => GlassScaffold(
                    appBar: GlassAppBar.pinned(
                      title: const Text('Pane'),
                      actions: [
                        GlassBarItem.menu(
                          useRootOverlay: true,
                          child: modelTrigger('Model'),
                          menuItems: [
                            GlassMenuItem(title: 'Alpha', onTap: () {}),
                            GlassMenuItem(title: 'Beta', onTap: () {}),
                            GlassMenuItem(title: 'Gamma', onTap: () {}),
                            GlassMenuItem(title: 'Delta', onTap: () {}),
                          ],
                        ),
                      ],
                    ),
                    body: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await settle(tester);

      await tester.tap(find.text('Model'));
      await tester.pumpAndSettle();

      // The menu expands past the 120pt clipped nested Navigator height because
      // it portals into the root overlay.
      final deltaRect = tester.getRect(find.text('Delta'));
      expect(deltaRect.bottom, greaterThan(120));
    });
  });

  // ===========================================================================
  // 4. Prominent / tintColor contrast propagation & RTL
  // ===========================================================================
  group('styling, contrast propagation, and RTL', () {
    for (final useShell in [true, false]) {
      testWidgets(
          'prominent and bright tintColor flip foreground text and icon contrast (shell: $useShell)',
          (tester) async {
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          primaryColor: CupertinoColors.systemBlue,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Models'),
              leading: [
                GlassBarItem.menu(
                  style: GlassBarItemStyle.prominent,
                  child: modelTrigger('Pro'),
                  menuItems: [GlassMenuItem(title: 'Pro', onTap: () {})],
                ),
              ],
              actions: [
                GlassBarItem.menu(
                  background: GlassBarItemBackground.separate,
                  tintColor: CupertinoColors.systemYellow,
                  child: modelTrigger('Fast'),
                  menuItems: [GlassMenuItem(title: 'Fast', onTap: () {})],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        final proText = tester.element(scope(find.text('Pro')));
        final fastText = tester.element(scope(find.text('Fast')));

        expect(
          DefaultTextStyle.of(proText).style.color,
          const Color(0xFFFFFFFF),
        );
        expect(IconTheme.of(proText).color, const Color(0xFFFFFFFF));

        expect(
          DefaultTextStyle.of(fastText).style.color,
          const Color(0xFF000000),
        );
        expect(IconTheme.of(fastText).color, const Color(0xFF000000));
      });

      testWidgets(
          'RTL restores ambient direction inside custom menu child (shell: $useShell)',
          (tester) async {
        await tester.pumpWidget(cupertinoShellApp(
          shell: useShell,
          textDirection: TextDirection.rtl,
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Models'),
              actions: [
                GlassBarItem.menu(
                  child: modelTrigger('Gemini'),
                  menuItems: [GlassMenuItem(title: 'Gemini', onTap: () {})],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final scope = useShell ? inHost : inBar;
        final sparklesRect =
            tester.getRect(scope(find.byIcon(CupertinoIcons.sparkles)));
        final chevronRect =
            tester.getRect(scope(find.byIcon(CupertinoIcons.chevron_down)));
        // In RTL, the leading sparkles icon sits to the physical RIGHT of the
        // trailing chevron.
        expect(sparklesRect.center.dx, greaterThan(chevronRect.center.dx));
      });
    }
  });

  // ===========================================================================
  // 5. Horizontal overflow collapsing & live re-measurement
  // ===========================================================================
  group('GlassNavPinnedHost horizontal overflow for custom-child menus', () {
    testWidgets(
        'measures wide custom-child menu live and collapses its items into ••• when narrow',
        (tester) async {
      var chosen = '';

      await tester.pumpWidget(
        buildHost(
          barWidth: 160,
          to: GlassNavBarRegistration(
            showsBackButton: true,
            horizontalInset: 0,
            actions: [
              GlassBarItem.menu(
                id: 'model',
                useRootOverlay: true,
                visibilityPriority: GlassBarItemVisibilityPriority.low,
                child: const SizedBox(
                  width: 150,
                  height: 32,
                  child: Center(child: Text('Very Wide Model')),
                ),
                menuItems: [
                  GlassMenuItem(
                    title: 'Gemini 3',
                    onTap: () => chosen = 'Gemini 3',
                  ),
                  GlassMenuItem(
                    title: 'Gemini 3 Pro',
                    onTap: () => chosen = 'Gemini 3 Pro',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await settle(tester);

      // Zero overlap errors; wide custom trigger was evicted into `•••`.
      expect(find.text('Very Wide Model'), findsNothing);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);

      await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
      await tester.pumpAndSettle();
      expect(find.text('Gemini 3'), findsOneWidget);
      expect(find.text('Gemini 3 Pro'), findsOneWidget);

      await tester.tap(find.text('Gemini 3 Pro'));
      await tester.pumpAndSettle();
      expect(chosen, 'Gemini 3 Pro');
    });

    testWidgets(
        're-measures when custom menu trigger grows wider and restores when bar widens',
        (tester) async {
      Widget buildWith({required double barWidth, required double childWidth}) {
        return buildHost(
          barWidth: barWidth,
          to: GlassNavBarRegistration(
            showsBackButton: true,
            horizontalInset: 0,
            actions: [
              GlassBarItem.menu(
                id: 'model',
                child: SizedBox(
                  width: childWidth,
                  height: 32,
                  child: const Center(child: Text('Switch')),
                ),
                menuItems: [
                  GlassMenuItem(title: 'Choice A', onTap: () {}),
                ],
              ),
            ],
          ),
        );
      }

      // Fits initially: 44 (back) + 8 + 80 = 132 <= 180.
      await tester.pumpWidget(buildWith(barWidth: 180, childWidth: 80));
      await settle(tester);
      expect(find.text('Switch'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsNothing);

      // Child grows to 160pt: 44 + 8 + 160 = 212 > 180 -> collapses to `•••`.
      await tester.pumpWidget(buildWith(barWidth: 180, childWidth: 160));
      await settle(tester);
      expect(find.text('Switch'), findsNothing);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);

      // Bar widens to 260pt: 44 + 8 + 160 = 212 <= 260 -> restores trigger.
      await tester.pumpWidget(buildWith(barWidth: 260, childWidth: 160));
      await settle(tester);
      expect(find.text('Switch'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsNothing);
    });

    testWidgets(
        'still reports overlap error after flush when a growing passive custom item cannot be evicted',
        (tester) async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        Widget buildPassive(double childWidth) => buildHost(
              barWidth: 180,
              to: GlassNavBarRegistration(
                showsBackButton: true,
                horizontalInset: 0,
                actions: [
                  GlassBarItem.custom(
                    id: 'status',
                    background: GlassBarItemBackground.none,
                    child: SizedBox(width: childWidth, height: 32),
                  ),
                ],
              ),
            );

        // Fits initially: 44 + 80 <= 180.
        await tester.pumpWidget(buildPassive(80));
        await settle(tester);
        expect(errors, isEmpty);

        // Grows to 160pt: passive standard item cannot be evicted -> must report
        // the real overlap once the pending measurement flushes.
        await tester.pumpWidget(buildPassive(160));
        await settle(tester);
      } finally {
        FlutterError.onError = previous;
      }

      expect(
        errors.map((e) => e.exceptionAsString()),
        contains(contains('leading and trailing clusters overlap')),
      );
    });

    testWidgets(
        'still reports overlap error after flush when growing evictable menu cannot resolve overlap',
        (tester) async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        Widget buildUnresolvable(double childWidth) => buildHost(
              barWidth: 160,
              to: GlassNavBarRegistration(
                showsBackButton: false,
                horizontalInset: 0,
                leading: [
                  const GlassBarItem.custom(
                    id: 'badge',
                    background: GlassBarItemBackground.none,
                    child: SizedBox(width: 120, height: 32),
                  ),
                ],
                actions: [
                  GlassBarItem.menu(
                    id: 'model',
                    background: GlassBarItemBackground.separate,
                    child: SizedBox(width: childWidth, height: 32),
                    menuItems: [
                      GlassMenuItem(title: 'Choice A', onTap: () {}),
                    ],
                  ),
                ],
              ),
            );

        // Fits initially: 120 + 36 = 156 <= 160.
        await tester.pumpWidget(buildUnresolvable(36));
        await settle(tester);
        expect(errors, isEmpty);

        // Grows to 44pt: 120 + 44 = 164 > 160. Replacing a 44pt menu with a
        // 44pt `•••` cannot narrow the bar, so once the pending evictable
        // measurement flushes, the real overlap must still be reported.
        await tester.pumpWidget(buildUnresolvable(44));
        await settle(tester);
      } finally {
        FlutterError.onError = previous;
      }

      expect(
        errors.map((e) => e.exceptionAsString()),
        contains(contains('leading and trailing clusters overlap')),
      );
    });
  });

  // ===========================================================================
  // 6. iPhone Duo vertical strip (axisBehavior)
  // ===========================================================================
  group('iPhone Duo vertical strip axisBehavior', () {
    testWidgets(
      'child-backed menu stays in horizontal row under automatic while icon menu moves to vertical strip',
      (tester) async {
        setDuoScreen(tester);
        var picked = '';

        await tester.pumpWidget(cupertinoShellApp(
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Chat'),
              actions: [
                GlassBarItem.menu(
                  id: 'model',
                  child: modelTrigger('Gemini'),
                  menuItems: [
                    GlassMenuItem(
                      title: 'Gemini 3',
                      onTap: () => picked = 'Gemini 3',
                    ),
                  ],
                ),
                GlassBarItem.menu(
                  id: 'more',
                  icon: const Icon(CupertinoIcons.ellipsis),
                  menuItems: [
                    GlassMenuItem(title: 'Settings', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        // The custom-child menu sits in the horizontal row (left of the 84pt
        // trailing strip) while the icon menu sits inside the trailing strip.
        final customRect = tester.getRect(inHost(find.text('Gemini')));
        final iconRect =
            tester.getRect(inHost(find.byIcon(CupertinoIcons.ellipsis)));
        final contentRight =
            _duoOuterPortrait.width - _duoOuterPortraitPadding.right;

        expect(customRect.right, lessThanOrEqualTo(contentRight));
        expect(iconRect.left, greaterThanOrEqualTo(contentRight));

        // Tapping the horizontal custom-child menu opens its menu cleanly.
        await tester.tap(inHost(find.text('Gemini')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gemini 3'));
        await tester.pumpAndSettle();
        expect(picked, 'Gemini 3');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'verticalPreferred places a compact custom-child menu inside the 48pt strip',
      (tester) async {
        setDuoScreen(tester);
        var picked = '';

        await tester.pumpWidget(cupertinoShellApp(
          GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Chat'),
              actions: [
                GlassBarItem.menu(
                  id: 'compact_model',
                  axisBehavior: GlassBarItemAxisBehavior.verticalPreferred,
                  child: const SizedBox(
                    height: 36,
                    child: Center(child: Text('AI')),
                  ),
                  menuItems: [
                    GlassMenuItem(
                      title: 'Compact Pick',
                      onTap: () => picked = 'Compact Pick',
                    ),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ));
        await settle(tester);

        final contentRight =
            _duoOuterPortrait.width - _duoOuterPortraitPadding.right;
        final textRect = tester.getRect(inHost(find.text('AI')));
        expect(textRect.left, greaterThanOrEqualTo(contentRight));

        await tester.tap(inHost(find.text('AI')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Compact Pick'));
        await tester.pumpAndSettle();
        expect(picked, 'Compact Pick');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  // ===========================================================================
  // 7. Semantics & keyboard accessibility
  // ===========================================================================
  group('semantics and keyboard accessibility', () {
    for (final useShell in [true, false]) {
      testWidgets(
          'label: null merges child text as button label; explicit label overrides it (shell: $useShell)',
          (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(cupertinoShellApp(
            shell: useShell,
            GlassScaffold(
              appBar: GlassAppBar.pinned(
                title: const Text('Chat'),
                leading: [
                  GlassBarItem.menu(
                    child: modelTrigger('Gemini 3'),
                    menuItems: [GlassMenuItem(title: 'A', onTap: () {})],
                  ),
                ],
                actions: [
                  GlassBarItem.menu(
                    label: 'Choose model',
                    child: modelTrigger('Pro'),
                    menuItems: [GlassMenuItem(title: 'B', onTap: () {})],
                  ),
                ],
              ),
              body: const SizedBox.expand(),
            ),
          ));
          await settle(tester);

          final mergedNode =
              tester.getSemantics(find.bySemanticsLabel('Gemini 3'));
          expect(mergedNode.flagsCollection.isButton, isTrue);

          final overrideNode =
              tester.getSemantics(find.bySemanticsLabel('Choose model'));
          expect(overrideNode.flagsCollection.isButton, isTrue);
          expect(find.bySemanticsLabel('Pro'), findsNothing);
        } finally {
          handle.dispose();
        }
      });
    }

    testWidgets(
        'in-route custom-child menu opens with Enter and closes with Escape',
        (tester) async {
      await tester.pumpWidget(cupertinoShellApp(
        shell: false,
        GlassScaffold(
          appBar: GlassAppBar.pinned(
            title: const Text('Keyboard'),
            actions: [
              GlassBarItem.menu(
                label: 'Model selector',
                child: modelTrigger('Gemini 3'),
                menuItems: [
                  GlassMenuItem(title: 'Keyboard Choice', onTap: () {}),
                ],
              ),
            ],
          ),
          body: const SizedBox.expand(),
        ),
      ));
      await settle(tester);

      final focusFinder = find.descendant(
        of: find.byType(GlassButtonGroup),
        matching: find.byWidgetPredicate(
          (w) => w is Focus && w.canRequestFocus,
        ),
      );
      final focusNode = tester.widget<Focus>(focusFinder.first).focusNode;
      expect(focusNode, isNotNull);
      focusNode!.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Keyboard Choice'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Keyboard Choice'), findsNothing);
    });
  });

  // ===========================================================================
  // 8. Route transitions, icon <-> child morph & mid-open dismiss
  // ===========================================================================
  group('route transitions and lifecycle hygiene', () {
    testWidgets(
        'morphs smoothly between icon-backed menu and custom-child menu sharing an id across routes',
        (tester) async {
      late BuildContext rootContext;

      await tester.pumpWidget(cupertinoShellApp(
        Builder(
          builder: (context) {
            rootContext = context;
            return GlassScaffold(
              appBar: GlassAppBar.pinned(
                title: const Text('Home'),
                actions: [
                  GlassBarItem.menu(
                    id: 'mode_menu',
                    icon: const Icon(CupertinoIcons.ellipsis),
                    background: GlassBarItemBackground.separate,
                    menuItems: [
                      GlassMenuItem(title: 'Home Action', onTap: () {}),
                    ],
                  ),
                ],
              ),
              body: const SizedBox.expand(),
            );
          },
        ),
      ));
      await settle(tester);

      final circleWidth =
          tester.getSize(inHost(find.byType(GlassButton))).width;
      expect(circleWidth, closeTo(GlassNavPinnedMetrics.backDiameter, 0.5));

      // Push route where the same id becomes a wide custom-child menu.
      Navigator.of(rootContext).push(
        CupertinoPageRoute<void>(
          builder: (_) => GlassScaffold(
            appBar: GlassAppBar.pinned(
              title: const Text('Detail'),
              actions: [
                GlassBarItem.menu(
                  id: 'mode_menu',
                  background: GlassBarItemBackground.separate,
                  child: modelTrigger('Gemini 3 Pro'),
                  menuItems: [
                    GlassMenuItem(title: 'Detail Action', onTap: () {}),
                  ],
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await settle(tester);

      expect(inHost(find.text('Gemini 3 Pro')), findsOneWidget);
      final pillWidth =
          tester.getSize(inHost(find.byType(GlassButton)).last).width;
      expect(pillWidth, greaterThan(circleWidth + 40));

      // Open the custom-child menu, then pop underneath it — must dismiss
      // cleanly with zero leaks.
      await tester.tap(inHost(find.text('Gemini 3 Pro')));
      await tester.pumpAndSettle();
      expect(find.text('Detail Action'), findsOneWidget);

      Navigator.of(rootContext).pop();
      await settle(tester);

      expect(find.text('Detail Action'), findsNothing);
      expect(inHost(find.byIcon(CupertinoIcons.ellipsis)), findsOneWidget);
    });
  });
}

import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_backdrop_group_boundary.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/tab_bar_searchable_internal.dart'
    show SearchPill;

/// A premium glass layer as the engine builds it, joined to the enclosing
/// group like LiquidGlassLayer does. Offstage in the tests: what is checked
/// is the group bookkeeping, not the shader.
class _Member extends SingleChildRenderObjectWidget {
  const _Member({super.key, this.settings = const LiquidGlassSettings()});

  final LiquidGlassSettings settings;

  @override
  RenderLiquidGlassLayer createRenderObject(BuildContext context) {
    final key = GlassBackdropGroup.keyOf(context);
    return RenderLiquidGlassLayer(
      renderShader: null,
      devicePixelRatio: 3,
      settings: settings,
      shadows: const [],
      link: GeometryRenderLink(),
      backdropKey: key,
    )..sharedBackdrop = key != null;
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassLayer renderObject,
  ) {
    final key = GlassBackdropGroup.keyOf(context);
    renderObject
      ..settings = settings
      ..backdropKey = key
      ..sharedBackdrop = key != null;
  }
}

RenderLiquidGlassLayer _layer(WidgetTester tester, Key key) => tester
    .renderObject<RenderLiquidGlassLayer>(find.byKey(key, skipOffstage: false));

void main() {
  testWidgets('descendants share one key; none outside a group',
      (tester) async {
    BackdropKey? a, b, outside;
    await tester.pumpWidget(Column(
      children: [
        GlassBackdropGroup(
          child: Column(children: [
            Builder(builder: (context) {
              a = GlassBackdropGroup.keyOf(context);
              return const SizedBox();
            }),
            Builder(builder: (context) {
              b = GlassBackdropGroup.keyOf(context);
              return const SizedBox();
            }),
          ]),
        ),
        Builder(builder: (context) {
          outside = GlassBackdropGroup.keyOf(context);
          return const SizedBox();
        }),
      ],
    ));
    expect(a, isNotNull);
    expect(identical(a, b), isTrue);
    expect(outside, isNull);
  });

  testWidgets('the key survives rebuilds', (tester) async {
    BackdropKey? first, second;
    Widget app() => GlassBackdropGroup(
          child: Builder(builder: (context) {
            first ??= GlassBackdropGroup.keyOf(context);
            second = GlassBackdropGroup.keyOf(context);
            return const SizedBox();
          }),
        );
    await tester.pumpWidget(app());
    await tester.pumpWidget(app());
    expect(identical(first, second), isTrue);
  });

  testWidgets('a disabled group hands out no key and hides the outer one',
      (tester) async {
    BackdropKey? inner;
    await tester.pumpWidget(GlassBackdropGroup(
      child: GlassBackdropGroup(
        enabled: false,
        child: Builder(builder: (context) {
          inner = GlassBackdropGroup.keyOf(context);
          return const SizedBox();
        }),
      ),
    ));
    expect(inner, isNull);
  });

  group('members', () {
    const a = Key('a'), b = Key('b'), c = Key('c');

    Future<void> pump(WidgetTester tester, Widget Function(Widget) third,
            {bool withB = true}) =>
        tester.pumpWidget(Offstage(
          child: GlassBackdropGroup(
            child: Column(children: [
              const _Member(key: a),
              if (withB) const _Member(key: b),
              third(const _Member(key: c)),
            ]),
          ),
        ));

    testWidgets('share only with another member in the group', (tester) async {
      await pump(tester, (m) => m, withB: false);
      // Alone in the group: no other surface to share with, and the folded
      // frost weight would cost more than the separate pass.
      expect(_layer(tester, a).debugResolveSharing(), isFalse);
      expect(_layer(tester, c).debugResolveSharing(), isTrue);
      expect(_layer(tester, a).debugResolveSharing(), isTrue);
    });

    testWidgets(
        'stay out of the group under an opacity, at any value, fully '
        'opaque included', (tester) async {
      Future<void> fade(double opacity) => pump(
            tester,
            (m) => Opacity(opacity: opacity, child: m),
          );
      await fade(0.5);
      _layer(tester, a).debugResolveSharing();
      expect(_layer(tester, b).debugResolveSharing(), isTrue);
      expect(_layer(tester, a).debugResolveSharing(), isTrue);
      expect(_layer(tester, c).debugResolveSharing(), isFalse);
      final group = tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary, skipOffstage: false));
      expect(group.memberCount, 2);

      // At 1 the opacity may start a fade without the member painting again
      // (see opensRenderPassBelow), so it stays out.
      await fade(1);
      expect(_layer(tester, c).debugResolveSharing(), isFalse);
      expect(group.memberCount, 2);
    });

    testWidgets(
        'stay out of the group under a Transform with non-null filterQuality, '
        'stay in when filterQuality is null (#591)', (tester) async {
      await pump(
        tester,
        (m) => Transform.scale(
          scale: 0.85,
          filterQuality: FilterQuality.medium,
          child: m,
        ),
      );
      _layer(tester, a).debugResolveSharing();
      expect(_layer(tester, b).debugResolveSharing(), isTrue);
      expect(_layer(tester, a).debugResolveSharing(), isTrue);
      expect(_layer(tester, c).debugResolveSharing(), isFalse);
      final group = tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary, skipOffstage: false));
      expect(group.memberCount, 2);

      // Without filterQuality, Transform paints a normal TransformLayer (not an
      // ImageFilterLayer subpass), so the member remains in the group.
      await pump(
        tester,
        (m) => Transform.scale(
          scale: 0.85,
          child: m,
        ),
      );
      expect(_layer(tester, c).debugResolveSharing(), isTrue);
      expect(group.memberCount, 3);
    });

    testWidgets(
        'a fade that starts after the first paint finds the member '
        'already out of the group', (tester) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(milliseconds: 200),
        value: 1,
      );
      addTearDown(controller.dispose);
      // As in LiquidGlassLayer: the glass layer paints below a repaint
      // boundary, which a fade re-composites without painting it again.
      await pump(
        tester,
        (m) => FadeTransition(
          opacity: controller,
          child: RepaintBoundary(child: m),
        ),
      );
      for (final key in [a, b, c]) {
        _layer(tester, key).debugResolveSharing();
      }
      expect(_layer(tester, c).debugSharesBackdrop, isFalse);

      controller.value = 0.5;
      await tester.pump();
      // No repaint of c happened, and none was needed: it never held the
      // group's key.
      expect(_layer(tester, c).debugSharesBackdrop, isFalse);
      // The two members outside the fade still share.
      expect(_layer(tester, a).debugResolveSharing(), isTrue);
    });

    // #412: a backer is painted beneath the glass and the blur reads it back.
    // The shared read is taken when the first member paints, before a later
    // member's backer exists, and would be drawn over it.
    testWidgets('stay out of the group with a backer of their own',
        (tester) async {
      const backer = LiquidGlassSettings(backerColor: Color(0x59000000));
      await tester.pumpWidget(Offstage(
        child: GlassBackdropGroup(
          child: Column(children: const [
            _Member(key: a),
            _Member(key: b, settings: backer),
            _Member(key: c),
          ]),
        ),
      ));
      expect(_layer(tester, a).debugResolveSharing(), isFalse);
      expect(_layer(tester, b).debugResolveSharing(), isFalse);
      expect(_layer(tester, c).debugResolveSharing(), isTrue);
      expect(_layer(tester, a).debugResolveSharing(), isTrue);
      expect(_layer(tester, b).debugSharesBackdrop, isFalse);
      final group = tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary, skipOffstage: false));
      expect(group.memberCount, 2);
    });

    testWidgets('a fully transparent backer does not keep a member out',
        (tester) async {
      const clear = LiquidGlassSettings(backerColor: Color(0x00000000));
      await tester.pumpWidget(Offstage(
        child: GlassBackdropGroup(
          child: Column(children: const [
            _Member(key: a),
            _Member(key: b, settings: clear),
            _Member(key: c),
          ]),
        ),
      ));
      for (final key in [a, b, c]) {
        _layer(tester, key).debugResolveSharing();
      }
      expect(_layer(tester, b).debugResolveSharing(), isTrue);
    });

    testWidgets('leave the group when a backer is added, rejoin when removed',
        (tester) async {
      Future<void> pumpB(LiquidGlassSettings s) => tester.pumpWidget(Offstage(
            child: GlassBackdropGroup(
              child: Column(children: [
                const _Member(key: a),
                _Member(key: b, settings: s),
                const _Member(key: c),
              ]),
            ),
          ));
      await pumpB(const LiquidGlassSettings());
      for (final key in [a, b, c]) {
        _layer(tester, key).debugResolveSharing();
      }
      expect(_layer(tester, b).debugResolveSharing(), isTrue);

      await pumpB(const LiquidGlassSettings(backerColor: Color(0x59000000)));
      expect(_layer(tester, b).debugResolveSharing(), isFalse);

      await pumpB(const LiquidGlassSettings());
      expect(_layer(tester, b).debugResolveSharing(), isTrue);
    });

    testWidgets('leave on detach', (tester) async {
      await pump(tester, (m) => m);
      for (final key in [a, b, c]) {
        _layer(tester, key).debugResolveSharing();
      }
      final group = tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary, skipOffstage: false));
      expect(group.memberCount, 3);
      await pump(tester, (m) => const SizedBox());
      expect(group.memberCount, 2);
    });
  });

  group('render passes of their own', () {
    Future<RenderObject> inner(
        WidgetTester tester, Widget Function(Widget) wrap) async {
      const key = Key('inner');
      await tester.pumpWidget(GlassBackdropGroup(
        child: wrap(const SizedBox(key: key)),
      ));
      return tester.renderObject(find.byKey(key, skipOffstage: false));
    }

    testWidgets('are found between a member and its group', (tester) async {
      final opening = <String, Widget Function(Widget)>{
        'opacity': (c) => Opacity(opacity: 0.4, child: c),
        'opaque opacity': (c) => Opacity(opacity: 1, child: c),
        'fade': (c) => FadeTransition(
              opacity: const AlwaysStoppedAnimation(0.5),
              child: c,
            ),
        'fade at rest': (c) => FadeTransition(
              opacity: const AlwaysStoppedAnimation(1),
              child: c,
            ),
        'shader mask': (c) => ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                colors: [Color(0xFF000000), Color(0x00000000)],
              ).createShader(r),
              child: c,
            ),
        'save-layer clip': (c) => ClipRRect(
              clipBehavior: Clip.antiAliasWithSaveLayer,
              borderRadius: BorderRadius.circular(8),
              child: c,
            ),
      };
      for (final MapEntry(:key, :value) in opening.entries) {
        final node = await inner(tester, value);
        expect(enclosingBackdropGroup(node), isNull, reason: key);
      }
      final staying = <String, Widget Function(Widget)>{
        'nothing': (c) => c,
        'clip': (c) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: c,
            ),
        'transform': (c) => Transform.scale(scale: 1.05, child: c),
        'repaint boundary': (c) => RepaintBoundary(child: c),
      };
      for (final MapEntry(:key, :value) in staying.entries) {
        final node = await inner(tester, value);
        expect(enclosingBackdropGroup(node), isNotNull, reason: key);
      }
    });
  });

  testWidgets(
      'GlassTabBar and GlassAppBar group their glass unless told not '
      'to', (tester) async {
    Future<GlassBackdropGroup> barGroup(Widget bar) async {
      await tester.pumpWidget(CupertinoApp(
        home: CupertinoPageScaffold(child: Align(child: bar)),
      ));
      return tester.widget<GlassBackdropGroup>(
        find.byType(GlassBackdropGroup).first,
      );
    }

    const tabs = [
      GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
      GlassTab(icon: Icon(CupertinoIcons.search), label: 'Search'),
    ];
    final tabBarGroup = await barGroup(GlassTabBar.bottom(
      tabs: tabs,
      selectedIndex: 0,
      onTabSelected: (_) {},
    ));
    expect(tabBarGroup.enabled, isTrue);
    expect(tabBarGroup.joinEnclosing, isTrue);
    expect(
      (await barGroup(GlassTabBar.bottom(
        tabs: tabs,
        selectedIndex: 0,
        onTabSelected: (_) {},
        groupBackdrop: false,
      )))
          .enabled,
      isFalse,
    );
    final appBarGroup = await barGroup(const GlassAppBar(title: Text('Title')));
    expect(appBarGroup.enabled, isTrue);
    expect(appBarGroup.joinEnclosing, isTrue);
    expect(
      (await barGroup(const GlassAppBar(
        title: Text('Title'),
        groupBackdrop: false,
      )))
          .enabled,
      isFalse,
    );
  });

  group('joining an enclosing group', () {
    const a = Key('a'), b = Key('b');

    RenderGlassBackdropGroupBoundary boundary(WidgetTester tester, int i) =>
        tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary, skipOffstage: false).at(i),
        );

    // Two bars' groups side by side, optionally inside one of the app's own.
    Future<void> pump(WidgetTester tester,
            {bool outer = true, bool second = true}) =>
        tester.pumpWidget(Offstage(
          child: GlassBackdropGroup(
            enabled: outer,
            child: Column(children: [
              const GlassBackdropGroup(
                joinEnclosing: true,
                child: _Member(key: a),
              ),
              GlassBackdropGroup(
                enabled: second,
                joinEnclosing: true,
                child: const _Member(key: b),
              ),
            ]),
          ),
        ));

    testWidgets('makes two bars one group', (tester) async {
      await pump(tester);
      expect(_layer(tester, a).backdropKey, isNotNull);
      expect(
        identical(_layer(tester, a).backdropKey, _layer(tester, b).backdropKey),
        isTrue,
      );
      _layer(tester, a).debugResolveSharing();
      expect(_layer(tester, b).debugResolveSharing(), isTrue);
      expect(_layer(tester, a).debugResolveSharing(), isTrue);
      expect(boundary(tester, 0).memberCount, 2);
      expect(boundary(tester, 1).memberCount, 0);
      expect(boundary(tester, 2).memberCount, 0);
    });

    testWidgets('starts a group of its own without one', (tester) async {
      await pump(tester, outer: false);
      expect(_layer(tester, a).backdropKey, isNotNull);
      expect(
        identical(_layer(tester, a).backdropKey, _layer(tester, b).backdropKey),
        isFalse,
      );
      // Each bar alone in its group: nothing to share with.
      expect(_layer(tester, a).debugResolveSharing(), isFalse);
      expect(boundary(tester, 1).memberCount, 1);
    });

    testWidgets('a disabled bar stays out of the enclosing group',
        (tester) async {
      await pump(tester, second: false);
      expect(_layer(tester, b).backdropKey, isNull);
      expect(_layer(tester, a).debugResolveSharing(), isFalse);
      expect(boundary(tester, 0).memberCount, 1);
    });

    testWidgets('members move when the enclosing group goes away',
        (tester) async {
      await pump(tester);
      _layer(tester, a).debugResolveSharing();
      _layer(tester, b).debugResolveSharing();
      expect(boundary(tester, 0).memberCount, 2);

      await pump(tester, outer: false);
      _layer(tester, a).debugResolveSharing();
      _layer(tester, b).debugResolveSharing();
      expect(boundary(tester, 0).memberCount, 0);
      expect(boundary(tester, 1).memberCount, 1);
      expect(boundary(tester, 2).memberCount, 1);
    });
  });

  group('GlassTabBar.searchable keeps glass that lies over the bar out', () {
    // No page scaffold: it would take the keyboard's inset away from the bar.
    Widget bar({Widget? accessory}) => CupertinoApp(
          home: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: GlassTabBar.searchable(
                tabs: const [
                  GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
                  GlassTab(icon: Icon(CupertinoIcons.person), label: 'Me'),
                ],
                selectedIndex: 0,
                onTabSelected: (_) {},
                searchConfig: GlassSearchBarConfig(onSearchToggle: (_) {}),
                bottomAccessory: accessory,
                bottomAccessoryHeight: accessory == null ? null : 48,
              ),
            ),
          ),
        );

    GlassBackdropGroup nearestGroup(WidgetTester tester, Finder of) =>
        tester.widget<GlassBackdropGroup>(
          find
              .ancestor(of: of, matching: find.byType(GlassBackdropGroup))
              .first,
        );

    testWidgets('the search pill only while the keyboard is down',
        (tester) async {
      await tester.pumpWidget(bar());
      await tester.pump();
      final search = find.byType(SearchPill);
      expect(nearestGroup(tester, search).enabled, isTrue);

      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(nearestGroup(tester, search).enabled, isFalse);
    });

    testWidgets('the bottom accessory', (tester) async {
      const accessory = Key('accessory');
      await tester.pumpWidget(bar(accessory: const SizedBox(key: accessory)));
      await tester.pump();
      expect(nearestGroup(tester, find.byKey(accessory)).enabled, isFalse);
    });
  });

  group('#576 OverlayPortal reparenting and cross-group isolation', () {
    testWidgets(
      'disabled GlassBackdropGroup stops enclosingBackdropGroup walk',
      (tester) async {
        const innerKey = Key('disabled-inner');
        await tester.pumpWidget(
          const GlassBackdropGroup(
            enabled: true,
            child: GlassBackdropGroup(
              enabled: false,
              child: SizedBox(key: innerKey),
            ),
          ),
        );
        final node = tester.renderObject(find.byKey(innerKey));
        expect(enclosingBackdropGroup(node), isNull);
      },
    );

    testWidgets(
      'OverlayPortal reparented across GlassBackdropGroup boundaries never '
      'joins an unrelated outer group',
      (tester) async {
        final portalController = OverlayPortalController()..show();
        const outerMemberKey = Key('outer-member');
        const portalMemberKey = Key('portal-member');

        // Outer GlassBackdropGroup wraps an Overlay (nested Navigator topology).
        // Inside that Overlay sits an inner GlassBackdropGroup whose child
        // mounts an OverlayPortal: the portal's element inherits the INNER
        // group's BackdropKey, while its render object is reparented into the
        // Overlay directly under the OUTER group's boundary.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: GlassBackdropGroup(
              child: Stack(
                children: [
                  Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (context) => GlassBackdropGroup(
                          child: OverlayPortal(
                            controller: portalController,
                            overlayChildBuilder: (context) => const Offstage(
                              child: _Member(key: portalMemberKey),
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Offstage(child: _Member(key: outerMemberKey)),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final outerMember = _layer(tester, outerMemberKey);
        final portalMember = _layer(tester, portalMemberKey);
        expect(outerMember.backdropKey, isNotNull);
        expect(portalMember.backdropKey, isNotNull);
        expect(
          identical(outerMember.backdropKey, portalMember.backdropKey),
          isFalse,
        );

        expect(outerMember.debugResolveSharing(), isFalse);
        expect(portalMember.debugResolveSharing(), isFalse);
        expect(outerMember.debugResolveSharing(), isFalse);

        final boundaries = tester
            .renderObjectList<RenderGlassBackdropGroupBoundary>(
              find.byType(GlassBackdropGroupBoundary, skipOffstage: false),
            )
            .toList();
        expect(boundaries.first.memberCount, 1);
      },
    );

    testWidgets(
      'GlassMenu and GlassPopover opened inside a nested Navigator under an '
      'outer GlassScaffold opt out of GlassBackdropGroup',
      (tester) async {
        BackdropKey? menuOverlayKey;
        BackdropKey? popoverOverlayKey;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassTheme(
              data: GlassThemeData.ios27(),
              child: GlassScaffold(
                bottomBar: GlassTabBar.minimizable(
                  tabs: const [
                    GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
                    GlassTab(
                      icon: Icon(CupertinoIcons.settings),
                      label: 'Settings',
                    ),
                  ],
                  selectedIndex: 0,
                  onTabSelected: (_) {},
                ),
                body: Navigator(
                  onGenerateRoute: (_) => CupertinoPageRoute<void>(
                    builder: (_) => GlassScaffold(
                      appBar: GlassAppBar(
                        title: const Text('Nested'),
                        actions: [
                          GlassMenu(
                            triggerBuilder: (context, toggle) => GlassButton(
                              key: const Key('menu-trigger'),
                              icon: const Icon(CupertinoIcons.ellipsis),
                              onTap: toggle,
                            ),
                            items: [
                              GlassMenuItem(
                                title: 'Action',
                                trailing: Builder(
                                  builder: (context) {
                                    menuOverlayKey =
                                        GlassBackdropGroup.keyOf(context);
                                    return const SizedBox.shrink();
                                  },
                                ),
                                onTap: () {},
                              ),
                            ],
                          ),
                          GlassPopover(
                            triggerBuilder: (context, toggle) => GlassButton(
                              key: const Key('popover-trigger'),
                              icon: const Icon(CupertinoIcons.info),
                              onTap: toggle,
                            ),
                            contentBuilder: (context, close) => Builder(
                              builder: (overlayContext) {
                                popoverOverlayKey =
                                    GlassBackdropGroup.keyOf(overlayContext);
                                return const SizedBox(
                                  width: 120,
                                  height: 60,
                                  child: Text('Popover'),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      body: const Center(child: Text('Body')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final outerBoundary = tester
            .renderObjectList<RenderGlassBackdropGroupBoundary>(
              find.byType(GlassBackdropGroupBoundary, skipOffstage: false),
            )
            .first;

        // Open GlassMenu
        await tester.tap(find.byKey(const Key('menu-trigger')));
        await tester.pumpAndSettle();
        expect(find.text('Action'), findsOneWidget);
        expect(
          menuOverlayKey,
          isNull,
          reason: 'GlassMenu overlay must opt out of any enclosing '
              'GlassBackdropGroup so Pass-1 frost can never hoist into an '
              'outer scaffold slot.',
        );
        expect(outerBoundary.hoistedCount, 0);

        // Dismiss menu
        await tester.tapAt(const Offset(10, 400));
        await tester.pumpAndSettle();

        // Open GlassPopover
        await tester.tap(find.byKey(const Key('popover-trigger')));
        await tester.pumpAndSettle();
        expect(find.text('Popover'), findsOneWidget);
        expect(
          popoverOverlayKey,
          isNull,
          reason: 'GlassPopover overlay must opt out of any enclosing '
              'GlassBackdropGroup.',
        );
        expect(outerBoundary.hoistedCount, 0);
      },
    );
  });

  group('hoisted Pass-2 glassKey gating and layer retention', () {
    testWidgets(
        'moving a hoist slot keeps every-frame composite synchronization',
        (tester) async {
      const memberKey = Key('moving-hoisted-member');
      final position = ValueNotifier(Offset.zero);
      addTearDown(position.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassBackdropGroup(
            child: ValueListenableBuilder(
              valueListenable: position,
              builder: (context, offset, child) => Padding(
                padding: EdgeInsets.only(left: offset.dx, top: offset.dy),
                child: const Stack(
                  children: [
                    Positioned.fill(child: GlassBackdropHoistSlot()),
                    Offstage(child: _Member(key: memberKey)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final member = _layer(tester, memberKey);
      final boundary = tester.renderObject<RenderGlassBackdropGroupBoundary>(
        find.byType(GlassBackdropGroupBoundary),
      );
      final layerHandle = LayerHandle<OffsetLayer>()..layer = OffsetLayer();
      addTearDown(() => layerHandle.layer = null);
      final hoistedLayer = layerHandle.layer!;
      var synchronized = 0;
      boundary.setHoisted(
        member,
        hoistedLayer,
        const Rect.fromLTWH(0, 0, 100, 44),
        query: (slot, {required checkLayerAttached}) => (
          rectInHost: const Rect.fromLTWH(0, 0, 100, 44),
          hostTranslation: Offset.zero,
          screenTransform: Matrix4.identity(),
          passRect: null,
          viewportClipInHost: null,
        ),
        apply: ({
          required hostTranslation,
          required screenTransform,
          required passRect,
          required viewportClipInHost,
        }) =>
            synchronized++,
        hide: () => fail('The visible hoisted member must remain attached.'),
      );
      final container = hoistedLayer.parent;
      if (container is! OffsetLayer) {
        fail('The hoist container must be an OffsetLayer.');
      }
      expect(boundary.hasHoistedRegistrations, isTrue);
      for (final offset in [
        const Offset(40, 12),
        const Offset(80, 24),
        Offset.zero
      ]) {
        position.value = offset;
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(container.offset, offset);
        expect(hoistedLayer.parent, same(container));
        final before = synchronized;
        container.buildScene(ui.SceneBuilder()).dispose();
        container.buildScene(ui.SceneBuilder()).dispose();
        expect(synchronized, before + 2);
      }
      boundary.removeHoisted(member);
      expect(boundary.hasHoistedRegistrations, isFalse);
      container.buildScene(ui.SceneBuilder()).dispose();
      expect(container.debugSubtreeNeedsAddToScene, isFalse);
      container.offset = const Offset(20, 6);
      expect(container.debugSubtreeNeedsAddToScene, isTrue);
      container.buildScene(ui.SceneBuilder()).dispose();
      expect(container.debugSubtreeNeedsAddToScene, isFalse);
      container.offset = const Offset(20, 6);
      expect(container.debugSubtreeNeedsAddToScene, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'boundary schedules member repaints only when hoistedCount crosses 1 <-> 2',
      (tester) async {
        const a = Key('ha'), b = Key('hb');
        await tester.pumpWidget(
          const Directionality(
            textDirection: TextDirection.ltr,
            child: GlassBackdropGroup(
              child: Stack(
                children: [
                  Positioned.fill(child: GlassBackdropHoistSlot()),
                  Offstage(child: _Member(key: a)),
                  Offstage(child: _Member(key: b)),
                ],
              ),
            ),
          ),
        );

        final layerA = _layer(tester, a);
        final layerB = _layer(tester, b);
        final boundary = tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary),
        );

        layerA.debugResolveSharing();
        layerB.debugResolveSharing();
        layerA.debugResolveSharing();
        await tester.pump();
        expect(boundary.memberCount, 2);

        // Neither hoisted yet; both report Pass 1 -> no Pass-2 glassKey sharing.
        boundary.setMemberHasPass1(layerA, true);
        boundary.setMemberHasPass1(layerB, true);
        await tester.pump();
        expect(layerA.debugShouldSharePass2(hasPass1: true), isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // Single hoisted member (hoistedCount == 1): still must NOT share
        // glassKey and does not schedule an extra member repaint.
        final hoistLayerA = OffsetLayer();
        final hoistLayerB = OffsetLayer();
        boundary.setHoisted(
          layerA,
          hoistLayerA,
          const Rect.fromLTWH(0, 0, 100, 44),
        );
        expect(boundary.hoistedCount, 1);
        expect(layerA.debugShouldSharePass2(hasPass1: true), isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // Second hoisted member crosses threshold (1 -> 2): schedules repaint
        // so members can bind the shared Pass-2 glassKey.
        boundary.setHoisted(
          layerB,
          hoistLayerB,
          const Rect.fromLTWH(0, 200, 100, 44),
        );
        expect(boundary.hoistedCount, 2);
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pump();

        // Removing one member crosses threshold back (2 -> 1): schedules
        // repaint so the remaining hoisted member drops the keyed copy.
        boundary.removeHoisted(layerB);
        expect(boundary.hoistedCount, 1);
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pump();

        // No-Pass-1 group still shares Pass 2 once all members clear Pass 1.
        boundary.removeHoisted(layerA);
        boundary.setMemberHasPass1(layerA, false);
        boundary.setMemberHasPass1(layerB, false);
        await tester.pump();
        expect(layerA.debugShouldSharePass2(hasPass1: false), isTrue);
      },
    );

    test(
      'hoisted Pass-1 ClipPathLayer subtree can be reused across steady '
      'repaints without detaching assertions',
      () {
        final hoistOffsetLayer = OffsetLayer();
        final frostClipHandle = LayerHandle<ClipPathLayer>();
        final rowsOffsetHandle = LayerHandle<OffsetLayer>();
        final frostRowsHandle = LayerHandle<ClipPathLayer>();
        final frostLayerHandle = LayerHandle<BackdropFilterLayer>();
        final clipPath = Path()..addRect(const Rect.fromLTWH(0, 0, 100, 44));
        final rowsPath = Path()..addRect(const Rect.fromLTWH(0, 0, 100, 2));
        final filter = ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10);

        void paintHoistedFrame() {
          hoistOffsetLayer.removeAllChildren();
          final ctx = _TestHoistPaintingContext(
            hoistOffsetLayer,
            const Rect.fromLTWH(0, 0, 100, 44),
          );
          final frostLayer = (frostLayerHandle.layer ??= BackdropFilterLayer())
            ..filter = filter;
          frostClipHandle.layer = ctx.pushClipPath(
            true,
            Offset.zero,
            const Rect.fromLTWH(0, 0, 100, 44),
            clipPath,
            (context, offset) {
              final rowsOffset = (rowsOffsetHandle.layer ??= OffsetLayer())
                ..offset = offset;
              context.pushLayer(
                rowsOffset,
                (context, offset) {
                  frostRowsHandle.layer = context.pushClipPath(
                    true,
                    offset,
                    const Rect.fromLTWH(0, 0, 100, 44),
                    rowsPath,
                    (context, offset) {
                      context.pushLayer(
                        frostLayer,
                        (context, offset) {},
                        offset,
                      );
                    },
                    clipBehavior: Clip.hardEdge,
                    oldLayer: frostRowsHandle.layer,
                  );
                },
                Offset.zero,
              );
            },
            oldLayer: frostClipHandle.layer,
          );
          ctx.finish();
        }

        paintHoistedFrame();
        final firstFrostClip = frostClipHandle.layer;
        final firstRowsClip = frostRowsHandle.layer;
        expect(firstFrostClip, isNotNull);
        expect(firstRowsClip, isNotNull);

        // Second & third hoisted repaints reuse the exact same layer objects.
        paintHoistedFrame();
        paintHoistedFrame();
        expect(identical(frostClipHandle.layer, firstFrostClip), isTrue);
        expect(identical(frostRowsHandle.layer, firstRowsClip), isTrue);

        // Clean up handles.
        hoistOffsetLayer.removeAllChildren();
        frostLayerHandle.layer?.remove();
        frostLayerHandle.layer = null;
        frostRowsHandle.layer = null;
        rowsOffsetHandle.layer = null;
        frostClipHandle.layer = null;
      },
    );

    testWidgets(
      'iOS 27 GlassAppBar joins GlassScaffold hoisting at scroll 0 and isolates into its own hoisted group while scrolled without remounting state',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        int actionInitCount = 0;
        BackdropKey? appBarKey;
        BackdropKey? tabBarKey;
        bool? appBarOptedOut;

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData(style: GlassStyle.ios27),
            child: CupertinoApp(
              home: GlassScaffold(
                appBar: GlassAppBar(
                  title: const Text('Home'),
                  actions: [
                    _InitCounterProbe(
                      onInit: () => actionInitCount++,
                      builder: (context) {
                        appBarKey = GlassBackdropGroup.keyOf(context);
                        appBarOptedOut =
                            GlassBackdropHoistOptOut.isOptedOut(context);
                        return const SizedBox(width: 44, height: 44);
                      },
                    ),
                  ],
                ),
                bottomBar: Builder(
                  builder: (context) {
                    tabBarKey = GlassBackdropGroup.keyOf(context);
                    return const SizedBox(height: 62);
                  },
                ),
                body: ListView.builder(
                  controller: controller,
                  itemCount: 40,
                  itemBuilder: (_, i) => SizedBox(
                    height: 60,
                    child: Text('Row $i'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // At scroll offset 0: scroll-under blur is inactive, so GlassAppBar
        // joins GlassScaffold's group and hoists into GlassScaffold's slot.
        expect(appBarKey, isNotNull);
        expect(identical(appBarKey, tabBarKey), isTrue);
        expect(appBarOptedOut, isFalse);
        expect(actionInitCount, 1);
        expect(
          find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
          findsNothing,
        );
        final scaffoldBoundary = tester
            .renderObjectList<RenderGlassBackdropGroupBoundary>(
              find.byType(GlassBackdropGroupBoundary),
            )
            .firstWhere((b) => b.startsGroup);
        expect(scaffoldBoundary.hasHoistHost, isTrue);

        // Scroll down past 0 so scroll-under blur becomes active.
        controller.jumpTo(40);
        await tester.pump();

        // GlassAppBar isolates into its own distinct hoisted BackdropKey right
        // above GlassAppBarScrollUnderSurface without remounting child State.
        expect(appBarKey, isNotNull);
        expect(identical(appBarKey, tabBarKey), isFalse);
        expect(appBarOptedOut, isFalse);
        expect(actionInitCount, 1);
        expect(
          find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
          findsOneWidget,
        );
        final startedBoundaries = tester
            .renderObjectList<RenderGlassBackdropGroupBoundary>(
              find.byType(GlassBackdropGroupBoundary),
            )
            .where((b) => b.startsGroup)
            .toList();
        expect(startedBoundaries.length, greaterThanOrEqualTo(2));
        for (final boundary in startedBoundaries) {
          expect(boundary.hasHoistHost, isTrue);
        }

        // Scroll back to 0: GlassAppBar rejoins GlassScaffold cleanly.
        controller.jumpTo(0);
        await tester.pump();
        expect(identical(appBarKey, tabBarKey), isTrue);
        expect(actionInitCount, 1);
        expect(
          find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'standalone GlassAppBar and GlassTabBar provision local hoist slots',
      (tester) async {
        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData(style: GlassStyle.ios27),
            child: CupertinoApp(
              home: CupertinoPageScaffold(
                child: Column(
                  children: [
                    GlassAppBar(
                      title: const Text('Standalone'),
                      actions: const [SizedBox(width: 44, height: 44)],
                    ),
                    const Spacer(),
                    GlassTabBar.bottom(
                      tabs: const [
                        GlassTab(icon: Icon(CupertinoIcons.house), label: 'A'),
                        GlassTab(icon: Icon(CupertinoIcons.star), label: 'B'),
                      ],
                      selectedIndex: 0,
                      onTabSelected: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('glass_tab_bar_backdrop_hoist')),
          findsOneWidget,
        );
        final startedBoundaries = tester
            .renderObjectList<RenderGlassBackdropGroupBoundary>(
              find.byType(GlassBackdropGroupBoundary),
            )
            .where((b) => b.startsGroup)
            .toList();
        expect(startedBoundaries.length, greaterThanOrEqualTo(2));
        for (final boundary in startedBoundaries) {
          expect(boundary.hasHoistHost, isTrue);
        }
      },
    );

    testWidgets(
      'GlassAppBar with non-transparent backgroundColor opts out of Pass-1 hoisting',
      (tester) async {
        bool? optedOut;
        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData(style: GlassStyle.ios27),
            child: CupertinoApp(
              home: GlassScaffold(
                appBar: GlassAppBar(
                  title: const Text('Opaque'),
                  backgroundColor: const Color(0xCC000000),
                  actions: [
                    Builder(
                      builder: (context) {
                        optedOut = GlassBackdropHoistOptOut.isOptedOut(context);
                        return const SizedBox(width: 44, height: 44);
                      },
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(optedOut, isTrue);
        expect(
          find.byKey(const ValueKey('glass_app_bar_backdrop_hoist')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'members inside an enclosing BackdropFilter stay out of GlassBackdropGroup to avoid Impeller nested-subpass BackdropKey offset bugs',
      (tester) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: const GlassBackdropGroup(
                child: Row(
                  children: [
                    _Member(key: ValueKey('nested_a')),
                    _Member(key: ValueKey('nested_b')),
                  ],
                ),
              ),
            ),
          ),
        );
        final a = tester.renderObject<RenderLiquidGlassLayer>(
          find.byKey(const ValueKey('nested_a')),
        );
        final b = tester.renderObject<RenderLiquidGlassLayer>(
          find.byKey(const ValueKey('nested_b')),
        );
        expect(a.enclosingBackdropPassRect(), isNotNull);
        expect(b.enclosingBackdropPassRect(), isNotNull);
        expect(a.debugResolveSharing(), isFalse);
        expect(b.debugResolveSharing(), isFalse);
        expect(a.debugSharesBackdrop, isFalse);
        expect(b.debugSharesBackdrop, isFalse);
      },
    );

    testWidgets(
      'join, leave, and setMemberHasPass1 only schedule peer repaints on threshold crossings',
      (tester) async {
        await tester.pumpWidget(
          const Directionality(
            textDirection: TextDirection.ltr,
            child: GlassBackdropGroup(
              child: Row(
                children: [
                  _Member(key: ValueKey('m0')),
                  _Member(key: ValueKey('m1')),
                  _Member(key: ValueKey('m2')),
                ],
              ),
            ),
          ),
        );
        final boundary = tester.renderObject<RenderGlassBackdropGroupBoundary>(
          find.byType(GlassBackdropGroupBoundary),
        );
        final m0 = tester.renderObject<RenderLiquidGlassLayer>(
          find.byKey(const ValueKey('m0')),
        );
        final m1 = tester.renderObject<RenderLiquidGlassLayer>(
          find.byKey(const ValueKey('m1')),
        );
        final m2 = tester.renderObject<RenderLiquidGlassLayer>(
          find.byKey(const ValueKey('m2')),
        );

        // 0 -> 1 member: not sharing yet, no peer repaint needed.
        boundary.join(m0);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // 1 -> 2 members: sharing activates, peers must repaint.
        boundary.join(m1);
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pumpAndSettle();
        boundary.setMemberHasPass1(m0, true);
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
        boundary.setMemberHasPass1(m1, true);
        // Already had a Pass-1 member (allMembersWithoutPass1 stays false).
        expect(tester.binding.hasScheduledFrame, isFalse);

        // 2 -> 3 members (e.g. scrolling ListView card mounting): zero peer
        // repaints for join() or setMemberHasPass1().
        boundary.join(m2);
        expect(tester.binding.hasScheduledFrame, isFalse);
        boundary.setMemberHasPass1(m2, true);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // 3 -> 2 members (e.g. ListView card unmounting): still >= 2 members
        // with Pass 1, zero peer repaints.
        boundary.leave(m2);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // 2 -> 1 member: sharing deactivates, remaining member must repaint.
        boundary.leave(m1);
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pump();
      },
    );
  });
}

class _InitCounterProbe extends StatefulWidget {
  const _InitCounterProbe({required this.onInit, required this.builder});

  final VoidCallback onInit;
  final WidgetBuilder builder;

  @override
  State<_InitCounterProbe> createState() => _InitCounterProbeState();
}

class _InitCounterProbeState extends State<_InitCounterProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _TestHoistPaintingContext extends PaintingContext {
  _TestHoistPaintingContext(super.containerLayer, super.estimatedBounds);

  void finish() => stopRecordingIfNeeded();
}

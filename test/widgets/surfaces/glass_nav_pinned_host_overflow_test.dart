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

  List<FlutterErrorDetails> captureErrors() {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    return errors;
  }

  GlassBarIconItem iconItem(
    IconData icon, {
    Object? id,
    String? label,
    VoidCallback? onTap,
    GlassBarItemBackground? background,
    GlassBarItemVisibilityPriority visibilityPriority =
        GlassBarItemVisibilityPriority.standard,
    bool enabled = true,
  }) =>
      GlassBarIconItem(
        icon: Icon(icon),
        id: id,
        label: label,
        onTap: onTap ?? () {},
        background: background,
        visibilityPriority: visibilityPriority,
        enabled: enabled,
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

  group('GlassBarItemVisibilityPriority defaults and group inheritance', () {
    test('defaults to standard across all GlassBarItem factories', () {
      final items = <GlassBarActionItem>[
        GlassBarItem.icon(icon: const Icon(CupertinoIcons.add), onTap: () {})
            as GlassBarActionItem,
        GlassBarItem.text(title: 'Edit', onTap: () {}) as GlassBarActionItem,
        const GlassBarItem.custom(child: SizedBox(width: 20, height: 20))
            as GlassBarActionItem,
        const GlassBarItem.menu(
          icon: Icon(CupertinoIcons.ellipsis),
          menuItems: [],
        ) as GlassBarActionItem,
        GlassBarItem.sheet(
          icon: const Icon(CupertinoIcons.share),
          onPresent: (_) {},
        ) as GlassBarActionItem,
      ];
      for (final item in items) {
        expect(
            item.visibilityPriority, GlassBarItemVisibilityPriority.standard);
      }
    });

    test('GlassNavBarGroup reports the highest visibilityPriority of its items',
        () {
      const empty = GlassNavBarGroup(
        items: [],
        background: GlassBarItemBackground.shared,
      );
      expect(empty.visibilityPriority, GlassBarItemVisibilityPriority.standard);

      final lowOnly = GlassNavBarGroup(
        items: [
          iconItem(
            CupertinoIcons.search,
            visibilityPriority: GlassBarItemVisibilityPriority.low,
          ),
        ],
        background: GlassBarItemBackground.shared,
      );
      expect(lowOnly.visibilityPriority, GlassBarItemVisibilityPriority.low);

      final mixed = GlassNavBarGroup(
        items: [
          iconItem(
            CupertinoIcons.search,
            visibilityPriority: GlassBarItemVisibilityPriority.low,
          ),
          iconItem(
            CupertinoIcons.add,
            visibilityPriority: GlassBarItemVisibilityPriority.high,
          ),
          iconItem(CupertinoIcons.share),
        ],
        background: GlassBarItemBackground.shared,
      );
      expect(mixed.visibilityPriority, GlassBarItemVisibilityPriority.high);
    });
  });

  group('fitGlassNavHorizontalGroups', () {
    double fixedSlotWidth(GlassNavBarGroup group, GlassBarActionItem item) =>
        group.slotExtent;

    test('returns original groups unchanged when clusters fit or unbounded',
        () {
      final leading = groupGlassNavBarItems([iconItem(CupertinoIcons.back)]);
      final trailing = groupGlassNavBarItems([
        iconItem(CupertinoIcons.search),
        iconItem(CupertinoIcons.add),
      ]);
      // 44 + 8 (center gap) + 101 = 153.
      final exact = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: trailing,
        availableWidth: 153.0,
        widthOf: fixedSlotWidth,
      );
      expect(identical(exact.leading, leading), isTrue);
      expect(identical(exact.trailing, trailing), isTrue);

      // The space between the two trailing icons counts.
      final tight = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: trailing,
        availableWidth: 152.0,
        widthOf: fixedSlotWidth,
      );
      expect(identical(tight.trailing, trailing), isFalse);

      final unbounded = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: trailing,
        availableWidth: double.infinity,
        widthOf: fixedSlotWidth,
      );
      expect(identical(unbounded.leading, leading), isTrue);
      expect(identical(unbounded.trailing, trailing), isTrue);
    });

    test('evicts low before standard before high across shared capsules', () {
      final low = iconItem(
        CupertinoIcons.share,
        id: 'share',
        label: 'Share',
        visibilityPriority: GlassBarItemVisibilityPriority.low,
      );
      final high = iconItem(
        CupertinoIcons.add,
        id: 'add',
        label: 'Add',
        visibilityPriority: GlassBarItemVisibilityPriority.high,
      );
      final standard = iconItem(
        CupertinoIcons.search,
        id: 'search',
        label: 'Search',
      );
      final trailing = groupGlassNavBarItems([high, low, standard]);
      // Original: 158. Available: 100 -> fits 1 * 44 + 8 + 44 = 96.
      final fitted = fitGlassNavHorizontalGroups(
        leadingGroups: const [],
        trailingGroups: trailing,
        availableWidth: 100.0,
        widthOf: fixedSlotWidth,
      );
      expect(fitted.trailing, hasLength(2));
      expect(fitted.trailing.first.background, GlassBarItemBackground.shared);
      expect(fitted.trailing.first.items.map((i) => i.id), ['add']);
      final overflow = fitted.trailing.last.items.single as GlassBarMenuItem;
      expect(overflow.id, #glassNavOverflowItem);
      expect(overflow.label, 'More');
      expect(
        overflow.menuItems.cast<GlassMenuItem>().map((m) => m.title),
        ['Share', 'Search'],
      );
    });

    test(
        'breaks priority ties by wider cluster, then trailing inner-edge-first, and preserves reading order',
        () {
      final l1 = iconItem(CupertinoIcons.folder, id: 'l1', label: 'L1');
      final l2 = iconItem(CupertinoIcons.tag, id: 'l2', label: 'L2');
      final t1 = iconItem(CupertinoIcons.search, id: 't1', label: 'T1');
      final t2 = iconItem(CupertinoIcons.add, id: 't2', label: 'T2');
      final leading = groupGlassNavBarItems([l1, l2]);
      final trailing = groupGlassNavBarItems([t1, t2]);
      // Original: 101 + 8 + 101 = 210.
      // 1) Tie (101 == 101) -> evicts trailing inner-edge `t1`. Remaining: L=101, T=44 (+8+44=96) => 205 > 152.
      // 2) L=101 > T=44 -> evicts leading inner-edge `l2`. Remaining: L=44, T=44 (+8+44=96) => 44+8+96 = 148 <= 152.
      final fitted = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: trailing,
        availableWidth: 152.0,
        widthOf: fixedSlotWidth,
      );
      expect(fitted.leading.single.items.map((i) => i.id), ['l1']);
      expect(fitted.trailing.first.items.map((i) => i.id), ['t2']);
      final overflow = fitted.trailing.last.items.single as GlassBarMenuItem;
      // Reading order: evicted leading items first, then evicted trailing items.
      expect(
        overflow.menuItems.cast<GlassMenuItem>().map((m) => m.title),
        ['L2', 'T1'],
      );
    });

    test('never evicts the automatic back button', () {
      final back = iconItem(
        CupertinoIcons.back,
        id: #glassNavBackItem,
        label: 'Back',
        background: GlassBarItemBackground.separate,
        visibilityPriority: GlassBarItemVisibilityPriority.high,
      );
      final action1 = iconItem(
        CupertinoIcons.add,
        id: 'add',
        label: 'Add',
        visibilityPriority: GlassBarItemVisibilityPriority.high,
      );
      final action2 = iconItem(
        CupertinoIcons.share,
        id: 'share',
        label: 'Share',
        visibilityPriority: GlassBarItemVisibilityPriority.high,
      );
      final fitted = fitGlassNavHorizontalGroups(
        leadingGroups: groupGlassNavBarItems([back]),
        trailingGroups: groupGlassNavBarItems([action1, action2]),
        availableWidth: 96.0, // 44 (back) + 8 + 44 (overflow) = 96.
        widthOf: fixedSlotWidth,
      );
      expect(fitted.leading.single.items.single.id, #glassNavBackItem);
      expect(fitted.trailing, hasLength(1));
      final overflow = fitted.trailing.single.items.single as GlassBarMenuItem;
      expect(
        overflow.menuItems.cast<GlassMenuItem>().map((m) => m.title),
        ['Add', 'Share'],
      );
    });

    test(
        'flattens evicted GlassBarMenuItem with divider, propagates useRootOverlay, maps text label fallback and sheet callback',
        () {
      var sheetCalled = false;
      GlassMorphAnchor? receivedAnchor;
      final text = GlassBarTextItem(
        title: 'Filter',
        onTap: () {},
        visibilityPriority: GlassBarItemVisibilityPriority.low,
      );
      final sheet = GlassBarSheetItem(
        icon: const Icon(CupertinoIcons.square_arrow_up),
        label: 'Export',
        onPresent: (anchor) {
          sheetCalled = true;
          receivedAnchor = anchor;
        },
        visibilityPriority: GlassBarItemVisibilityPriority.low,
      );
      final menu = GlassBarMenuItem(
        icon: const Icon(CupertinoIcons.ellipsis_circle),
        useRootOverlay: true,
        visibilityPriority: GlassBarItemVisibilityPriority.low,
        menuItems: [
          GlassMenuItem(title: 'Rename', onTap: () {}),
        ],
      );
      final keep = iconItem(
        CupertinoIcons.check_mark,
        id: 'done',
        visibilityPriority: GlassBarItemVisibilityPriority.high,
      );
      final fitted = fitGlassNavHorizontalGroups(
        leadingGroups: const [],
        trailingGroups: groupGlassNavBarItems([text, sheet, menu, keep]),
        availableWidth: 98.0,
        widthOf: fixedSlotWidth,
      );
      final overflow = fitted.trailing.last.items.single as GlassBarMenuItem;
      expect(overflow.useRootOverlay, isTrue);
      expect(overflow.menuItems, hasLength(4));
      expect((overflow.menuItems[0] as GlassMenuItem).title, 'Filter');
      final sheetRow = overflow.menuItems[1] as GlassMenuItem;
      expect(sheetRow.title, 'Export');
      sheetRow.onTap();
      expect(sheetCalled, isTrue);
      expect(receivedAnchor, isNull);
      expect(overflow.menuItems[2], isA<GlassMenuDivider>());
      expect((overflow.menuItems[3] as GlassMenuItem).title, 'Rename');
    });

    test('drops passive custom items only when visibilityPriority is low', () {
      const passiveLow = GlassBarCustomItem(
        id: 'badge-low',
        background: GlassBarItemBackground.none,
        visibilityPriority: GlassBarItemVisibilityPriority.low,
        child: SizedBox(width: 80, height: 32),
      );
      const passiveStandard = GlassBarCustomItem(
        id: 'badge-std',
        background: GlassBarItemBackground.none,
        child: SizedBox(width: 120, height: 32),
      );
      final leading = groupGlassNavBarItems([passiveStandard]);
      final trailing = groupGlassNavBarItems([passiveLow]);

      final fitted = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: trailing,
        availableWidth: 130.0,
        widthOf: (_, item) => item.id == 'badge-std' ? 120.0 : 80.0,
      );
      expect(fitted.leading.single.items.single.id, 'badge-std');
      // Dropped passive item emits no empty ellipsis capsule.
      expect(fitted.trailing, isEmpty);

      // Two standard passive custom items stay intact so Part 1 debug error fires.
      const passiveTrailingStd = GlassBarCustomItem(
        id: 'badge-trailing',
        background: GlassBarItemBackground.none,
        child: SizedBox(width: 110, height: 32),
      );
      final uncollapsibleTrailing = groupGlassNavBarItems([passiveTrailingStd]);
      final unchanged = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: uncollapsibleTrailing,
        availableWidth: 130.0,
        widthOf: (_, item) => item.id == 'badge-std' ? 120.0 : 110.0,
      );
      expect(identical(unchanged.leading, leading), isTrue);
      expect(identical(unchanged.trailing, uncollapsibleTrailing), isTrue);
    });

    test('returns original groups if replacing with overflow does not narrow',
        () {
      const passive = GlassBarCustomItem(
        id: 'wide',
        background: GlassBarItemBackground.none,
        child: SizedBox(width: 150, height: 32),
      );
      final singleAction = iconItem(
        CupertinoIcons.add,
        id: 'add',
        background: GlassBarItemBackground.separate,
      );
      final leading = groupGlassNavBarItems([passive]);
      final trailing = groupGlassNavBarItems([singleAction]);
      // 150 + 8 + 44 = 202 > 180; swapping the lone 44pt button for 44pt `•••`
      // leaves total width at 202, so keep the real action directly visible.
      final result = fitGlassNavHorizontalGroups(
        leadingGroups: leading,
        trailingGroups: trailing,
        availableWidth: 180.0,
        widthOf: (group, item) => item.id == 'wide' ? 150.0 : group.slotExtent,
      );
      expect(identical(result.leading, leading), isTrue);
      expect(identical(result.trailing, trailing), isTrue);
    });
  });

  group('GlassNavPinnedHost horizontal overflow widget behaviour', () {
    testWidgets(
        'collapses low-priority icon synchronously on frame 1 and invokes callback from overflow menu',
        (tester) async {
      final errors = captureErrors();
      var shareTapped = false;
      var addTapped = false;

      await tester.pumpWidget(
        buildHost(
          barWidth: 160,
          to: GlassNavBarRegistration(
            showsBackButton: true,
            horizontalInset: 0,
            actions: [
              iconItem(
                CupertinoIcons.share,
                id: 'share',
                label: 'Share',
                visibilityPriority: GlassBarItemVisibilityPriority.low,
                onTap: () => shareTapped = true,
              ),
              iconItem(
                CupertinoIcons.search,
                id: 'search',
                label: 'Search',
                onTap: () {},
              ),
              iconItem(
                CupertinoIcons.add,
                id: 'add',
                label: 'Add',
                visibilityPriority: GlassBarItemVisibilityPriority.high,
                onTap: () => addTapped = true,
              ),
            ],
          ),
        ),
      );

      // Frame 1: back (44) + gap (8) + add (44) + gap (8) + ellipsis (44) = 148 <= 160.
      expect(errors, isEmpty);
      expect(find.byIcon(CupertinoIcons.back), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.add), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.share), findsNothing);
      expect(find.byIcon(CupertinoIcons.search), findsNothing);

      await tester.tap(find.byIcon(CupertinoIcons.add));
      await tester.pump();
      expect(addTapped, isTrue);

      await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
      await tester.pumpAndSettle();
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(shareTapped, isTrue);
    });

    testWidgets('collapses overflowing GlassBarItem.text synchronously',
        (tester) async {
      final errors = captureErrors();
      await tester.pumpWidget(
        buildHost(
          barWidth: 180,
          to: GlassNavBarRegistration(
            showsBackButton: false,
            horizontalInset: 0,
            leading: [
              GlassBarItem.text(
                title: 'Cancel',
                visibilityPriority: GlassBarItemVisibilityPriority.high,
                onTap: () {},
              ),
            ],
            actions: [
              GlassBarItem.text(
                title: 'Secondary',
                visibilityPriority: GlassBarItemVisibilityPriority.low,
                onTap: () {},
              ),
              GlassBarItem.text(
                title: 'Done',
                visibilityPriority: GlassBarItemVisibilityPriority.high,
                onTap: () {},
              ),
            ],
          ),
        ),
      );

      expect(errors, isEmpty);
      expect(find.text('Secondary'), findsNothing);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);
    });

    testWidgets(
        'measures interactive GlassBarItem.custom once without oscillation and restores when widened',
        (tester) async {
      final errors = captureErrors();
      final customKey = GlobalKey();
      var pillTapped = false;

      GlassNavBarRegistration makeReg() => GlassNavBarRegistration(
            showsBackButton: true,
            horizontalInset: 0,
            actions: [
              GlassBarItem.custom(
                id: 'wide-pill',
                label: 'Wide Action',
                visibilityPriority: GlassBarItemVisibilityPriority.low,
                onTap: () => pillTapped = true,
                child: SizedBox(
                  key: customKey,
                  width: 140,
                  height: 32,
                  child: const Text('Wide'),
                ),
              ),
              iconItem(
                CupertinoIcons.add,
                id: 'add',
                label: 'Add',
                visibilityPriority: GlassBarItemVisibilityPriority.high,
              ),
            ],
          );

      await tester.pumpWidget(buildHost(barWidth: 180, to: makeReg()));
      // Settle post-frame measurement pass.
      await tester.pump();
      await tester.pump();

      expect(find.text('Wide'), findsNothing);
      expect(find.byIcon(CupertinoIcons.add), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);

      // Additional frames must not oscillate the evicted custom item back in.
      await tester.pump();
      await tester.pump();
      expect(find.text('Wide'), findsNothing);

      // Tapping overflow still triggers the evicted custom action.
      await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wide Action'));
      await tester.pumpAndSettle();
      expect(pillTapped, isTrue);

      // Widening the bar restores the custom item automatically.
      await tester.pumpWidget(buildHost(barWidth: 320, to: makeReg()));
      await tester.pump();
      expect(find.text('Wide'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.ellipsis), findsNothing);
      // No post-collapse overlap remained once settled at wide width.
      expect(
        errors.where((e) => e.exceptionAsString().contains('overlap by')),
        isEmpty,
      );
    });

    testWidgets('places trailing overflow capsule on the left in RTL',
        (tester) async {
      await tester.pumpWidget(
        buildHost(
          barWidth: 160,
          textDirection: TextDirection.rtl,
          to: GlassNavBarRegistration(
            showsBackButton: true,
            horizontalInset: 0,
            actions: [
              iconItem(
                CupertinoIcons.share,
                label: 'Share',
                visibilityPriority: GlassBarItemVisibilityPriority.low,
              ),
              iconItem(
                CupertinoIcons.search,
                label: 'Search',
              ),
              iconItem(
                CupertinoIcons.add,
                label: 'Add',
                visibilityPriority: GlassBarItemVisibilityPriority.high,
              ),
            ],
          ),
        ),
      );

      final backRect = tester.getRect(find.byIcon(CupertinoIcons.back));
      final ellipsisRect = tester.getRect(find.byIcon(CupertinoIcons.ellipsis));
      expect(ellipsisRect.center.dx, lessThan(backRect.center.dx));
    });

    testWidgets(
        'still reports debug overlap FlutterError when uncollapsible items exceed width',
        (tester) async {
      final errors = captureErrors();
      await tester.pumpWidget(
        buildHost(
          barWidth: 70,
          to: GlassNavBarRegistration(
            showsBackButton: true,
            horizontalInset: 0,
            actions: [
              iconItem(CupertinoIcons.share, label: 'Share'),
              iconItem(CupertinoIcons.add, label: 'Add'),
            ],
          ),
        ),
      );

      // Collapses to back (44) + ellipsis (44) = 88 > 70 -> overlap by 18.0 pt.
      expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);
      expect(errors, hasLength(1));
      expect(errors.single.exceptionAsString(), contains('overlap by 18.0 pt'));
      expect(
        errors.single.exceptionAsString(),
        contains('visibilityPriority'),
      );
    });

    testWidgets(
      'caches TextPainter widths across route transition frames and re-measures on TextScaler change',
      (tester) async {
        final fromReg = GlassNavBarRegistration(
          showsBackButton: false,
          horizontalInset: 0,
          leading: [
            GlassBarItem.text(title: 'Cancel', onTap: () {}),
          ],
          actions: [
            GlassBarItem.text(title: 'Edit', onTap: () {}),
          ],
        );
        final toReg = GlassNavBarRegistration(
          showsBackButton: true,
          horizontalInset: 0,
          actions: [
            GlassBarItem.text(title: 'Save', onTap: () {}),
            GlassBarItem.text(title: 'Done', onTap: () {}),
          ],
        );

        debugHorizontalTextMeasureCount = 0;
        await tester.pumpWidget(
          buildHost(
            barWidth: 360,
            from: fromReg,
            to: toReg,
            progress: 0.1,
            settled: false,
          ),
        );
        expect(debugHorizontalTextMeasureCount, greaterThan(0));

        // Reset counter after initial measurement; advancing transition frames
        // must perform zero additional TextPainter.layout() calls.
        debugHorizontalTextMeasureCount = 0;
        for (final p in const [0.25, 0.5, 0.75, 0.9, 1.0]) {
          await tester.pumpWidget(
            buildHost(
              barWidth: 360,
              from: fromReg,
              to: toReg,
              progress: p,
              settled: p == 1.0,
            ),
          );
        }
        expect(
          debugHorizontalTextMeasureCount,
          0,
          reason: 'transition ticks must hit the text-width cache',
        );

        // Changing MediaQuery textScaler invalidates the cache key and
        // re-measures cleanly.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: buildHost(
              barWidth: 360,
              from: fromReg,
              to: toReg,
              progress: 1.0,
              settled: true,
            ),
          ),
        );
        expect(debugHorizontalTextMeasureCount, greaterThan(0));
      },
    );

    testWidgets(
      'rebuilding with non-const GlassBarItem.custom does not force child relayout when width is unchanged',
      (tester) async {
        var layoutCount = 0;
        final childKey = GlobalKey();

        Widget buildWithFreshCustom(int tick) => buildHost(
              barWidth: 360,
              to: GlassNavBarRegistration(
                showsBackButton: true,
                horizontalInset: 0,
                actions: [
                  GlassBarItem.custom(
                    id: 'badge-$tick'.substring(0, 5), // stable 'badge' id
                    label: 'Badge',
                    onTap: () {},
                    child: _LayoutCountBox(
                      key: childKey,
                      width: 80,
                      onLayout: () => layoutCount++,
                    ),
                  ),
                ],
              ),
            );

        await tester.pumpWidget(buildWithFreshCustom(0));
        await tester.pump();
        await tester.pump();
        final settledCount = layoutCount;
        expect(settledCount, greaterThan(0));

        // Rebuilding 5 times with brand-new non-const GlassBarItem.custom
        // instances must not call markNeedsLayout() on the custom child.
        for (var i = 1; i <= 5; i++) {
          await tester.pumpWidget(buildWithFreshCustom(i));
        }
        expect(
          layoutCount,
          settledCount,
          reason: 'unchanged custom item must not force relayout on rebuild',
        );
      },
    );
  });
}

class _LayoutCountBox extends SingleChildRenderObjectWidget {
  const _LayoutCountBox({
    super.key,
    required this.width,
    required this.onLayout,
  });

  final double width;
  final VoidCallback onLayout;

  @override
  _RenderLayoutCountBox createRenderObject(BuildContext context) =>
      _RenderLayoutCountBox(width: width, onLayout: onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLayoutCountBox renderObject,
  ) {
    renderObject
      ..width = width
      ..onLayout = onLayout;
  }
}

class _RenderLayoutCountBox extends RenderBox {
  _RenderLayoutCountBox({required double width, required this.onLayout})
      : _width = width;

  double _width;
  set width(double value) {
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  VoidCallback onLayout;

  @override
  void performLayout() {
    onLayout();
    size = constraints.constrain(Size(_width, 32));
  }
}

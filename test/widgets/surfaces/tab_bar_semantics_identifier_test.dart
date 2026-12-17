import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/tab_bar_vertical_layout.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/vertical_bar_regions.dart';

import '../../shared/test_helpers.dart';

/// [GlassTab.semanticsIdentifier] puts a stable identifier on each tab's own
/// semantics node, the one that carries its label, selected state and tap,
/// so UI test automation can find a tab without relying on its label.
void main() {
  const tabs = [
    GlassTab(
      icon: Icon(CupertinoIcons.home),
      label: 'Home',
      semanticsIdentifier: 'home_tab',
    ),
    GlassTab(
      icon: Icon(CupertinoIcons.search),
      label: 'Search',
      semanticsIdentifier: 'search_tab',
    ),
  ];

  const plainTabs = [
    GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
    GlassTab(icon: Icon(CupertinoIcons.search), label: 'Search'),
  ];

  SemanticsData dataOf(WidgetTester tester, String identifier) {
    return tester
        .getSemantics(find.bySemanticsIdentifier(identifier))
        .getSemanticsData();
  }

  int nodeCount(WidgetTester tester) {
    var count = 0;
    bool visit(SemanticsNode node) {
      count++;
      node.visitChildren(visit);
      return true;
    }

    visit(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
    return count;
  }

  /// The identifier sits on the tab's node: it keeps its label, its selected
  /// state and its tap, and a semantics tap selects the tab.
  Future<void> expectIdentifiedTabs(
    WidgetTester tester,
    List<int> selections,
  ) async {
    final home = dataOf(tester, 'home_tab');
    expect(home.label, 'Home');
    expect(home.flagsCollection.isSelected, Tristate.isTrue);
    expect(home.hasAction(SemanticsAction.tap), isTrue);

    final search = dataOf(tester, 'search_tab');
    expect(search.label, 'Search');
    expect(search.flagsCollection.isSelected, Tristate.isFalse);
    expect(search.hasAction(SemanticsAction.tap), isTrue);

    tester.semantics.tap(
      find.semantics.byPredicate((node) => node.identifier == 'search_tab'),
    );
    await tester.pumpAndSettle();
    expect(selections, [1]);
  }

  group('GlassTabBar.bottom', () {
    Widget bar({required List<GlassTab> tabs, List<int>? selections}) =>
        createTestApp(
          child: GlassTabBar.bottom(
            tabs: tabs,
            selectedIndex: 0,
            onTabSelected: (i) => selections?.add(i),
            maskingQuality: MaskingQuality.off,
          ),
        );

    testWidgets(
        'GIVEN tabs with identifiers WHEN the bar builds '
        'THEN each tab node carries its identifier', (tester) async {
      final semantics = tester.ensureSemantics();
      final selections = <int>[];

      await tester.pumpWidget(bar(tabs: tabs, selections: selections));

      await expectIdentifiedTabs(tester, selections);
      semantics.dispose();
    });

    testWidgets(
        'GIVEN identifiers WHEN the bar builds '
        'THEN no semantics node is added', (tester) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(bar(tabs: plainTabs));
      final without = nodeCount(tester);
      await tester.pumpWidget(bar(tabs: tabs));

      expect(nodeCount(tester), without);
      semantics.dispose();
    });

    testWidgets(
        'GIVEN tabs without identifiers WHEN the bar builds '
        'THEN no tab node has an identifier', (tester) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(bar(tabs: plainTabs));

      for (final label in ['Home', 'Search']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)).identifier,
          isEmpty,
        );
      }
      semantics.dispose();
    });
  });

  group('GlassTabBar.inline', () {
    testWidgets(
        'GIVEN tabs with identifiers WHEN the bar builds '
        'THEN each tab node carries its identifier', (tester) async {
      final semantics = tester.ensureSemantics();
      final selections = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: GlassTabBar.inline(
            tabs: tabs,
            selectedIndex: 0,
            onTabSelected: selections.add,
            maskingQuality: MaskingQuality.off,
          ),
        ),
      );

      await expectIdentifiedTabs(tester, selections);
      semantics.dispose();
    });
  });

  group('GlassTabBar.searchable', () {
    testWidgets(
        'GIVEN tabs with identifiers WHEN the bar builds '
        'THEN each tab node carries its identifier', (tester) async {
      final semantics = tester.ensureSemantics();
      final selections = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: GlassTabBar.searchable(
            tabs: tabs,
            selectedIndex: 0,
            onTabSelected: selections.add,
            maskingQuality: MaskingQuality.off,
            searchConfig: GlassSearchBarConfig(onSearchToggle: (_) {}),
          ),
        ),
      );

      await expectIdentifiedTabs(tester, selections);
      semantics.dispose();
    });
  });

  group('GlassTabBar.bottom as a vertical bar', () {
    setUp(() => GlassNavigationShellState.debugPinningSupported = true);

    tearDown(() {
      GlassNavigationShellState.debugPinningSupported = null;
      VerticalBarRegions.instance.debugReset();
    });

    testWidgets(
      'GIVEN tabs with identifiers WHEN the bar stands vertical '
      'THEN each tab node carries its identifier',
      (tester) async {
        // A display that reserves a trailing strip for the vertical bar.
        const dpr = 3.0;
        tester.view
          ..devicePixelRatio = dpr
          ..physicalSize = const Size(466, 678) * dpr
          ..viewPadding = const FakeViewPadding(
            right: 84 * dpr,
            bottom: 34 * dpr,
          );
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        final selections = <int>[];

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: Stack(
              children: [
                Positioned.fill(
                  child: GlassTabBar.bottom(
                    tabs: tabs,
                    selectedIndex: 0,
                    onTabSelected: selections.add,
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TabBarVerticalLayout), findsOneWidget);

        await expectIdentifiedTabs(tester, selections);
        semantics.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  GlassMenuItem item(
    String title, {
    bool isChecked = false,
    int maxLines = 1,
    List<Widget>? submenu,
  }) =>
      GlassMenuItem(
        title: title,
        isChecked: isChecked,
        maxLines: maxLines,
        submenu: submenu,
        onTap: () {},
      );

  Widget host(
    GlassMenuController controller,
    List<Widget> items, {
    TextDirection textDirection = TextDirection.ltr,
  }) =>
      MaterialApp(
        home: Directionality(
          textDirection: textDirection,
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: GlassMenu(
                controller: controller,
                menuAlignment: GlassMenuAlignment.topLeft,
                menuWidth: 200,
                trigger: const SizedBox(width: 44, height: 44),
                items: items,
              ),
            ),
          ),
        ),
      );

  Finder row(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(GlassMenuItem));

  // How far the title starts inside its row; the row itself sits 12 from the
  // edge of the menu.
  double inset(WidgetTester tester, String title) =>
      tester.getTopLeft(find.text(title)).dx - tester.getTopLeft(row(title)).dx;

  final checkmark = find.byIcon(CupertinoIcons.check_mark);

  group('GlassMenuItem.isChecked', () {
    testWidgets('draws a leading checkmark and indents every row',
        (tester) async {
      final controller = GlassMenuController();
      await tester.pumpWidget(
        host(controller, [item('All', isChecked: true), item('2024')]),
      );
      controller.open();
      await tester.pumpAndSettle();

      expect(checkmark, findsOneWidget);
      expect(
          find.descendant(of: row('All'), matching: checkmark), findsOneWidget);
      expect(tester.getTopLeft(checkmark).dx - tester.getTopLeft(row('All')).dx,
          closeTo(9, 0.01));
      expect(inset(tester, 'All'), closeTo(31, 0.01));
      expect(inset(tester, '2024'), closeTo(31, 0.01));
    });

    testWidgets('a menu without a checked item is not indented',
        (tester) async {
      final controller = GlassMenuController();
      await tester.pumpWidget(host(controller, [item('All'), item('2024')]));
      controller.open();
      await tester.pumpAndSettle();

      expect(checkmark, findsNothing);
      expect(inset(tester, 'All'), closeTo(16, 0.01));
    });

    testWidgets('follows a change while the menu is open', (tester) async {
      final controller = GlassMenuController();
      await tester.pumpWidget(host(controller, [item('All'), item('2024')]));
      controller.open();
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        host(controller, [item('All'), item('2024', isChecked: true)]),
      );
      await tester.pumpAndSettle();

      expect(find.descendant(of: row('2024'), matching: checkmark),
          findsOneWidget);
      expect(inset(tester, 'All'), closeTo(31, 0.01));
    });

    testWidgets('mirrors in right-to-left', (tester) async {
      final controller = GlassMenuController();
      await tester.pumpWidget(host(
        controller,
        [item('All', isChecked: true), item('2024')],
        textDirection: TextDirection.rtl,
      ));
      controller.open();
      await tester.pumpAndSettle();

      final rowRight = tester.getTopRight(row('2024')).dx;
      expect(rowRight - tester.getTopRight(find.text('2024')).dx,
          closeTo(31, 0.01));
      expect(rowRight - tester.getTopRight(checkmark).dx, closeTo(9, 0.01));
    });

    testWidgets('each submenu is its own list', (tester) async {
      final controller = GlassMenuController();
      await tester.pumpWidget(host(controller, [
        item('Sort by', submenu: [
          item('Name', isChecked: true),
          item('Date'),
        ]),
        item('Delete'),
      ]));
      controller.open();
      await tester.pumpAndSettle();
      expect(inset(tester, 'Delete'), closeTo(16, 0.01));

      await tester.tap(find.text('Sort by'));
      await tester.pumpAndSettle();
      expect(checkmark, findsOneWidget);
      expect(inset(tester, 'Date'), closeTo(31, 0.01));
      // The covered list recedes, so its inset shrinks a little.
      expect(inset(tester, 'Delete'), closeTo(15.5, 0.5));
    });

    testWidgets('the indent counts when a title wraps', (tester) async {
      // One line in a regular row, two once the row makes room for the
      // checkmark: a height measured without it would make the menu scroll.
      final controller = GlassMenuController();
      const title = 'Abc defg';
      await tester.pumpWidget(host(controller, [
        item('A', isChecked: true),
        item(title, maxLines: 2),
      ]));
      controller.open();
      await tester.pumpAndSettle();
      final wrapped = tester.getSize(find.text(title)).height;

      final scrollable = tester.state<ScrollableState>(
        find.ancestor(of: row(title), matching: find.byType(Scrollable)).first,
      );
      expect(scrollable.position.maxScrollExtent, 0);

      await tester
          .pumpWidget(host(controller, [item('A'), item(title, maxLines: 2)]));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.text(title)).height, lessThan(wrapped));
    });

    testWidgets(
        'reused item instance re-measures when a sibling toggles isChecked while open',
        (tester) async {
      final controller = GlassMenuController();
      const title = 'Abc defg';
      final sharedRow = item(title, maxLines: 2);

      await tester.pumpWidget(host(controller, [item('A'), sharedRow]));
      controller.open();
      await tester.pumpAndSettle();
      final singleLineHeight = tester.getSize(find.text(title)).height;

      // Toggle a sibling row to checked while keeping the exact same
      // `sharedRow` instance: the height cache must not return the stale
      // unindented measurement.
      await tester.pumpWidget(
        host(controller, [item('A', isChecked: true), sharedRow]),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSize(find.text(title)).height,
        greaterThan(singleLineHeight),
      );
      final scrollable = tester.state<ScrollableState>(
        find.ancestor(of: row(title), matching: find.byType(Scrollable)).first,
      );
      expect(scrollable.position.maxScrollExtent, 0);
    });

    testWidgets('is announced as selected unless overridden', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                item('All', isChecked: true),
                item('2024'),
                GlassMenuItem(
                  title: 'Muted',
                  isChecked: true,
                  semanticsSelected: false,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.getSemantics(row('All')),
          isSemantics(label: 'All', isButton: true, isSelected: true));
      expect(tester.getSemantics(row('2024')),
          isSemantics(label: '2024', hasSelectedState: false));
      expect(
          tester.getSemantics(row('Muted')),
          isSemantics(
              label: 'Muted', hasSelectedState: true, isSelected: false));
      handle.dispose();
    });

    testWidgets('reaches the rows of GlassPullDownButton and GlassContextMenu',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                GlassPullDownButton(
                  icon: const Icon(CupertinoIcons.ellipsis),
                  items: [item('All', isChecked: true), item('2024')],
                ),
                GlassContextMenu(
                  actions: [item('Grid', isChecked: true), item('List')],
                  child: const SizedBox(width: 80, height: 80),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byType(GlassPullDownButton));
      await tester.pumpAndSettle();
      expect(checkmark, findsOneWidget);
      expect(inset(tester, '2024'), closeTo(31, 0.01));
      await tester.tap(find.text('2024'));
      await tester.pumpAndSettle();

      await tester.longPress(find.byType(GlassContextMenu));
      await tester.pumpAndSettle();
      expect(checkmark, findsOneWidget);
      expect(inset(tester, 'List'), closeTo(31, 0.01));
    });
  });
}

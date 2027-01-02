import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  testWidgets('rows are 42 apart with 10 above and below, as in UIMenu',
      (tester) async {
    final controller = GlassMenuController();
    final extents = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: GlassMenu(
              controller: controller,
              menuAlignment: GlassMenuAlignment.topLeft,
              onLevelChanged: (_, extent) => extents.add(extent),
              trigger: const SizedBox(width: 44, height: 44),
              items: [
                for (var i = 0; i < 4; i++)
                  GlassMenuItem(title: 'Row $i', onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.pumpAndSettle();

    Rect row(int i) => tester.getRect(find.ancestor(
          of: find.text('Row $i'),
          matching: find.byType(GlassMenuItem),
        ));
    for (var i = 0; i < 3; i++) {
      expect(row(i + 1).top - row(i).top, closeTo(42, 0.01));
    }
    final list = tester.getRect(find
        .ancestor(
          of: find.text('Row 0'),
          matching: find.byType(SingleChildScrollView),
        )
        .first);
    expect(row(0).top - list.top, closeTo(10, 0.01));
    expect(list.bottom - row(3).bottom, closeTo(10, 0.01));
    expect(extents, [188]);
  });
}

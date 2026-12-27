import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../shared/test_helpers.dart';

void main() {
  group('GlassReorderableList passthrough parameters', () {
    testWidgets(
      'standard constructor forwards CustomScrollView and SliverReorderableList parameters',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        DragBoundaryDelegate<Rect>? boundaryProvider(BuildContext context) =>
            null;

        await tester.pumpWidget(
          createTestApp(
            child: GlassReorderableList(
              itemCount: 3,
              onReorderItem: (_, __) {},
              controller: controller,
              scrollDirection: Axis.horizontal,
              reverse: true,
              primary: false,
              anchor: 0.25,
              cacheExtent: 420.0,
              dragStartBehavior: DragStartBehavior.down,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              restorationId: 'reorder_list_restore',
              clipBehavior: Clip.antiAlias,
              itemExtent: 84.0,
              autoScrollerVelocityScalar: 40.0,
              dragBoundaryProvider: boundaryProvider,
              itemBuilder: (_, index) => SizedBox(
                key: ValueKey<int>(index),
                width: 84,
                child: Text('Item $index'),
              ),
            ),
          ),
        );

        final scrollView =
            tester.widget<CustomScrollView>(find.byType(CustomScrollView));
        expect(scrollView.controller, same(controller));
        expect(scrollView.scrollDirection, Axis.horizontal);
        expect(scrollView.reverse, isTrue);
        expect(scrollView.primary, isFalse);
        expect(scrollView.anchor, 0.25);
        expect(scrollView.cacheExtent, 420.0);
        expect(scrollView.dragStartBehavior, DragStartBehavior.down);
        expect(
          scrollView.keyboardDismissBehavior,
          ScrollViewKeyboardDismissBehavior.onDrag,
        );
        expect(scrollView.restorationId, 'reorder_list_restore');
        expect(scrollView.clipBehavior, Clip.antiAlias);

        final sliver = tester.widget<SliverReorderableList>(
          find.byType(SliverReorderableList),
        );
        expect(sliver.itemExtent, 84.0);
        expect(sliver.autoScrollerVelocityScalar, 40.0);
        expect(sliver.dragBoundaryProvider, same(boundaryProvider));
      },
    );

    testWidgets(
      'forwards itemExtentBuilder and prototypeItem mutually exclusively',
      (tester) async {
        double? extentBuilder(int index, dynamic dimensions) => 56.0;

        await tester.pumpWidget(
          createTestApp(
            child: GlassReorderableList(
              itemCount: 2,
              onReorderItem: (_, __) {},
              itemExtentBuilder: extentBuilder,
              itemBuilder: (_, index) =>
                  Text('Item $index', key: ValueKey<int>(index)),
            ),
          ),
        );
        expect(
          tester
              .widget<SliverReorderableList>(
                find.byType(SliverReorderableList),
              )
              .itemExtentBuilder,
          same(extentBuilder),
        );

        const prototype = SizedBox(height: 52);
        await tester.pumpWidget(
          createTestApp(
            child: GlassReorderableList(
              itemCount: 2,
              onReorderItem: (_, __) {},
              prototypeItem: prototype,
              itemBuilder: (_, index) =>
                  Text('Item $index', key: ValueKey<int>(index)),
            ),
          ),
        );
        expect(
          tester
              .widget<SliverReorderableList>(
                find.byType(SliverReorderableList),
              )
              .prototypeItem,
          same(prototype),
        );
      },
    );

    testWidgets(
      'grouped constructor forwards controller, scroll, and reorder options',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: GlassReorderableList.grouped(
                itemCount: 2,
                onReorderItem: (_, __) {},
                controller: controller,
                reverse: true,
                primary: false,
                anchor: 0.1,
                cacheExtent: 300.0,
                dragStartBehavior: DragStartBehavior.down,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                restorationId: 'grouped_reorder_restore',
                clipBehavior: Clip.none,
                itemExtent: 56.0,
                autoScrollerVelocityScalar: 32.0,
                surfaceStyle: GlassSurfaceStyle.solid,
                itemBuilder: (_, index) => GlassListTile(
                  key: ValueKey<int>(index),
                  title: Text('Row $index'),
                ),
              ),
            ),
          ),
        );

        final scrollView =
            tester.widget<CustomScrollView>(find.byType(CustomScrollView));
        expect(scrollView.controller, same(controller));
        expect(scrollView.scrollDirection, Axis.vertical);
        expect(scrollView.reverse, isTrue);
        expect(scrollView.primary, isFalse);
        expect(scrollView.anchor, 0.1);
        expect(scrollView.cacheExtent, 300.0);
        expect(scrollView.dragStartBehavior, DragStartBehavior.down);
        expect(
          scrollView.keyboardDismissBehavior,
          ScrollViewKeyboardDismissBehavior.onDrag,
        );
        expect(scrollView.restorationId, 'grouped_reorder_restore');
        expect(scrollView.clipBehavior, Clip.none);

        final sliver = tester.widget<SliverReorderableList>(
          find.byType(SliverReorderableList),
        );
        expect(sliver.itemExtent, 56.0);
        expect(sliver.autoScrollerVelocityScalar, 32.0);
      },
    );

    testWidgets(
      'invokes caller onReorderStart and onReorderEnd during drag',
      (tester) async {
        int? startedIndex;
        int? endedIndex;

        await tester.pumpWidget(
          createTestApp(
            child: GlassReorderableList(
              itemCount: 3,
              onReorderItem: (_, __) {},
              onReorderStart: (index) => startedIndex = index,
              onReorderEnd: (index) => endedIndex = index,
              itemBuilder: (_, index) => ReorderableDragStartListener(
                key: ValueKey<int>(index),
                index: index,
                child: SizedBox(
                  height: 56,
                  child: Center(child: Text('Row $index')),
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Row 0')),
        );
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveBy(const Offset(0, 70));
        await tester.pump();
        expect(startedIndex, 0);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(endedIndex, isNotNull);
      },
    );

    test('validates mutually exclusive extent assertions', () {
      expect(
        () => GlassReorderableList(
          itemCount: 1,
          onReorderItem: (_, __) {},
          itemExtent: 48,
          prototypeItem: const SizedBox(height: 48),
          itemBuilder: (_, i) => Text('$i', key: ValueKey<int>(i)),
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassReorderableList.grouped(
          itemCount: -1,
          onReorderItem: (_, __) {},
          itemBuilder: (_, i) => Text('$i', key: ValueKey<int>(i)),
        ),
        throwsAssertionError,
      );
    });
  });
}

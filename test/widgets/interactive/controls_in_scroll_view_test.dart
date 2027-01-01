import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Past the hand-over of a resting finger, and well past it.
const _rest = Duration(milliseconds: 200);

/// Short of the hand-over, but past the framework's own 100 ms tap-down delay.
const _hesitation = Duration(milliseconds: 120);

void main() {
  late ScrollController scroll;

  setUp(() => scroll = ScrollController());
  tearDown(() => scroll.dispose());

  Widget page(Widget control, {double contentHeight = 3000}) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: SizedBox(
              height: contentHeight,
              child: Padding(
                padding: const EdgeInsets.only(top: 300),
                child: Align(alignment: Alignment.topCenter, child: control),
              ),
            ),
          ),
        ),
      );

  Future<void> swipeUp(WidgetTester tester, TestGesture gesture) async {
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  group('GlassSegmentedControl in a scroll view', () {
    late List<int> reported;

    setUp(() => reported = []);

    Widget control() {
      var selected = 0;
      return StatefulBuilder(
        builder: (context, setState) => SizedBox(
          width: 300,
          child: GlassSegmentedControl(
            segments: const [
              GlassSegment(label: 'One'),
              GlassSegment(label: 'Two'),
              GlassSegment(label: 'Three'),
            ],
            selectedIndex: selected,
            onSegmentSelected: (index) {
              reported.add(index);
              setState(() => selected = index);
            },
          ),
        ),
      );
    }

    double lift(WidgetTester tester) => tester
        .widgetList<AnimatedGlassIndicator>(find.byType(AnimatedGlassIndicator))
        .map((indicator) => indicator.thickness)
        .reduce((a, b) => a > b ? a : b);

    testWidgets('an immediate swipe scrolls without lifting the pill',
        (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('One').first));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(lift(tester), 0);
      await swipeUp(tester, gesture);
      expect(lift(tester), 0);
      expect(scroll.offset, greaterThan(50));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, isEmpty);
    });

    testWidgets('a swipe after a short hesitation scrolls without selecting',
        (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Three').first));
      await tester.pump(_hesitation);
      await swipeUp(tester, gesture);
      expect(scroll.offset, greaterThan(50));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, isEmpty);
    });

    double labelOpacity(WidgetTester tester, String label) => tester
        .widget<AnimatedOpacity>(find
            .ancestor(
                of: find.text(label).first,
                matching: find.byType(AnimatedOpacity))
            .first)
        .opacity;

    testWidgets('a resting finger selects on release', (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Two').first));
      await tester.pump(_rest);
      await tester.pump(const Duration(milliseconds: 100));
      expect(labelOpacity(tester, 'Two'), lessThan(1));
      expect(lift(tester), 0);
      expect(reported, isEmpty);

      // The page no longer scrolls.
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(scroll.offset, 0);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(labelOpacity(tester, 'Two'), 1);
      expect(lift(tester), lessThan(0.01));
      expect(reported, [1]);
    });

    testWidgets('a held finger selects the segment it is released on',
        (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Three').first));
      await tester.pump(_rest);
      await gesture.moveTo(tester.getCenter(find.text('Two').first));
      await tester.pump();
      expect(labelOpacity(tester, 'Three'), 1);
      expect(labelOpacity(tester, 'Two'), lessThan(1));
      expect(lift(tester), 0);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, [1]);
    });

    testWidgets(
        'a held finger selects nothing on the pill, far away or on '
        'cancel', (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();
      final three = tester.getCenter(find.text('Three').first);

      for (final target in [
        tester.getCenter(find.text('One').first),
        three + const Offset(0, 200),
      ]) {
        final gesture = await tester.startGesture(three);
        await tester.pump(_rest);
        await gesture.moveTo(target);
        await tester.pump();
        expect(labelOpacity(tester, 'Three'), 1);
        await gesture.up();
        await tester.pumpAndSettle();
      }

      final gesture = await tester.startGesture(three);
      await tester.pump(_rest);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(labelOpacity(tester, 'Three'), 1);
      expect(reported, isEmpty);
    });

    testWidgets('a held finger finds its segment in right-to-left order',
        (tester) async {
      await tester.pumpWidget(page(
        Directionality(textDirection: TextDirection.rtl, child: control()),
      ));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Three').first));
      await tester.pump(_rest);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, [2]);
    });

    testWidgets('the pill follows a finger that rested first', (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('One').first));
      await tester.pump(_rest);
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, [2]);
      expect(lift(tester), lessThan(0.01));
    });

    testWidgets('a cancelled drag after a rest drops the pill', (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('One').first));
      await tester.pump(_rest);
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(lift(tester), greaterThan(0));

      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(lift(tester), lessThan(0.01));
      expect(reported, isEmpty);
    });

    testWidgets('taps and immediate sideways drags still select',
        (tester) async {
      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Two').first);
      await tester.pumpAndSettle();
      expect(reported, [1]);

      await tester.timedDrag(find.text('Two').first, const Offset(100, 0),
          const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(reported, [1, 2]);
      expect(scroll.offset, 0);
    });

    testWidgets('a touch that cannot scroll reacts at once', (tester) async {
      Future<void> expectImmediateLift(PointerDeviceKind kind) async {
        final gesture = await tester
            .startGesture(tester.getCenter(find.text('One').first), kind: kind);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
        expect(lift(tester), greaterThan(0));
        await gesture.up();
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(page(control()));
      await tester.pumpAndSettle();
      await expectImmediateLift(PointerDeviceKind.mouse);

      // The content fits, so there is nothing to scroll.
      await tester.pumpWidget(page(control(), contentHeight: 400));
      await tester.pumpAndSettle();
      await expectImmediateLift(PointerDeviceKind.touch);
    });

    testWidgets(
        'holding a disabled segment in a scroll view does not lift or drag '
        'the selected pill', (tester) async {
      var selected = 0;
      await tester.pumpWidget(page(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: 'One'),
                GlassSegment(label: 'Two', enabled: false),
                GlassSegment(label: 'Three'),
              ],
              selectedIndex: selected,
              onSegmentSelected: (index) {
                reported.add(index);
                setState(() => selected = index);
              },
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Two').first));
      await tester.pump(_rest);
      await tester.pump(const Duration(milliseconds: 100));
      expect(lift(tester), 0);
      expect(labelOpacity(tester, 'Two'), 1);

      // Dragging from a held disabled segment must not pull the selected pill
      // onto segment Three.
      await gesture.moveTo(tester.getCenter(find.text('Three').first));
      await tester.pump(const Duration(milliseconds: 100));
      expect(lift(tester), 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, isEmpty);
      expect(selected, 0);
    });

    testWidgets(
        'holding in noSelection state dims and selects enabled segments while '
        'ignoring disabled ones', (tester) async {
      var selected = GlassSegmentedControl.noSelection;
      await tester.pumpWidget(page(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: 'One'),
                GlassSegment(label: 'Two', enabled: false),
                GlassSegment(label: 'Three'),
              ],
              selectedIndex: selected,
              onSegmentSelected: (index) {
                reported.add(index);
                setState(() => selected = index);
              },
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // Holding a disabled segment while unselected is a no-op.
      final disabledHold =
          await tester.startGesture(tester.getCenter(find.text('Two').first));
      await tester.pump(_rest);
      await tester.pump(const Duration(milliseconds: 100));
      expect(labelOpacity(tester, 'Two'), 1);
      await disabledHold.up();
      await tester.pumpAndSettle();
      expect(reported, isEmpty);
      expect(selected, GlassSegmentedControl.noSelection);

      // Holding an enabled segment while unselected dims it and selects on
      // release.
      final enabledHold =
          await tester.startGesture(tester.getCenter(find.text('Three').first));
      await tester.pump(_rest);
      await tester.pump(const Duration(milliseconds: 100));
      expect(labelOpacity(tester, 'Three'), lessThan(1));
      await enabledHold.up();
      await tester.pumpAndSettle();
      expect(reported, [2]);
      expect(selected, 2);
    });
  });

  group('GlassPullDownButton in a scroll view', () {
    late List<String> tapped;

    setUp(() => tapped = []);

    Widget button() => GlassPullDownButton(
          label: 'Sort',
          icon: const Icon(Icons.sort),
          items: [
            GlassMenuItem(title: 'Name', onTap: () => tapped.add('Name')),
            GlassMenuItem(title: 'Date', onTap: () => tapped.add('Date')),
          ],
        );

    testWidgets('a swipe scrolls without opening the menu', (tester) async {
      await tester.pumpWidget(page(button()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Sort')));
      await tester.pump(_hesitation);
      expect(find.text('Name'), findsNothing);
      await swipeUp(tester, gesture);
      expect(find.text('Name'), findsNothing);
      expect(scroll.offset, greaterThan(50));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Name'), findsNothing);
    });

    testWidgets('a resting finger opens the menu and slides to an item',
        (tester) async {
      await tester.pumpWidget(page(button()));
      await tester.pumpAndSettle();

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Sort')));
      await tester.pump(_rest);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Date'), findsOneWidget);

      await gesture.moveTo(tester.getCenter(find.text('Date')));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tapped, ['Date']);
      expect(find.text('Date'), findsNothing);
      expect(scroll.offset, 0);
    });

    testWidgets('the menu stays open after a tap or a hold in place',
        (tester) async {
      await tester.pumpWidget(page(button()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sort'));
      await tester.pumpAndSettle();
      expect(find.text('Name'), findsOneWidget);
      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(find.text('Name'), findsNothing);

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Sort')));
      await tester.pump(_rest);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Name'), findsOneWidget);
    });
  });
}

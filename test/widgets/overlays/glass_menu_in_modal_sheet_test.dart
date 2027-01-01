import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/utils/pointer_claim_notification.dart';

import '../../shared/test_helpers.dart';

/// A finger that slides through an open menu must not drag the sheet the
/// menu's trigger sits in.
void main() {
  late GlassModalSheetController sheet;
  late List<String> tapped;
  late List<GlassSheetState> states;

  setUp(() {
    sheet = GlassModalSheetController();
    tapped = [];
    states = [];
  });

  Widget menu() => GlassMenu(
        enableContinuousSwipe: true,
        triggerBuilder: (context, toggle) => GlassButton.custom(
          onTap: toggle,
          width: 100,
          height: 44,
          child: const Text('Sort'),
        ),
        items: [
          GlassMenuItem(title: 'Name', onTap: () => tapped.add('Name')),
          GlassMenuItem(title: 'Date', onTap: () => tapped.add('Date')),
        ],
      );

  Widget app(Widget control, GlassSheetDetent detent) => createTestApp(
        child: Stack(
          children: [
            GlassModalSheet(
              controller: sheet,
              detents: {detent},
              initialState: detent == GlassSheetDetent.large
                  ? GlassSheetState.full
                  : GlassSheetState.half,
              onStateChanged: states.add,
              child: Builder(builder: (context) {
                final scroll = ScrollControllerProvider.of(context);
                return SingleChildScrollView(
                  controller: scroll?.controller,
                  physics: scroll?.physics,
                  child: SizedBox(
                    height: detent == GlassSheetDetent.large ? 2000 : 400,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child:
                          Align(alignment: Alignment.topCenter, child: control),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      );

  Future<void> dragBy(
      WidgetTester tester, TestGesture gesture, Offset offset) async {
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(offset / 10);
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Finder sheetSurface() => find.byKey(const Key('glass_modal_sheet_fill'));

  for (final detent in [GlassSheetDetent.large, GlassSheetDetent.fitted]) {
    group('${detent.name} sheet', () {
      testWidgets('stays put while a finger slides through the menu',
          (tester) async {
        await tester.pumpWidget(app(menu(), detent));
        await tester.pumpAndSettle();
        states.clear();
        final resting = sheet.value;
        final frame = tester.getRect(sheetSurface());
        final trigger = tester.getCenter(find.text('Sort'));

        final gesture = await tester.startGesture(trigger);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 400));
        final item = tester.getCenter(find.text('Date'));
        expect(item.dy, greaterThan(trigger.dy + 20));

        await dragBy(tester, gesture, item - trigger);
        await tester.pump(const Duration(milliseconds: 300));
        expect(sheet.value, resting);
        expect(tester.getRect(sheetSurface()), rectMoreOrLessEquals(frame));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(tapped, ['Date']);
        expect(sheet.value, resting);
        expect(states, isEmpty);
      });

      testWidgets('follows the next finger again', (tester) async {
        await tester.pumpWidget(app(menu(), detent));
        await tester.pumpAndSettle();
        final resting = sheet.value;
        final trigger = tester.getCenter(find.text('Sort'));

        final swipe = await tester.startGesture(trigger);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 400));
        await dragBy(
            tester, swipe, tester.getCenter(find.text('Date')) - trigger);
        await swipe.up();
        await tester.pumpAndSettle();

        final drag =
            await tester.startGesture(trigger + const Offset(-200, 40));
        await dragBy(tester, drag, const Offset(0, 60));
        expect(sheet.value, lessThan(resting));
        await drag.up();
        await tester.pumpAndSettle();
        expect(sheet.value, resting);
      });
    });
  }

  testWidgets('a control that claims the finger late gets the sheet put back',
      (tester) async {
    late BuildContext control;
    await tester.pumpWidget(app(
      Builder(builder: (context) {
        control = context;
        return const SizedBox(width: 100, height: 44, child: Text('Hold'));
      }),
      GlassSheetDetent.large,
    ));
    await tester.pumpAndSettle();
    final resting = sheet.value;

    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Hold')), pointer: 77);
    await gesture.moveBy(const Offset(0, 14));
    await tester.pump();
    expect(sheet.value, lessThan(resting));

    const PointerClaimNotification(77).dispatch(control);
    await tester.pumpAndSettle();
    expect(sheet.value, moreOrLessEquals(resting));

    await dragBy(tester, gesture, const Offset(0, 200));
    expect(sheet.value, moreOrLessEquals(resting));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(sheet.value, moreOrLessEquals(resting));
    expect(sheet.currentState, GlassSheetState.full);
  });

  testWidgets('reusing a previously claimed pointer ID still drags the sheet',
      (tester) async {
    await tester.pumpWidget(app(menu(), GlassSheetDetent.fitted));
    await tester.pumpAndSettle();
    final resting = sheet.value;
    final trigger = tester.getCenter(find.text('Sort'));

    // First gesture claims pointer 42 for the menu.
    final swipe = await tester.startGesture(trigger, pointer: 42);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));
    await dragBy(tester, swipe, tester.getCenter(find.text('Date')) - trigger);
    await swipe.up();
    await tester.pumpAndSettle();
    expect(tapped, ['Date']);

    // A subsequent gesture reusing pointer 42 must not be ignored by stale
    // _claimedPointer state.
    final drag = await tester.startGesture(
      trigger + const Offset(-200, 40),
      pointer: 42,
    );
    await dragBy(tester, drag, const Offset(0, 60));
    expect(sheet.value, lessThan(resting));
    await drag.up();
    await tester.pumpAndSettle();
    expect(sheet.value, moreOrLessEquals(resting));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../shared/test_helpers.dart';

/// User dismissal honours a [PopScope] inside the sheet, and the sheet's
/// screen-reader strings can be replaced.
void main() {
  Future<void> showSheet(
    WidgetTester tester, {
    required Widget sheet,
    String? barrierLabel,
    String? dragIndicatorSemanticLabel,
    String? dragIndicatorSemanticHint,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => GlassModalSheet.show<void>(
                context: context,
                barrierLabel: barrierLabel,
                dragIndicatorSemanticLabel: dragIndicatorSemanticLabel,
                dragIndicatorSemanticHint: dragIndicatorSemanticHint,
                builder: (context) => sheet,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapBarrier(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
  }

  group('GlassModalSheet.show and PopScope', () {
    testWidgets('a barrier tap leaves a sheet whose PopScope cannot pop',
        (tester) async {
      final didPops = <bool>[];
      await showSheet(
        tester,
        sheet: PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => didPops.add(didPop),
          child: const Text('Sheet Content'),
        ),
      );

      await tapBarrier(tester);

      expect(find.text('Sheet Content'), findsOneWidget);
      expect(didPops, [false]);
    });

    testWidgets('a swipe down leaves a sheet whose PopScope cannot pop',
        (tester) async {
      final didPops = <bool>[];
      await showSheet(
        tester,
        sheet: PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => didPops.add(didPop),
          child: const Text('Sheet Content'),
        ),
      );

      await tester.fling(
        find.bySemanticsLabel('Drag handle'),
        const Offset(0, 600),
        2000,
      );
      await tester.pumpAndSettle();

      expect(find.text('Sheet Content'), findsOneWidget);
      expect(didPops, [false]);
    });

    testWidgets('a barrier tap still closes a sheet without a PopScope',
        (tester) async {
      await showSheet(tester, sheet: const Text('Sheet Content'));

      await tapBarrier(tester);

      expect(find.text('Sheet Content'), findsNothing);
    });
  });

  testWidgets('canDismiss returning false keeps the sheet at its detent',
      (tester) async {
    final controller = GlassModalSheetController();
    var asked = 0;
    await tester.pumpWidget(
      createTestApp(
        child: Stack(
          children: [
            GlassModalSheet(
              controller: controller,
              initialState: GlassSheetState.half,
              canDismiss: () {
                asked++;
                return false;
              },
              child: const Text('Sheet Content'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    controller.snapToState(GlassSheetState.hidden);
    await tester.pumpAndSettle();

    expect(asked, 1);
    expect(controller.currentState, GlassSheetState.half);
  });

  testWidgets('barrier and drag handle announce the labels they are given',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await showSheet(
      tester,
      sheet: const Text('Sheet Content'),
      barrierLabel: 'Funga',
      dragIndicatorSemanticLabel: 'Kishikio',
      dragIndicatorSemanticHint: 'Telezesha chini ili kufunga',
    );

    expect(find.bySemanticsLabel('Funga'), findsOneWidget);
    expect(find.bySemanticsLabel('Kishikio'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kishikio')).hint,
      'Telezesha chini ili kufunga',
    );
    expect(find.bySemanticsLabel('Drag handle'), findsNothing);
    semantics.dispose();
  });
}

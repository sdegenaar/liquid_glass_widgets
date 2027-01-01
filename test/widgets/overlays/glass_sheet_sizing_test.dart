import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/overlays/glass_modal_sheet.dart'
    show SheetGeometry, SheetMorphGeometry;

void main() {
  group('GlassSheetSizing value semantics', () {
    test('equality, hashCode, and toString', () {
      expect(GlassSheetSizing.automatic, equals(GlassSheetSizing.automatic));
      expect(GlassSheetSizing.form, equals(GlassSheetSizing.form));
      expect(GlassSheetSizing.page, equals(GlassSheetSizing.page));
      expect(GlassSheetSizing.fitted, equals(GlassSheetSizing.fitted));
      expect(
        const GlassSheetSizing.fixed(width: 480, height: 520),
        equals(const GlassSheetSizing.fixed(width: 480, height: 520)),
      );
      expect(
        const GlassSheetSizing.fixed(width: 480, height: 520).hashCode,
        equals(const GlassSheetSizing.fixed(width: 480, height: 520).hashCode),
      );
      expect(
        const GlassSheetSizing.fixed(width: 480),
        isNot(equals(const GlassSheetSizing.fixed(width: 500))),
      );
      expect(
        const GlassSheetSizing.fittedWith(minWidth: 300, maxWidth: 500),
        equals(const GlassSheetSizing.fittedWith(minWidth: 300, maxWidth: 500)),
      );
      expect(GlassSheetSizing.form.toString(), 'GlassSheetSizing.form');
      expect(GlassSheetSizing.page.toString(), 'GlassSheetSizing.page');
      expect(GlassSheetSizing.fitted.toString(), 'GlassSheetSizing.fitted');
      expect(
        const GlassSheetSizing.fixed(width: 420, height: 500).toString(),
        contains('420.0'),
      );
    });
  });

  group('SheetMorphGeometry.restingRect with GlassSheetSizing', () {
    const ipadSize = Size(1032, 1376);
    const iphoneSize = Size(402, 874);

    const largeOnly = SheetGeometry(
      mode: GlassSheetMode.dismissible,
      halfSize: 0.525,
      peekSize: 90.0,
      enablePeek: false,
      enableHalf: false,
      enableFull: true,
    );

    const multiStop = SheetGeometry(
      mode: GlassSheetMode.dismissible,
      halfSize: 0.525,
      peekSize: 90.0,
      enablePeek: false,
      enableHalf: true,
      enableFull: true,
    );

    test('form on iPadOS 27 (1032x1376) matches live 580x660 centred card', () {
      final rect = SheetMorphGeometry.restingRect(
        state: GlassSheetState.full,
        geometry: largeOnly,
        screenSize: ipadSize,
        horizontalMargin: 8,
        bottomMargin: 8,
        bottomInset: 20,
        bottomRadius: 32,
        sizing: GlassSheetSizing.form,
      );
      expect(rect.left, closeTo(226.0, 0.01));
      expect(rect.top, closeTo(358.0, 0.01));
      expect(rect.width, closeTo(580.0, 0.01));
      expect(rect.height, closeTo(660.0, 0.01));
    });

    test('page on iPadOS 27 (1032x1376) matches live 928x1312 centred card',
        () {
      final rect = SheetMorphGeometry.restingRect(
        state: GlassSheetState.full,
        geometry: largeOnly,
        screenSize: ipadSize,
        horizontalMargin: 8,
        bottomMargin: 8,
        bottomInset: 20,
        bottomRadius: 32,
        sizing: GlassSheetSizing.page,
      );
      expect(rect.left, closeTo(52.0, 0.01));
      expect(rect.top, closeTo(32.0, 0.01));
      expect(rect.width, closeTo(928.0, 0.01));
      expect(rect.height, closeTo(1312.0, 0.01));
    });

    test('form with multi-stop detents on iPadOS anchors at bottom 580pt wide',
        () {
      final rect = SheetMorphGeometry.restingRect(
        state: GlassSheetState.half,
        geometry: multiStop,
        screenSize: ipadSize,
        horizontalMargin: 8,
        bottomMargin: 8,
        bottomInset: 20,
        bottomRadius: 38,
        sizing: GlassSheetSizing.form,
      );
      expect(rect.left, closeTo(226.0, 0.01));
      expect(rect.width, closeTo(580.0, 0.01));
      expect(rect.bottom, closeTo(1376.0 - 8.0, 0.01));
    });

    test('placement leading and trailing respect LTR and RTL', () {
      final ltrLeading = SheetMorphGeometry.restingRect(
        state: GlassSheetState.full,
        geometry: largeOnly,
        screenSize: ipadSize,
        horizontalMargin: 8,
        bottomMargin: 8,
        bottomInset: 0,
        bottomRadius: 32,
        sizing: GlassSheetSizing.form,
        placement: GlassSheetPlacement.leading,
        textDirection: TextDirection.ltr,
      );
      expect(ltrLeading.left, closeTo(32.0, 0.01));
      expect(ltrLeading.width, closeTo(580.0, 0.01));

      final rtlLeading = SheetMorphGeometry.restingRect(
        state: GlassSheetState.full,
        geometry: largeOnly,
        screenSize: ipadSize,
        horizontalMargin: 8,
        bottomMargin: 8,
        bottomInset: 0,
        bottomRadius: 32,
        sizing: GlassSheetSizing.form,
        placement: GlassSheetPlacement.leading,
        textDirection: TextDirection.rtl,
      );
      expect(rtlLeading.right, closeTo(1032.0 - 32.0, 0.01));
      expect(rtlLeading.width, closeTo(580.0, 0.01));
    });

    test('compact iPhone viewport keeps full-width bottom sheet', () {
      final rect = SheetMorphGeometry.restingRect(
        state: GlassSheetState.half,
        geometry: multiStop,
        screenSize: iphoneSize,
        horizontalMargin: 8,
        bottomMargin: 8,
        bottomInset: 34,
        bottomRadius: 54,
        sizing: GlassSheetSizing.form,
      );
      expect(rect.left, closeTo(8.0, 0.01));
      expect(rect.width, closeTo(402.0 - 16.0, 0.01));
    });
  });

  group('GlassModalSheet widget sizing on regular & compact viewports', () {
    Future<void> pumpSheetApp(
      WidgetTester tester, {
      required Size surfaceSize,
      required Widget child,
      TextDirection textDirection = TextDirection.ltr,
    }) async {
      tester.view.physicalSize = surfaceSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        CupertinoApp(
          home: Directionality(
            textDirection: textDirection,
            child: child,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        'GlassModalSheet.show with GlassSheetSizing.form centres 580x660 on iPad',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                sizing: GlassSheetSizing.form,
                builder: (_) => Container(
                  key: contentKey,
                  alignment: Alignment.center,
                  child: const Text('Form Body'),
                ),
              );
            },
            child: const Text('Open Form'),
          ),
        ),
      );

      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.left, closeTo(226.0, 1.0));
      expect(rect.top, closeTo(358.0, 1.0));
      expect(rect.width, closeTo(580.0, 1.0));
      expect(rect.height, closeTo(660.0, 1.0));
    });

    testWidgets(
        'GlassModalSheet.show with GlassSheetSizing.page centres 928x1312 on iPad',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                sizing: GlassSheetSizing.page,
                builder: (_) => Container(
                  key: contentKey,
                  child: const Text('Page Body'),
                ),
              );
            },
            child: const Text('Open Page'),
          ),
        ),
      );

      await tester.tap(find.text('Open Page'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.left, closeTo(52.0, 1.0));
      expect(rect.top, closeTo(32.0, 1.0));
      expect(rect.width, closeTo(928.0, 1.0));
      expect(rect.height, closeTo(1312.0, 1.0));
    });

    testWidgets(
        'GlassModalSheet.show with GlassSheetSizing.fitted shrink-wraps 320x260 on iPad',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                sizing: GlassSheetSizing.fitted,
                builder: (_) => SizedBox(
                  key: contentKey,
                  width: 320,
                  height: 260,
                  child: const Center(child: Text('Fitted Body')),
                ),
              );
            },
            child: const Text('Open Fitted'),
          ),
        ),
      );

      await tester.tap(find.text('Open Fitted'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.width, closeTo(320.0, 1.0));
      expect(rect.height, closeTo(260.0, 1.0));
      expect(rect.left, closeTo((1032.0 - 320.0) / 2.0, 1.0));
      expect(rect.top, closeTo((1376.0 - 260.0) / 2.0, 1.0));
    });

    testWidgets(
        'GlassModalSheet.show with GlassSheetSizing.fixed honours dimensions & clamps',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                sizing: const GlassSheetSizing.fixed(width: 440, height: 400),
                builder: (_) => Container(
                  key: contentKey,
                  child: const Text('Fixed Body'),
                ),
              );
            },
            child: const Text('Open Fixed'),
          ),
        ),
      );

      await tester.tap(find.text('Open Fixed'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.width, closeTo(440.0, 1.0));
      expect(rect.height, closeTo(400.0, 1.0));
      expect(rect.left, closeTo((1032.0 - 440.0) / 2.0, 1.0));
      expect(rect.top, closeTo((1376.0 - 400.0) / 2.0, 1.0));
    });

    testWidgets(
        'GlassSheetSizing.form with explicit multi-stop detents docks 580pt at bottom',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                sizing: GlassSheetSizing.form,
                detents: const {
                  GlassSheetDetent.medium,
                  GlassSheetDetent.large,
                },
                builder: (_) => Container(
                  key: contentKey,
                  child: const Text('Detent Form'),
                ),
              );
            },
            child: const Text('Open Detent Form'),
          ),
        ),
      );

      await tester.tap(find.text('Open Detent Form'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.left, closeTo(226.0, 1.0));
      expect(rect.width, closeTo(580.0, 1.0));
      expect(rect.bottom, closeTo(1376.0 - 8.0, 1.0));
    });

    testWidgets('restingWidthOf reports exact width for sizing presets',
        (tester) async {
      late double autoW;
      late double formW;
      late double pageW;
      late double fixedW;

      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) {
            autoW = GlassModalSheet.restingWidthOf(context);
            formW = GlassModalSheet.restingWidthOf(
              context,
              sizing: GlassSheetSizing.form,
            );
            pageW = GlassModalSheet.restingWidthOf(
              context,
              sizing: GlassSheetSizing.page,
            );
            fixedW = GlassModalSheet.restingWidthOf(
              context,
              sizing: const GlassSheetSizing.fixed(width: 420),
            );
            return const SizedBox.shrink();
          },
        ),
      );

      expect(autoW, closeTo(1032.0 - 16.0, 0.01));
      expect(formW, closeTo(580.0, 0.01));
      expect(pageW, closeTo(928.0, 0.01));
      expect(fixedW, closeTo(420.0, 0.01));
    });

    testWidgets(
        'floating form sheet on iPhone compact width fills screen width',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(402, 874),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                sizing: GlassSheetSizing.form,
                builder: (_) => Container(
                  key: contentKey,
                  child: const Text('Compact Form'),
                ),
              );
            },
            child: const Text('Open Compact'),
          ),
        ),
      );

      await tester.tap(find.text('Open Compact'));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.width, closeTo(402.0, 1.0));
    });

    test(
        'SheetGeometry.positionForState does not clamp full to disabled halfSize',
        () {
      const shortLargeOnly = SheetGeometry(
        mode: GlassSheetMode.dismissible,
        halfSize: 0.75,
        fullSize: 300.0,
        peekSize: 90.0,
        enablePeek: false,
        enableHalf: false,
        enableFull: true,
      );
      expect(
        shortLargeOnly.positionForState(GlassSheetState.full, 1000.0),
        closeTo(0.3, 1e-6),
      );
    });

    testWidgets(
        'short fixed floating card stays exact height even when below halfSize and dismisses cleanly',
        (tester) async {
      final contentKey = GlobalKey();
      await pumpSheetApp(
        tester,
        surfaceSize: const Size(1032, 1376),
        child: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () {
              GlassModalSheet.show<void>(
                context: context,
                halfSize: 0.75,
                sizing: const GlassSheetSizing.fixed(width: 400, height: 180),
                builder: (_) => Container(
                  key: contentKey,
                  alignment: Alignment.center,
                  child: const Text('Short Card'),
                ),
              );
            },
            child: const Text('Open Short'),
          ),
        ),
      );

      await tester.tap(find.text('Open Short'));
      await tester.pumpAndSettle();

      // Exact centred 400x180 card: left = (1032-400)/2 = 316,
      // top = (1376-180)/2 = 598 (top edge = 778/1376 = 0.565 < halfSize 0.75).
      final rect = tester.getRect(find.byKey(contentKey));
      expect(rect.left, closeTo(316.0, 1.0));
      expect(rect.top, closeTo(598.0, 1.0));
      expect(rect.width, closeTo(400.0, 1.0));
      expect(rect.height, closeTo(180.0, 1.0));

      // Swiping down dismisses the short floating card cleanly.
      await tester.fling(
        find.byKey(contentKey),
        const Offset(0, 400),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.text('Short Card'), findsNothing);
    });
  });
}

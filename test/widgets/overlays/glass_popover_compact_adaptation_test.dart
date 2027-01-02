import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  group('GlassPopover compactAdaptation', () {
    Future<void> pumpPopoverApp(
      WidgetTester tester, {
      required Size surfaceSize,
      required GlassPresentationAdaptation compactAdaptation,
      GlassPopoverController? controller,
      VoidCallback? onOpen,
      VoidCallback? onClose,
      bool showArrow = true,
      double? popoverHeight,
    }) async {
      tester.view.physicalSize = surfaceSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: GlassPopover(
                showArrow: showArrow,
                compactAdaptation: compactAdaptation,
                popoverHeight: popoverHeight,
                controller: controller,
                onOpen: onOpen,
                onClose: onClose,
                trigger: const Text('Open Popover'),
                contentBuilder: (context, close) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Popover Body'),
                      CupertinoButton(
                        onPressed: close,
                        child: const Text('Close Inner'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        'compactAdaptation.sheet adapts to GlassModalSheet on compact width (<600pt)',
        (tester) async {
      final controller = GlassPopoverController();
      var opens = 0;
      var closes = 0;

      await pumpPopoverApp(
        tester,
        surfaceSize: const Size(402, 874),
        compactAdaptation: GlassPresentationAdaptation.sheet,
        controller: controller,
        onOpen: () => opens++,
        onClose: () => closes++,
      );

      await tester.tap(find.text('Open Popover'));
      await tester.pumpAndSettle();

      expect(opens, 1);
      expect(closes, 0);
      expect(controller.isOpen, isTrue);
      expect(find.byType(GlassModalSheet), findsOneWidget);
      expect(find.text('Popover Body'), findsOneWidget);

      await tester.tap(find.text('Close Inner'));
      await tester.pumpAndSettle();

      expect(closes, 1);
      expect(controller.isOpen, isFalse);
      expect(find.byType(GlassModalSheet), findsNothing);
    });

    testWidgets(
        'compactAdaptation.sheet stays anchored popover on regular width (>=600pt)',
        (tester) async {
      final controller = GlassPopoverController();
      await pumpPopoverApp(
        tester,
        surfaceSize: const Size(1024, 768),
        compactAdaptation: GlassPresentationAdaptation.sheet,
        controller: controller,
      );

      await tester.tap(find.text('Open Popover'));
      await tester.pumpAndSettle();

      expect(controller.isOpen, isTrue);
      expect(find.byType(GlassModalSheet), findsNothing);
      expect(find.text('Popover Body'), findsOneWidget);

      controller.close();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
    });

    testWidgets(
        'compactAdaptation.popover and .none stay anchored popover on compact width',
        (tester) async {
      for (final mode in [
        GlassPresentationAdaptation.automatic,
        GlassPresentationAdaptation.popover,
        GlassPresentationAdaptation.none,
      ]) {
        final controller = GlassPopoverController();
        await pumpPopoverApp(
          tester,
          surfaceSize: const Size(402, 874),
          compactAdaptation: mode,
          controller: controller,
        );

        await tester.tap(find.text('Open Popover'));
        await tester.pumpAndSettle();

        expect(find.byType(GlassModalSheet), findsNothing);
        expect(find.text('Popover Body'), findsOneWidget);

        controller.close();
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
      }
    });

    testWidgets(
        'GlassPopoverController.open and .close drive compact adapted sheet cleanly',
        (tester) async {
      final controller = GlassPopoverController();
      var closes = 0;

      await pumpPopoverApp(
        tester,
        surfaceSize: const Size(402, 874),
        compactAdaptation: GlassPresentationAdaptation.sheet,
        controller: controller,
        onClose: () => closes++,
      );

      controller.open();
      await tester.pumpAndSettle();
      expect(find.byType(GlassModalSheet), findsOneWidget);
      expect(controller.isOpen, isTrue);

      controller.close();
      await tester.pumpAndSettle();
      expect(find.byType(GlassModalSheet), findsNothing);
      expect(controller.isOpen, isFalse);
      expect(closes, 1);
    });
  });
}

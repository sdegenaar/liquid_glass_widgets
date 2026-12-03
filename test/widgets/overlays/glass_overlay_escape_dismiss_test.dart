// The Escape key closes the floating OverlayPortal overlays (GlassPopover,
// GlassMenu and the widgets built on it) the same way a barrier tap does.
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  Widget app(Widget child) => CupertinoApp(
        home: CupertinoPageScaffold(child: Center(child: child)),
      );

  Future<void> pressEscape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }

  group('GlassPopover', () {
    Widget popover({
      bool barrierDismissible = true,
      VoidCallback? onClose,
      WidgetBuilder? content,
    }) =>
        GlassPopover(
          popoverWidth: 220,
          popoverHeight: 120,
          barrierDismissible: barrierDismissible,
          onClose: onClose,
          trigger: const SizedBox(
            width: 44,
            height: 44,
            child: Text('Trigger'),
          ),
          contentBuilder: (context, _) =>
              content?.call(context) ?? const Text('Content'),
        );

    testWidgets('Escape closes it and fires onClose once', (tester) async {
      var closed = 0;
      await tester.pumpWidget(app(popover(onClose: () => closed++)));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);

      await pressEscape(tester);

      expect(find.text('Content'), findsNothing);
      expect(closed, 1);
    });

    testWidgets('Escape leaves it open when barrierDismissible is false',
        (tester) async {
      var closed = 0;
      await tester.pumpWidget(
        app(popover(barrierDismissible: false, onClose: () => closed++)),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      await pressEscape(tester);

      expect(find.text('Content'), findsOneWidget);
      expect(closed, 0);
    });

    testWidgets('Escape from a text field inside it closes it', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          popover(
            content: (_) => const Column(
              mainAxisSize: MainAxisSize.min,
              children: [Text('Content'), CupertinoTextField()],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CupertinoTextField));
      await tester.enterText(find.byType(CupertinoTextField), 'hello');
      expect(find.text('hello'), findsOneWidget);

      await pressEscape(tester);

      expect(find.text('Content'), findsNothing);
    });

    testWidgets('opening it keeps focus in a text field outside it', (
      tester,
    ) async {
      final fieldFocus = FocusNode();
      addTearDown(fieldFocus.dispose);
      final controller = GlassPopoverController();
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 200,
                child: CupertinoTextField(focusNode: fieldFocus),
              ),
              GlassPopover(
                controller: controller,
                popoverWidth: 220,
                popoverHeight: 120,
                trigger: const SizedBox(width: 44, height: 44),
                contentBuilder: (_, __) => const Text('Content'),
              ),
            ],
          ),
        ),
      );
      fieldFocus.requestFocus();
      await tester.pump();
      controller.open();
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsOneWidget);
      expect(fieldFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets('closing it with Escape hands focus back', (tester) async {
      final buttonFocus = FocusNode();
      addTearDown(buttonFocus.dispose);
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(focusNode: buttonFocus, child: const SizedBox(height: 10)),
              popover(),
            ],
          ),
        ),
      );
      buttonFocus.requestFocus();
      await tester.pump();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      await pressEscape(tester);

      expect(find.text('Content'), findsNothing);
      expect(buttonFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets('Escape closes it before the dialog it sits in', (
      tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              child: const Text('Show dialog'),
              onPressed: () => showGeneralDialog<void>(
                context: context,
                barrierDismissible: true,
                barrierLabel: 'Dismiss',
                pageBuilder: (_, __, ___) => Center(child: popover()),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show dialog'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      await pressEscape(tester);
      expect(find.text('Content'), findsNothing);
      expect(find.text('Trigger'), findsOneWidget, reason: 'dialog stays');

      await pressEscape(tester);
      expect(find.text('Trigger'), findsNothing, reason: 'then the dialog');
    });
  });

  group('GlassMenu', () {
    Widget menu({
      bool showDismissBarrier = true,
      VoidCallback? onClose,
      GlassMenuController? controller,
    }) =>
        GlassMenu(
          controller: controller,
          showDismissBarrier: showDismissBarrier,
          onClose: onClose,
          trigger: const SizedBox(
            width: 44,
            height: 44,
            child: Text('Trigger'),
          ),
          items: [
            GlassMenuItem(title: 'Open', onTap: () {}),
            GlassMenuItem(
              title: 'Share',
              onTap: () {},
              submenu: [
                GlassMenuItem(title: 'Mail', onTap: () {}),
              ],
            ),
          ],
        );

    testWidgets('Escape closes it and fires onClose once', (tester) async {
      var closed = 0;
      await tester.pumpWidget(app(menu(onClose: () => closed++)));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);

      await pressEscape(tester);

      expect(find.text('Open'), findsNothing);
      expect(closed, 1);
    });

    testWidgets('Escape closes an open submenu first, then the menu', (
      tester,
    ) async {
      await tester.pumpWidget(app(menu()));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(find.text('Mail'), findsOneWidget);

      await pressEscape(tester);
      expect(find.text('Mail'), findsNothing);
      expect(find.text('Open'), findsOneWidget);

      await pressEscape(tester);
      expect(find.text('Open'), findsNothing);
    });

    testWidgets('Escape leaves it open without a dismiss barrier', (
      tester,
    ) async {
      final controller = GlassMenuController();
      await tester.pumpWidget(
        app(menu(showDismissBarrier: false, controller: controller)),
      );
      controller.open();
      await tester.pumpAndSettle();

      await pressEscape(tester);

      expect(find.text('Open'), findsOneWidget);
    });
  });

  testWidgets('GlassPullDownButton: Escape closes its menu', (tester) async {
    await tester.pumpWidget(
      app(
        GlassPullDownButton(
          label: 'Options',
          buttonWidth: 200,
          items: [GlassMenuItem(title: 'Edit', onTap: () {})],
        ),
      ),
    );
    await tester.tap(find.text('Options'));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);

    await pressEscape(tester);

    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('GlassContextMenu: Escape closes it', (tester) async {
    await tester.pumpWidget(
      app(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              child: const Text('Share'),
              onPressed: () {},
            ),
          ],
          child: const Text('Target'),
        ),
      ),
    );
    await tester.longPress(find.text('Target'));
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsOneWidget);

    await pressEscape(tester);

    expect(find.text('Share'), findsNothing);
  });
}
